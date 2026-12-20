# PDFMind setup and verification

[Back to the README](../README.md) · [Cloud storage](#cloud-storage) · [Local storage](#local-storage) · [Answer model](#answer-model) · [Verify storage](#verify-storage) · [Troubleshooting](#troubleshooting)

Start with the [dependency installation](../README.md#1-install-dependencies). Run the commands below from the repository root on macOS or Linux. For the Flutter interface, put Flutter on your `PATH` or install it under `.local/flutter`. The project was tested with Flutter 3.50.3 and Dart 3.14.

If you use `uv`, these commands can replace the Python environment and pip steps in the quick start.

```sh
uv venv --python 3.12 ai/.venv
uv pip install --python ai/.venv/bin/python -r ai/requirements.txt
```

`node setup.mjs` creates missing files from [backend/.env.example](../backend/.env.example) and [ai/.env.example](../ai/.env.example). It preserves existing files. Keep the same generated `AI_SECRET` in both files so Express can call FastAPI. Change only the lines shown below. Restart the app after changing settings.

## Cloud storage

### MongoDB Atlas

1. Create a database user with `readWrite` on the `pdfmind` database. Allow connections from the machine running Express through the Atlas network access list.
2. In Atlas, open **Connect → Drivers** and copy the driver URI. Use the real username and cluster host in `backend/.env`.
3. Keep the literal `<db_password>` in the URI and enter the database user's password between the quotes on the second line. Express URL-encodes it once.

```dotenv
MONGODB_URI=mongodb+srv://pdfmind:<db_password>@your-cluster.mongodb.net/pdfmind?retryWrites=true&w=majority&authSource=admin
MONGODB_PASSWORD=""
```

If the URI already includes URL-encoded credentials, leave `MONGODB_PASSWORD` empty. [db.js](../backend/src/db.js) explicitly selects `pdfmind`, checks connectivity and creates indexes on startup.

### Qdrant Cloud

1. Choose a cluster in [Qdrant Cloud](https://cloud.qdrant.io/). Copy its **HTTPS cluster endpoint**. [Check the requirements for your cluster](https://qdrant.tech/documentation/cloud/create-cluster/#free-clusters) before creating one.
2. Create `pdfmind_minilm_v1` with a single **unnamed, 384-dimensional vector** and **cosine** distance. Create a **Database API key** with read/write access to this collection. A Cloud Management Key is for cluster administration.
3. Put the endpoint and Database API key in `ai/.env`. Replace the example host and enter the key inside the empty quotes.

```dotenv
QDRANT_URL="https://your-cluster.region.provider.cloud.qdrant.io:6333"
QDRANT_API_KEY=""
```

[Collection setup](../ai/qdrant_store.py) checks the vector schema and creates a keyword index on `documentId` for filtered searches and deletions. If the key cannot create the index, create it in the dashboard first. To let PDFMind create a missing collection, use a database key with Manage access for setup, then switch to a collection-scoped key.

A missing setting or failed connection stops startup. There is no automatic switch to a local database. Changing an endpoint does not transfer existing data. Keep the original databases until you have restored both stores or reindexed the PDFs and verified the results.

## Local storage

For local development, start Docker with Compose available. Set the following lines in `backend/.env`.

```dotenv
MONGODB_URI=mongodb://127.0.0.1:27018/pdfmind
MONGODB_PASSWORD=""
```

Use these settings in `ai/.env`.

```dotenv
QDRANT_URL=http://127.0.0.1:6333
QDRANT_API_KEY=""
```

[The launcher](../start.sh) selects the matching profiles in [compose.yaml](../compose.yaml). Each database can run locally or in the cloud independently. The local Qdrant image is pinned to 1.16.3 and the Python client targets 1.20. If the client reports a compatibility warning, check these versions before troubleshooting retrieval.

## Answer model

**Ollama** runs locally by default. Open the desktop app or run `ollama serve` in another terminal, then run `ollama pull qwen3:1.7b` once. The launcher can start Ollama on later runs. To switch models, set `OLLAMA_MODEL` in `ai/.env` to an installed chat model that accepts JSON responses and `think=false`.

**OpenAI** is optional. Set the following entries in `ai/.env` and fill in the key locally. This option sends the question, recent conversation history and retrieved passages to OpenAI and may incur charges.

```dotenv
LLM_PROVIDER=openai
OPENAI_MODEL=gpt-4o-mini
OPENAI_API_KEY=
```

Both options compute embeddings locally. The first startup downloads `sentence-transformers/all-MiniLM-L6-v2`. To use an existing copy, set `MINILM_PATH` in `ai/.env` to its absolute path or a path relative to `ai/`. Remove that setting to use the regular model cache.

## Start and stop

Run `./start.sh` for Flutter Web or `PDFMIND_UI=react ./start.sh` for React. Open [localhost:5173](http://localhost:5173). Vite forwards `/api` to Express on port 4000. FastAPI loads MiniLM before listening on port 8000. The first launch can take several minutes.

To see separate logs with hosted databases, start the chosen model provider and run each line in its own terminal **instead of running the launcher**.

```sh
(cd ai && .venv/bin/uvicorn main:app --port 8000)
(cd backend && npm run dev)
./build-web.sh && (cd frontend && npm run preview -- --outDir ../flutter_app/build/web --port 5173 --strictPort)
```

Press **Ctrl+C** in the launcher terminal, or in each service terminal if you started them separately. If you used local databases, stop the containers while keeping their volumes.

```sh
docker compose --profile local-db --profile local-vectors stop
```

## Verify storage

[Try the sample](../README.md#try-the-sample) once. Wait for indexing and deletions to finish before comparing counts.

### Inspect MongoDB Atlas

Open the cluster's Data Explorer and select `pdfmind`. The [authentication code](../backend/src/auth.js) uses scrypt and a seven-day HTTP-only session cookie. After logging out and back in, check that the chat still opens.

| Collection | What to look for |
| --- | --- |
| `users` | A unique email with a salt and password digest |
| `sessions` | An expiring session keyed by a token digest. Logging out removes the session |
| `documents` | Owner, filename, file size, processing progress, page count and chunk count |
| `pdfs.files` | GridFS file information with the document ID as the file ID |
| `pdfs.chunks` | Binary parts of the original PDF linked by `files_id` |
| `conversations` | Owner, selected file IDs and ordered turns with questions, answers, pages and quotes |

### Inspect Qdrant Cloud

Open **Collections → pdfmind_minilm_v1 → Points** and filter by the MongoDB document ID as a string in `documentId`. Each text chunk has one point. A long page can produce multiple points and a blank page produces none. The payload includes the filename, one-based page, zero-based chunk number, character offset and text.

[Index.add](../ai/vectors.py) writes batches of 32 normalized vectors. FastAPI streams progress to Express. Reindexing replaces that file's points and checks the exact count before reporting success.

### Run the cloud checks

With the app running, use this **read-only** check to compare both stores. It checks the collection count, per-document counts, chunk indices, page bounds, filenames, vector dimensions and vector lengths. An empty database can pass the count check without exercising retrieval.

```sh
(cd backend && REQUIRE_ATLAS=1 REQUIRE_QDRANT_CLOUD=1 npm run check:vectors)
```

The following integration tests write temporary data and clean up their own records. Use a test environment. Run them one at a time so the temporary points do not affect other checks.

```sh
(cd backend && REQUIRE_ATLAS=1 REQUIRE_QDRANT_CLOUD=1 TEST_PDF=../examples/Cedar.pdf npm test)
(cd ai && LIVE_QDRANT=1 .venv/bin/python -m pytest -q tests/test_cloud.py)
```

- The [HTTP workflow test](../backend/test/workflow.test.js) uses separate accounts, uploads two copies, checks PDF downloads and source metadata, asks supported and unsupported questions, verifies history after login and checks deletion. For Atlas with local Qdrant, omit `REQUIRE_QDRANT_CLOUD=1`.
- The [cloud retrieval test](../ai/tests/test_cloud.py) reads vectors through a second client, compares them with fresh embeddings and checks that a conflicting fact in an unselected document stays out of the answer context.

### Check the web clients

With Flutter on your `PATH`, run the analysis and tests, then build each client. [build-web.sh](../build-web.sh) bundles the PDF.js worker, fonts and supporting files into the Flutter output.

```sh
(cd flutter_app && flutter analyze && flutter test)
./build-web.sh
npm run build --prefix frontend
```

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| A port is already in use | Stop the earlier launcher with **Ctrl+C**. PDFMind uses 4000, 8000 and 5173. |
| Atlas connection fails | Check the current IP access list, database user, password placeholder and `pdfmind` permissions. |
| Qdrant initialization fails | Check the HTTPS endpoint, Database API key, cluster availability, collection schema and `documentId` keyword index. |
| An upload stalls or fails | Wait for the initial model load. Check the shared `AI_SECRET` and both service logs. Once the service is available, choose **Retry**. Express requeues interrupted uploads on startup. |
| A page has no readable text | Run OCR on a scan first. Complex layouts, tables and unusual fonts can also affect extraction. |
| Generation fails | Run `ollama list` to confirm the configured model is installed or check the OpenAI configuration. |
| A deletion was interrupted | Restore connectivity and retry from the file menu. Pending deletions remain marked until cleanup succeeds. |

## Before public deployment

PDFMind is a single-instance learning project. Keep the internal FastAPI and database ports private. Use HTTPS, isolate PDF parsing, set storage quotas and monitor service failures. Keep credentials in server-side environment files and back up MongoDB, including GridFS, together with the Qdrant collection.
