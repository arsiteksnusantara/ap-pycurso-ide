# ap-pycurso-ide
![Lazarus Supported](https://img.shields.io/badge/Lazarus-Supported-blue.svg)
![FPC Supported](https://img.shields.io/badge/FPC-Supported-yellow.svg)
![BGRABitmap](https://img.shields.io/badge/Dependency-BGRABitmap-brightgreen.svg)


Native 64-bit Windows Python learning IDE built with Lazarus/Free Pascal featuring isolated execution and auto-grading (Windows Job Objects), SQLite3 curriculum tracking, and a multi-provider AI tutor (Ollama, LM Studio, Gemini, OpenAI, LLamaCPP) via WinHTTP.

## Development Progress
<img width="100%" height="53" alt="image" src="https://github.com/user-attachments/assets/976ed610-9281-4933-a7b2-d9f54cb19b7e" />


## Screenshot
<img width="1077" height="565" alt="image" src="https://github.com/user-attachments/assets/212632ba-4a3f-4213-b166-6ce4b255605d" />

---
It combines a code editor, structured curriculum tracking, interactive script execution, isolated automated grading, and a multi-provider AI tutor inside a bilingual interface (Indonesian & English).

## Key Features
* **Editor & Navigation:** Built on `SynEdit` with Python syntax highlighting, line numbers, code folding, find/replace, a project folder explorer, and a curriculum tree with optional chapter prerequisites.
* **Isolated Execution & Auto-Grading:** Auto-detects Python 3 installations (project virtual environments, Windows Registry PEP 514, common system directories, and `PATH`). Grading runs in two stages (pre-flight syntax/AST checks followed by isolated per-test dynamic processes) enforced by **Windows Job Objects** (memory and active process limits), pipe drainer threads to prevent deadlocks, and 128-bit run-token validation.
* **Local SQLite3 Persistence:** Separates `curriculum.db` from `progress.db` (draft code, completion status, and attempt history with automatic pruning) using WAL mode, with host-side sanitization to keep hidden test case details private.
* **Multi-Provider AI Tutor:** Supports **Ollama**, **LM Studio**, **Google Gemini**, and **OpenAI** over native Windows **WinHTTP** (no OpenSSL dependency) with SSE/NDJSON streaming, guided Tutor Mode, and **Windows DPAPI** encryption for API keys.
* **Supporting Utilities:** Interactive console with `stdin`/EOF input, optional **BASS** sound effects, portable mode support (`portable.mode`), and single-instance protection.
