export type User = { _id: string; name: string; email: string };
export type Doc = {
  _id: string;
  filename: string;
  size: number;
  status: "processing" | "ready" | "failed" | "deleting";
  progress: number;
  pages?: number;
  error?: string;
};
export type Source = {
  documentId: string;
  filename: string;
  page: number;
  quote: string;
};
export type Turn = {
  question: string;
  answer: string;
  citations: Source[];
  createdAt: string;
};
export type Thread = {
  _id: string;
  title: string;
  updatedAt: string;
  documentIds: string[];
};
export type Conversation = Thread & { turns: Turn[] };
export class ApiError extends Error {
  constructor(
    message: string,
    public status: number,
  ) {
    super(message);
  }
}
export async function api<T>(
  path: string,
  method = "GET",
  data?: unknown,
): Promise<T> {
  const form = data instanceof FormData;
  const response = await fetch("/api" + path, {
    method,
    headers: form
      ? { "x-pdfmind": "1" }
      : { "x-pdfmind": "1", "Content-Type": "application/json" },
    body: form ? data : JSON.stringify(data),
  });
  if (response.status === 204) return undefined as T;
  const json = await response
    .json()
    .catch(() => ({
      error: "The API is unavailable. Check that Express is running.",
    }));
  if (!response.ok) {
    if (response.status === 401 && !path.startsWith("/auth/"))
      location.assign("/login");
    throw new ApiError(json.error || "Please try again.", response.status);
  }
  return json;
}
export function checkFile(file: File) {
  if (
    !file.name.toLowerCase().endsWith(".pdf") ||
    file.type !== "application/pdf"
  )
    return "Choose a PDF file.";
  if (!file.size || file.size > 20 * 1024 * 1024)
    return "Choose a nonempty PDF up to 20 MB.";
}
