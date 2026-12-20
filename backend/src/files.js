// GridFS splits large PDFs into MongoDB records. The file ID is the document ID.
import { GridFSBucket } from "mongodb";
import { pipeline } from "node:stream/promises";
import { buffer } from "node:stream/consumers";
import { db } from "./db.js";

const bucket = new GridFSBucket(db, { bucketName: "pdfs" });

export async function savePdf(doc, bytes) {
  const out = bucket.openUploadStreamWithId(doc._id, doc.filename, {
    metadata: { owner: doc.owner, contentType: "application/pdf" },
  });
  await pipeline([bytes], out);
}

export function readPdf(id) {
  return buffer(bucket.openDownloadStream(id));
}

export async function deletePdf(id) {
  // Retrying an interrupted deletion must also clean up leftover chunks.
  await db.collection("pdfs.files").deleteOne({ _id: id });
  await db.collection("pdfs.chunks").deleteMany({ files_id: id });
}

// Express has already checked that the session owns this document.
export async function sendPdf(req, res) {
  const { _id, size } = req.doc;
  res.set({
    "Content-Security-Policy": "sandbox",
    "Content-Type": "application/pdf",
    "Accept-Ranges": "bytes",
  });
  const ranges = req.range(size);
  if (ranges === -1) {
    res.set("Content-Range", "bytes */" + size);
    return res.status(416).end();
  }
  let start = 0,
    end = size;
  if (ranges?.type === "bytes" && ranges.length === 1) {
    start = ranges[0].start;
    end = ranges[0].end + 1;
    res.status(206).set("Content-Range", `bytes ${start}-${end - 1}/${size}`);
  }
  res.set("Content-Length", String(end - start));
  if (req.method === "HEAD") return res.end();
  await pipeline(bucket.openDownloadStream(_id, { start, end }), res);
}
