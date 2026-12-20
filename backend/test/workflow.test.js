import { test } from "node:test";
import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { readFile } from "node:fs/promises";
import { setTimeout as sleep } from "node:timers/promises";
import { db, isAtlas, client, chats, users, sessions, id } from "../src/db.js";
import { ai } from "../src/ai.js";

async function inspectVectors(documentId) {
  const report = await (await ai("/index/" + documentId, "GET")).json();
  if (process.env.REQUIRE_QDRANT_CLOUD === "1")
    assert.equal(report.cloud, true, "Expected Qdrant Cloud");
  return report;
}

function browser() {
  let cookie = "";
  return async function request(
    path,
    status = 200,
    method = "GET",
    data,
    extraHeaders = {},
  ) {
    const form = data instanceof FormData;
    const response = await fetch(
      "http://127.0.0.1:" + (process.env.PORT || 4000) + "/api" + path,
      {
        method,
        headers: {
          cookie,
          ...extraHeaders,
          "x-pdfmind": "1",
          ...(form ? {} : { "content-type": "application/json" }),
        },
        body: method === "GET" ? undefined : form ? data : JSON.stringify(data),
      },
    );
    if (response.headers.has("set-cookie"))
      cookie = response.headers.get("set-cookie").split(";")[0];
    if (response.headers.get("content-type")?.startsWith("application/pdf")) {
      assert.equal(response.status, status);
      return Buffer.from(await response.arrayBuffer());
    }
    const result =
      response.status === 204 || response.status === 416
        ? null
        : await response.json();
    assert.equal(response.status, status, JSON.stringify(result));
    return result;
  };
}
test(
  "documents, chats, ownership and deletion with live services",
  { skip: !process.env.TEST_PDF },
  async (t) => {
    if (process.env.REQUIRE_ATLAS === "1")
      assert.ok(isAtlas, "Atlas required but the configured database is local");
    if (process.env.REQUIRE_QDRANT_CLOUD === "1") {
      const index = await (await ai("/index", "GET")).json();
      assert.ok(index.cloud, "Expected Qdrant Cloud before testing uploads");
    }
    t.diagnostic(
      "Checking " +
        (isAtlas ? "MongoDB Atlas" : "local MongoDB") +
        " / " +
        db.databaseName,
    );
    const alice = browser(),
      bob = browser();
    const signup = () => ({
      name: "PDFMind test",
      email: randomUUID() + "@example.com",
      password: randomUUID(),
    });
    const owners = [],
      docs = [];
    t.after(async () => {
      try {
        for (const doc of docs) await alice("/documents/" + doc, 204, "DELETE");
      } finally {
        await sessions.deleteMany({ userId: { $in: owners } });
        await users.deleteMany({ _id: { $in: owners } });
        await client.close();
      }
    });
    await alice("/documents", 401);
    const account = signup();
    owners.push(id((await alice("/auth/signup", 200, "POST", account))._id));
    owners.push(id((await bob("/auth/signup", 200, "POST", signup()))._id));
    const user = await users.findOne({ _id: owners[0] });
    assert.equal(user.email, account.email);
    assert.ok(
      !("password" in user) &&
        user.salt &&
        user.digest &&
        user.digest !== account.password,
    );
    const session = await sessions.findOne({ userId: user._id });
    assert.ok(session.expiresAt > new Date());
    assert.match(session._id, /^[0-9a-f]{64}$/);
    assert.equal(await sessions.countDocuments({ userId: user._id }), 1);
    await alice("/auth/signup", 409, "POST", account);
    await alice("/auth/logout", 204, "POST");
    await alice("/auth/me", 401);
    assert.equal(await sessions.countDocuments({ userId: user._id }), 0);
    await alice("/auth/login", 401, "POST", {
      ...account,
      password: randomUUID(),
    });
    await alice("/auth/login", 200, "POST", account);
    assert.equal((await alice("/auth/me")).email, account.email);
    const replacement = await sessions.findOne({ userId: user._id });
    assert.notEqual(replacement._id, session._id);
    t.diagnostic(
      "Signup, password digest, duplicate rejection, session creation, logout and re-login verified.",
    );
    const form = (bytes) => {
      const f = new FormData();
      f.set(
        "file",
        new Blob([bytes], { type: "application/pdf" }),
        "Cedar.pdf",
      );
      return f;
    };
    await alice("/documents/upload", 400, "POST", form("incorrect content"));
    const pdf = await readFile(process.env.TEST_PDF);
    const doc = await alice("/documents/upload", 202, "POST", form(pdf));
    docs.push(doc._id);
    const path = "/documents/" + doc._id;
    for (const suffix of ["", "/file", "/status"])
      await bob(path + suffix, 404);
    await bob(path, 404, "DELETE");
    const question = {
      documentIds: docs,
      question: "When does the Cedar expedition depart?",
    };
    await bob("/chat", 400, "POST", question);
    let state = doc;
    for (let i = 0; i < 60 && state.status === "processing"; i++) {
      await sleep(500);
      state = await alice(path + "/status");
    }
    assert.equal(state.status, "ready", state.error);
    const fileId = id(doc._id);
    const metadata = await db.collection("documents").findOne({
      _id: fileId,
      owner: user._id,
    });
    assert.equal(metadata.filename, "Cedar.pdf");
    assert.equal(metadata.status, "ready");
    assert.equal(metadata.pages, 3);
    assert.equal(metadata.size, pdf.length);
    assert.equal(metadata.progress, 100);
    const vectors = await inspectVectors(doc._id);
    assert.equal(vectors.collection, "pdfmind_minilm_v1");
    assert.equal(vectors.count, metadata.chunks);
    assert.ok(vectors.valid);
    assert.equal(vectors.filename, metadata.filename);
    assert.deepEqual(vectors.pages, [1, 2, 3]);
    t.diagnostic(
      `Verified ${vectors.count} normalized 384-dimensional vectors and page metadata in ${vectors.cloud ? "Qdrant Cloud" : "local Qdrant"}.`,
    );
    const stored = await db
      .collection("pdfs.files")
      .findOne({ _id: fileId, "metadata.owner": user._id });
    assert.equal(stored.length, pdf.length);
    assert.ok(
      (await db
        .collection("pdfs.chunks")
        .countDocuments({ files_id: fileId })) > 0,
    );
    assert.ok((await alice(path + "/file")).equals(pdf));
    assert.ok(
      (
        await alice(path + "/file", 206, "GET", null, { Range: "bytes=0-9" })
      ).equals(pdf.subarray(0, 10)),
    );
    await alice(path + "/file", 416, "GET", null, {
      Range: "bytes=" + pdf.length + "-",
    });
    t.diagnostic(
      "Owned PDF metadata, GridFS chunks, full bytes and partial reads verified.",
    );
    const result = await alice("/chat", 200, "POST", question);
    assert.match(result.answer, /2031/);
    assert.equal(result.citations[0].page, 2);
    const thread = "/conversations/" + result.conversationId;
    await bob(thread, 404);
    assert.equal((await alice(thread)).turns.length, 1);
    const next = await alice("/chat", 200, "POST", {
      ...question,
      conversationId: result.conversationId,
      question: "What is the ship called?",
    });
    assert.match(next.answer, /Silver Finch/);
    await alice("/auth/logout", 204, "POST");
    await alice(thread, 401);
    await alice("/auth/login", 200, "POST", account);
    const history = await alice(thread);
    const record = await chats.findOne({
      _id: id(result.conversationId),
      owner: user._id,
    });
    assert.equal(history.turns.length, 2);
    assert.equal(history.turns[1].answer, next.answer);
    assert.deepEqual(history.turns[1].citations, next.citations);
    assert.equal(record.turns[0].question, question.question);
    assert.equal(record.turns[1].answer, next.answer);
    assert.equal(record.turns[1].citations[0].page, 2);
    assert.equal(record.turns[1].citations[0].documentId, doc._id);
    assert.equal(record.turns[1].citations[0].filename, metadata.filename);
    assert.ok(record.turns[1].citations[0].quote.length > 0);
    assert.deepEqual(record.documentIds, [doc._id]);
    assert.ok(
      (await alice("/conversations")).some((t) => t._id === history._id),
    );
    assert.ok((await alice("/documents")).some((d) => d._id === doc._id));
    assert.ok((await alice(path + "/file")).equals(pdf));
    t.diagnostic(
      "Re-login restored the original PDF, both messages and page citations.",
    );
    const missing = await alice("/chat", 200, "POST", {
      ...question,
      question: "How much does a concert ticket cost?",
    });
    assert.equal(
      missing.answer,
      "The answer could not be found in the document",
    );
    assert.deepEqual(missing.citations, []);
    // A second file with identical contents must remain a distinct selection.
    const other = await alice("/documents/upload", 202, "POST", form(pdf));
    docs.push(other._id);
    const otherPath = "/documents/" + other._id;
    let second = other;
    for (let i = 0; i < 60 && second.status === "processing"; i++) {
      await sleep(500);
      second = await alice(otherPath + "/status");
    }
    assert.equal(second.status, "ready", second.error);
    const otherVectors = await inspectVectors(other._id);
    assert.equal(otherVectors.count, second.chunks);
    assert.ok(otherVectors.valid);
    await alice("/chat", 404, "POST", {
      ...question,
      conversationId: result.conversationId,
    });
    const restricted = await alice("/chat", 200, "POST", {
      ...question,
      documentIds: [other._id],
    });
    assert.equal(restricted.citations[0].documentId, other._id);
    const both = await alice("/chat", 200, "POST", question);
    assert.equal(
      (await alice("/conversations/" + both.conversationId)).documentIds.length,
      2,
    );
    await alice(otherPath, 204, "DELETE");
    docs.pop();
    assert.equal((await inspectVectors(other._id)).count, 0);
    assert.equal((await inspectVectors(doc._id)).count, vectors.count);
    await alice("/conversations/" + both.conversationId, 404);
    await alice(thread, 200);
    await alice(path, 204, "DELETE");
    docs.pop();
    assert.equal((await inspectVectors(doc._id)).count, 0);
    await alice(path, 404);
    await alice(thread, 404);
    assert.equal(
      await db.collection("documents").countDocuments({ owner: user._id }),
      0,
    );
    assert.equal(
      await db.collection("pdfs.files").countDocuments({ _id: fileId }),
      0,
    );
    assert.equal(
      await db.collection("pdfs.chunks").countDocuments({ files_id: fileId }),
      0,
    );
    assert.equal(await chats.countDocuments({ owner: user._id }), 0);
    t.diagnostic(
      "Deletion cleared vectors, file records, chunks and associated chats.",
    );
  },
);
