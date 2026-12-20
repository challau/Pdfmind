// Read-only. Run while uploads and deletions are idle so the two counts are comparable.
import { client, docs, isAtlas } from "../src/db.js";
import { ai } from "../src/ai.js";

async function check() {
  const info = await (await ai("/index", "GET")).json();
  if (process.env.REQUIRE_QDRANT_CLOUD === "1" && !info.cloud)
    throw Error("Expected Qdrant Cloud");
  if (process.env.REQUIRE_ATLAS === "1" && !isAtlas)
    throw Error("Expected MongoDB Atlas");
  console.log(
    isAtlas ? "MongoDB Atlas" : "MongoDB",
    "→",
    info.cloud ? "Qdrant Cloud" : "local Qdrant",
    "/",
    info.collection,
    "/",
    info.dimensions,
    "dimensions",
  );
  let verified = 0,
    expected = 0,
    problems = 0;
  for await (const doc of docs.find({})) {
    if (doc.status !== "ready") {
      console.warn(String(doc._id), doc.status);
      problems++;
      continue;
    }
    expected += doc.chunks;
    const report = await (await ai("/index/" + doc._id, "GET")).json();
    const matches =
      report.valid &&
      report.count === doc.chunks &&
      report.filename === doc.filename &&
      report.pages.every((page) => page >= 1 && page <= doc.pages);
    console.log(
      String(doc._id),
      report.count,
      "vectors,",
      matches ? "verified" : "mismatch",
    );
    if (matches) verified++;
    else problems++;
  }
  console.log(
    verified,
    "verified PDFs,",
    expected,
    "expected vectors,",
    info.count,
    "stored vectors.",
  );
  if (problems || expected !== info.count) {
    console.error(
      "Check unfinished PDFs, missing vectors or extra points in this collection.",
    );
    process.exitCode = 1;
  }
}

try {
  await check();
} catch (err) {
  console.error(
    "Cannot verify embeddings.",
    err.status ? err.message : err.name,
  );
  process.exitCode = 1;
} finally {
  await client.close();
}
