import { Router } from "express";
import multer from "multer";
import { ObjectId } from "mongodb";
import { savePdf, readPdf, sendPdf, deletePdf } from "./files.js";
import { Readable } from "node:stream";
import { createInterface } from "node:readline";
import { docs, chats, id, failure } from "./db.js";
import { ai } from "./ai.js";

const upload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 20 * 1024 * 1024, files: 1, fields: 0 },
});
export const documents = Router();

async function processPDF(doc) {
  const filter = { _id: doc._id, status: "processing" };
  try {
    const form = new FormData();
    form.set("documentId", String(doc._id));
    form.set("filename", doc.filename);
    form.set(
      "file",
      new Blob([await readPdf(doc._id)], { type: "application/pdf" }),
      "input.pdf",
    );
    const response = await ai("/index", "POST", form);
    const lines = createInterface({ input: Readable.fromWeb(response.body) });
    for await (const line of lines) {
      const event = JSON.parse(line);
      if (event.error) throw failure(422, event.error);
      if (event.progress === 100) {
        await docs.updateOne(filter, { $set: { ...event, status: "ready" } });
        return;
      }
      await docs.updateOne(filter, { $set: event });
    }
    throw Error("Incomplete stream");
  } catch (e) {
    await docs.updateOne(filter, {
      $set: {
        status: "failed",
        error: e.status ? e.message : "Processing interrupted. Please retry.",
      },
    });
  }
}
// A single local queue keeps memory bounded on laptops. Mongo holds the durable status.
let pending = Promise.resolve();
function enqueue(doc) {
  pending = pending
    .then(() => processPDF(doc))
    .catch((err) => console.error("Indexing failed", err.name));
}
export async function recover() {
  for await (const doc of docs.find({ status: "processing" })) enqueue(doc);
}
documents.post("/upload", upload.single("file"), async (req, res) => {
  const file = req.file;
  if (
    !file ||
    !file.originalname.toLowerCase().endsWith(".pdf") ||
    file.mimetype !== "application/pdf" ||
    file.buffer.subarray(0, 5).toString() !== "%PDF-"
  )
    throw failure(400, "Choose a valid PDF file.");
  const filename = Buffer.from(file.originalname, "latin1")
    .toString("utf8")
    .replace(/[\x00-\x1f]/g, "")
    .slice(0, 255);
  const doc = {
    _id: new ObjectId(),
    owner: req.owner,
    filename,
    size: file.size,
    createdAt: new Date(),
    status: "processing",
    progress: 2,
  };
  try {
    await savePdf(doc, file.buffer);
    await docs.insertOne(doc);
  } catch (e) {
    if (!(await docs.findOne({ _id: doc._id }))) await deletePdf(doc._id);
    throw e;
  }
  enqueue(doc);
  res.status(202).json(doc);
});
documents.get("/", async (req, res) =>
  res.json(
    await docs.find({ owner: req.owner }).sort({ createdAt: -1 }).toArray(),
  ),
);
documents.use("/:id", async (req, res, next) => {
  req.doc = await docs.findOne({ _id: id(req.params.id), owner: req.owner });
  if (!req.doc) throw failure(404, "Document not found.");
  next();
});
documents.get(["/:id", "/:id/status"], (req, res) => res.json(req.doc));
documents.get("/:id/file", sendPdf);
documents.post("/:id/retry", async (req, res) => {
  const doc = await docs.findOneAndUpdate(
    { _id: req.doc._id, status: "failed" },
    { $set: { status: "processing", progress: 2 }, $unset: { error: 1 } },
    { returnDocument: "after" },
  );
  if (!doc) throw failure(409, "Only failed documents can be retried.");
  enqueue(doc);
  res.status(202).json(doc);
});
documents.delete("/:id", async (req, res) => {
  const _id = req.doc._id;
  const result = await docs.updateOne(
    { _id, status: { $ne: "processing" } },
    { $set: { status: "deleting" } },
  );
  if (!result.matchedCount) throw failure(409, "Wait for indexing to finish.");
  await ai("/index/" + _id, "DELETE");
  await deletePdf(_id);
  await chats.deleteMany({ owner: req.owner, documentIds: String(_id) });
  await docs.deleteOne({ _id });
  res.sendStatus(204);
});
