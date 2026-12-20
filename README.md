<h1 align="center"><img src="flutter_app/web/book.svg" width="34" height="34" align="absmiddle" alt=""> PDFMind</h1>

<p align="center"><strong>Ask questions across your PDFs. Open the exact page behind each answer.</strong></p>
<p align="center">
  <a href="#try-the-sample">Demo</a> ·
  <a href="#quick-start">Quick start</a> ·
  <a href="#how-it-works">How it works</a> ·
  <a href="#http-api">API</a> ·
  <a href="#tests">Tests</a>
</p>

![PDFMind landing page with options to upload a PDF or try the sample](docs/screenshots/welcome.png)

PDFMind searches your selected PDFs for relevant passages and gives them to a language model. This is **retrieval-augmented generation (RAG)**. PDFMind checks the quotes against the retrieved text so you can compare the answer with the original page.

## Try the sample

After [starting the app](#quick-start), choose **Try sample PDF** and sign in or create an account. PDFMind uploads [Cedar.pdf](examples/Cedar.pdf), a three-page fictional field report, and fills in the first question. Wait for indexing to finish.

1. Send **“When does the Cedar expedition depart?”** The departure date is **17 April 2031**.
2. Follow up with **“What is the ship called?”** Look for **Silver Finch**.
3. Select **Cedar.pdf · Page 2** under either answer. The reader opens the expedition schedule with the supporting passage above it.

![PDFMind desktop workspace with Cedar.pdf selected, two answers in the chat and the matching schedule open on page 2](docs/screenshots/workspace-reader.png)

<details>
<summary><strong>See the same conversation on a phone</strong></summary>

<p align="center">
  <img width="32%" src="docs/screenshots/mobile-start.png" alt="The first question ready to send from the mobile workspace">
  <img width="32%" src="docs/screenshots/mobile-chat.png" alt="Two answers with page 2 citations in the mobile chat">
  <img width="32%" src="docs/screenshots/mobile-reader.png" alt="The mobile reader showing the supporting quote and page 2 of Cedar.pdf">
</p>

On a phone, open the menu to switch documents or return to a saved chat. Tap a citation to read its source, then close the reader to continue the conversation.

</details>

**Try a question the PDF cannot answer.** Select **New chat** and ask “How much does a concert ticket cost?” When the excerpts lack evidence, PDFMind returns *The answer could not be found in the document* with no citations.

### Working with your own files

- **Choose the sources.** Upload one or more PDFs and follow indexing progress. Check up to ten ready files to search together. Select a filename to preview it, change pages or zoom in.
- **Resume a conversation.** Search files and chats in the sidebar. Changing the selection or choosing **New chat** keeps the previous thread in history.
- **Remove saved data.** Choose **Reset conversation** to delete the current thread. Deleting a PDF removes its file, vectors and every conversation that used it, including chats with multiple PDFs.

## Quick start

Use macOS or Linux with **Node.js 22.12+**, **Python 3.12**, **Flutter with Dart 3.14** and **Ollama**. You can also use the [React client](frontend/src) without Flutter or [OpenAI](docs/setup.md#answer-model) without Ollama.

### 1. Install dependencies

```sh
git clone https://github.com/challau/Pdfmind.git
cd Pdfmind
node setup.mjs
npm ci --prefix backend
npm ci --prefix frontend
python3.12 -m venv ai/.venv
ai/.venv/bin/python -m pip install -r ai/requirements.txt
```

[setup.mjs](setup.mjs) creates missing environment files with a shared `AI_SECRET`. Keep the two values identical and both files private. The Flutter build uses PDF.js and Vite from `frontend`, so install both npm projects.

### 2. Connect storage

Choose where to store your PDFs, conversations and embeddings. Edit the generated files without removing the other settings.

**[MongoDB Atlas and Qdrant Cloud](docs/setup.md#cloud-storage)**

- In `backend/.env`, set `MONGODB_URI` and `MONGODB_PASSWORD` for Atlas.
- In `ai/.env`, set `QDRANT_URL` and put the Database API key in `QDRANT_API_KEY`.

**[Local Docker Compose](docs/setup.md#local-storage)**

- In `backend/.env`, set `MONGODB_URI=mongodb://127.0.0.1:27018/pdfmind`.
- In `ai/.env`, set `QDRANT_URL=http://127.0.0.1:6333` and `QDRANT_API_KEY=""`.

The launcher starts containers only for the local addresses. You can skip Docker when both databases are hosted.

### 3. Start PDFMind

Open the Ollama app or run `ollama serve` in another terminal. From the repository root, download the default model once and start the app.

```sh
ollama pull qwen3:1.7b
./start.sh
```

Open **[localhost:5173](http://localhost:5173)**. The first launch builds Flutter Web and downloads the MiniLM embedding model. Press **Ctrl+C** in the launcher terminal to stop the app. For React, run `PDFMIND_UI=react ./start.sh` instead.

See the [setup guide](docs/setup.md) for database permissions, model options, separate service commands and troubleshooting.

## How it works

```mermaid
flowchart TD
    UI["Flutter Web or React · 5173"] -->|/api| API["Node.js + Express · 4000"]
    API --> DB["MongoDB Atlas + GridFS"]
    API --> AI["Python + FastAPI · 8000"]
    AI -->|Store and search passages| V["Qdrant Cloud"]
    AI -->|Question and evidence| LLM["Ollama or OpenAI"]
```

The [Flutter Web app](flutter_app/README.md) and [React client](frontend/src) share an API. Express owns accounts, sessions, files and chat history. [FastAPI](ai/main.py) handles indexing and answers. The browser needs no database or model keys.

### How does PDFMind know the answer is on page 2?

| Step | What happens in the Cedar example |
| --- | --- |
| [1. Upload](backend/src/documents.js) | Multer limits upload size. Express checks the extension, MIME type and file signature. Express saves the PDF in [GridFS](backend/src/files.js) and queues it for indexing. |
| [2. Split](ai/extract.py) | PyMuPDF reads each page separately. LangChain splits the text into passages of up to 750 characters with up to 120 characters of overlap. The departure date stays attached to page 2. |
| [3. Embed](ai/vectors.py) | Sentence Transformers converts each passage into 384 numbers with `all-MiniLM-L6-v2`. Qdrant stores the vector, text, file ID, filename, page, chunk index and offset. The stored count must match the number of passages before the file is ready. |
| [4. Retrieve](ai/vectors.py) | Express checks ownership and readiness. Qdrant ranks passages from the selected files by cosine similarity to the question. For a follow-up, PDFMind also searches with the previous question for context. |
| [5. Answer](ai/rag.py) | The model receives up to six excerpts and four recent turns. It must treat PDF text as untrusted data, use only the excerpts as evidence and return an answer with excerpt IDs and quotes. |
| [6. Cite](backend/src/chat.js) | Python checks the quotes against the retrieved text and looks up the page from stored metadata. Express checks the file and page bounds before saving the turn. The [reader](flutter_app/lib/reader.dart) opens that page. |

An excerpt ranked **first** can come from **page 2**. Its rank tells the model which passage to quote. Its stored page number tells the reader where to go.

<details>
<summary><strong>Explore the retrieval code and both web clients</strong></summary>

- [Index.search](ai/vectors.py) merges the best six distinct matches. The default similarity cutoff is `0.26`. Broad summary prompts can use lower-scoring passages. Try a paraphrase of the sample question and compare the results in the [retrieval tests](ai/tests).
- [grounded](ai/rag.py) checks excerpt IDs and normalizes whitespace. When a quote skips sentences, its fragments must occur in order inside one passage. The server restores the intervening text. Invalid evidence produces the no-answer response. A service failure appears as an error.
- [Flutter](flutter_app/lib) uses GoRouter, a Markdown chat view and a PDF.js reader. [React](frontend/src) uses TypeScript, Vite, Tailwind CSS, React Router, TanStack Query, React Markdown and React PDF.

</details>

## HTTP API

Sign in, keep the session cookie and send `X-PDFMind: 1` on `POST` and `DELETE` requests. Upload a PDF as multipart field `file`, wait for `ready`, then use its `_id` in a JSON request to `POST /api/chat`.

```json
{
  "documentIds": ["<ready document ID>"],
  "question": "When does the Cedar expedition depart?"
}
```

The response contains `conversationId`, `createdAt`, `question`, `answer` and `citations`. Each citation includes `documentId`, `filename`, `page` and `quote`. For follow-ups, include the returned `conversationId` and keep the same document selection.

<details>
<summary><strong>All 15 endpoints</strong></summary>

Use JSON except for file uploads. Errors return `{ "error": "message" }`. Document and conversation routes require a signed-in user.

**Accounts**

- `POST /api/auth/signup` · `name`, `email` and `password`. Creates a session
- `POST /api/auth/login` · `email` and `password`. Creates a session
- `GET /api/auth/me` · Current profile
- `POST /api/auth/logout` · End the session

**Documents**

- `POST /api/documents/upload` · Multipart `file`. Returns HTTP 202 with metadata and `_id`
- `GET /api/documents` · Library, newest first
- `GET /api/documents/:id` · Metadata and page count
- `GET /api/documents/:id/status` · Processing status, progress and any error
- `GET /api/documents/:id/file` · Original PDF with byte range support
- `POST /api/documents/:id/retry` · Requeue a failed upload
- `DELETE /api/documents/:id` · Delete the file, vectors, related conversations and metadata

**Chat and history**

- `POST /api/chat` · `documentIds`, `question` and optional `conversationId`
- `GET /api/conversations` · Saved conversations without turns
- `GET /api/conversations/:id` · Conversation with all turns
- `DELETE /api/conversations/:id` · Delete a conversation

</details>

## Tests

From the repository root, run the retrieval tests with real MiniLM embeddings and in-memory Qdrant. Set `LIVE_LLM=1` to exercise answer generation with the configured model.

```sh
(cd ai && .venv/bin/python -m pytest -q)
(cd ai && LIVE_LLM=1 .venv/bin/python -m pytest -q)
```

With PDFMind running, test signup, login, upload, retrieval, citations, saved history and deletion using temporary accounts. Then compare ready documents with stored embeddings.

```sh
(cd backend && TEST_PDF=../examples/Cedar.pdf npm test)
npm run check:vectors --prefix backend
```

The [verification guide](docs/setup.md#verify-storage) includes Atlas and Qdrant Cloud checks, Flutter tests and web builds.

## Limits and privacy

- **Files** must contain selectable text. Each PDF can be up to 20 MiB, 500 pages and 5,000 chunks. Run OCR on scans and unlock encrypted files before uploading.
- **Answers** use a small set of passages. Summaries can miss details. A matching quote confirms the passage exists, but the model may still misinterpret it. Check important claims on the cited page. PDF page numbers can differ from printed labels.
- **Chats** allow up to 1,500 characters per question and 100 turns per thread. MiniLM works best with English text.
- **Data** goes to the configured databases. MongoDB holds PDFs and chats. Qdrant holds readable passages and vectors. OpenAI, when enabled, receives the question, recent history and excerpts. Use documents suitable for those services. See [deployment considerations](docs/setup.md#before-public-deployment).
