import express from "express";
import cookieParser from "cookie-parser";
import multer from "multer";
import { ZodError } from "zod";
import { connect, failure, isAtlas } from "./db.js";
import { auth, authenticated } from "./auth.js";
import { documents, recover } from "./documents.js";
import { chat } from "./chat.js";
const app = express();
app.disable("x-powered-by");
app.use((req, res, next) => {
  res.set({
    "Cache-Control": "private, no-store",
    "X-Content-Type-Options": "nosniff",
  });
  if (req.method !== "GET" && req.get("x-pdfmind") !== "1")
    throw failure(403, "Missing application header.");
  next();
});
app.use(cookieParser(), express.json({ limit: "32kb" }));
app.use("/api/auth", auth);
app.use("/api", authenticated);
app.use("/api/documents", documents);
app.use("/api", chat);
app.use((req, res) => res.status(404).json({ error: "Unknown route." }));
app.use((err, req, res, next) => {
  if (res.headersSent || res.destroyed) return next(err);
  if (err instanceof ZodError)
    return res.status(400).json({ error: "Check the fields and try again." });
  if (err instanceof multer.MulterError)
    return res.status(400).json({ error: "Upload one PDF up to 20 MB." });
  if (err.type === "entity.parse.failed")
    return res.status(400).json({ error: "Invalid JSON." });
  if (err.status && !err.code)
    return res.status(err.status).json({ error: err.message });
  console.error("Request failed", err.name, err.code);
  res
    .status(500)
    .json({ error: "Unable to complete the request. Please try again." });
});
try {
  await connect();
  await recover();
} catch (err) {
  console.error(
    "Cannot start PDFMind. Check MONGODB_URI, network access and database permissions.",
    err.name,
    err.code,
  );
  process.exit(1);
}
console.log(
  "Connected to",
  isAtlas ? "MongoDB Atlas" : "MongoDB",
  "database pdfmind",
);
app.listen(Number(process.env.PORT || 4000), "127.0.0.1", () =>
  console.log("PDFMind API running"),
);
