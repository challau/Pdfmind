import { test } from "node:test";
import assert from "node:assert/strict";
import { randomBytes } from "node:crypto";
import { ObjectId } from "mongodb";
import { db, client, isAtlas } from "../src/db.js";
import { savePdf, readPdf, deletePdf } from "../src/files.js";

test(
  "GridFS preserves multi-chunk bytes and supports retrying removal",
  { skip: !process.env.TEST_PDF },
  async (t) => {
    if (process.env.REQUIRE_ATLAS === "1") assert.ok(isAtlas, "Expected Atlas");
    const doc = {
      _id: new ObjectId(),
      owner: new ObjectId(),
      filename: "gridfs-test.pdf",
    };
    const bytes = randomBytes(512 * 1024);
    t.after(async () => {
      try {
        await deletePdf(doc._id);
      } finally {
        await client.close();
      }
    });
    await savePdf(doc, bytes);
    const filter = { files_id: doc._id };
    const count = await db.collection("pdfs.chunks").countDocuments(filter);
    assert.ok(count > 1);
    assert.ok((await readPdf(doc._id)).equals(bytes));
    await deletePdf(doc._id);
    assert.equal(await db.collection("pdfs.chunks").countDocuments(filter), 0);
  },
);
