# PDFMind · Flutter Web

Start from the [project README](../README.md) to install the database, API and model dependencies. Run `./start.sh` at the root. It builds Flutter Web when needed and serves it with a same-origin API proxy at [localhost:5173](http://localhost:5173). The release build bundles CanvasKit and PDF.js locally. This client targets web browsers, including mobile browsers.

| File | Purpose |
| --- | --- |
| [main.dart](lib/main.dart) | Restore an HTTP-only cookie session and route between public and protected screens |
| [landing.dart](lib/landing.dart) | Select PDFs, use the sample or choose a starter question |
| [account.dart](lib/account.dart) | Validate signup and login forms |
| [api.dart](lib/api.dart) | Make same-origin requests, validate uploads and hold the pre-login draft in memory |
| [workspace.dart](lib/workspace.dart) | Coordinate indexing status, document scope, chat history and the reader |
| [library.dart](lib/library.dart) | Search saved files and conversations, select documents, retry indexing or delete files |
| [conversation.dart](lib/conversation.dart) | Render Markdown, citation buttons and the question box |
| [reader.dart](lib/reader.dart) | Open an exact PDF page, adjust zoom and navigate the original file |
| [reader.js](web/reader.js) | Fetch authenticated PDF bytes and render the requested page with PDF.js |
| [ui.dart](lib/ui.dart) | Shared typography, theme, controls and dialogs |

Run `flutter analyze` and `flutter test` from this folder. To rebuild manually, use `./build-web.sh` from the project root. This step copies the local PDF.js worker, fonts, character maps and WebAssembly files into the output. A standalone Flutter development server needs the same assets and an API proxy.

DM Sans is distributed under the [SIL Open Font License](assets/OFL.txt).
