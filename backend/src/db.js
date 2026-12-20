import "dotenv/config";
import { MongoClient, ObjectId } from "mongodb";
function createClient() {
  let uri = process.env.MONGODB_URI;
  if (!uri)
    throw Error("Set MONGODB_URI in backend/.env before starting PDFMind.");
  // Atlas provides this placeholder. Encode a separately stored password once.
  if (uri.includes("<db_password>")) {
    const password = process.env.MONGODB_PASSWORD;
    if (!password) throw Error("Set MONGODB_PASSWORD in backend/.env.");
    uri = uri.replace("<db_password>", encodeURIComponent(password));
  }
  try {
    return new MongoClient(uri, {
      appName: "PDFMind",
      serverSelectionTimeoutMS: 15000,
    });
  } catch {
    // A malformed URI may contain credentials. Keep it out of error logs.
    throw Error("Check the format of MONGODB_URI in backend/.env.");
  }
}
export const client = createClient();
export const db = client.db("pdfmind");
export const isAtlas =
  (client.options.srvHost || "").endsWith(".mongodb.net") ||
  client.options.hosts?.some((host) => host.host?.endsWith(".mongodb.net")) ===
    true;
export const users = db.collection("users");
export const sessions = db.collection("sessions");
export const docs = db.collection("documents");
export const chats = db.collection("conversations");
export function failure(status, message) {
  return Object.assign(new Error(message), { status });
}
export function id(value) {
  if (!/^[0-9a-f]{24}$/.test(value)) throw failure(400, "Invalid ID.");
  return new ObjectId(value);
}
export async function connect() {
  await client.connect();
  await db.command({ ping: 1 });
  await Promise.all([
    users.createIndex({ email: 1 }, { unique: true }),
    sessions.createIndex({ expiresAt: 1 }, { expireAfterSeconds: 0 }),
    docs.createIndex({ owner: 1, createdAt: -1 }),
    chats.createIndex({ owner: 1, updatedAt: -1 }),
  ]);
}
