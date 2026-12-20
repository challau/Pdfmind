import "dotenv/config";
import { failure } from "./db.js";
if (!process.env.AI_SECRET)
  throw Error("Run node setup.mjs from the project root");
export async function ai(path, method, body) {
  const headers = { "x-ai-secret": process.env.AI_SECRET };
  if (body && !(body instanceof FormData)) {
    headers["Content-Type"] = "application/json";
    body = JSON.stringify(body);
  }
  try {
    const response = await fetch(
      (process.env.AI_URL || "http://127.0.0.1:8000") + path,
      {
        method,
        headers,
        body,
        signal: AbortSignal.timeout(path === "/index" ? 1800000 : 120000),
      },
    );
    if (response.ok) return response;
  } catch (err) {
    console.error("AI request failed", err.name);
  }
  throw failure(
    503,
    "AI service unavailable. Check FastAPI, Qdrant and the configured model.",
  );
}
