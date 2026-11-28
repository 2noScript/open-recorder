---
trigger: always_on
description: Desktop application architecture, Rust/Tauri v2 boundaries, SQLite storage, and verification rules for desktop/.
---

# Desktop Architecture & Data Conventions

## Directory Layout (`desktop/`)

- `desktop/src/` contains the React 19 + TypeScript + Tailwind CSS v4 + shadcn/ui interface (built with Vite). Inside `desktop/src/`, `@/` resolves to `desktop/src/`.
  - `desktop/src/components/ui/` contains shadcn/ui primitive components.
  - `desktop/src/components/recorder/` contains recorder feature components (screen recording controls, overlays, audio mixer, preview, video trimming, GIF export, settings, and recording history).
  - `desktop/src/hooks/` contains state orchestration hooks and IPC communication with Rust via `@tauri-apps/api` (`invoke` / `listen`).
  - `desktop/src/lib/` contains shared utilities, typed Tauri command wrappers, feedback links, and the SQLite storage client layer.
- `desktop/src-tauri/` contains the Rust backend (Tauri v2), pointing `frontendDist` to `../dist` and `devUrl` to `http://localhost:5173`.
  - `desktop/src-tauri/src/commands/` contains `#[tauri::command]` handlers exposed to the React UI.
  - `desktop/src-tauri/src/capture/` contains screen recording, window/display previews, system audio, and microphone capture/monitoring logic (FFmpeg + `cpal` + CoreGraphics).
  - `desktop/src-tauri/src/input_hooks/` contains global mouse & keyboard tracking (`rdev`) for system-wide mouse highlighting and keystroke display.
  - `desktop/src-tauri/src/processor/` contains FFmpeg post-processing (video trimming, thumbnail generation, GIF export).
  - `desktop/src-tauri/src/db/` contains SQLite (`diesel` + `libsqlite3-sys` with `bundled` feature) for recording metadata; video and thumbnail files are stored directly on disk.

## Code & Data Conventions

- Desktop-only application inside `desktop/` (do not maintain Web/PWA branches or IndexedDB/Dexie).
- Use kebab-case file names such as `recording-controls.tsx` and `use-screen-recorder.ts`. Keep file names required by Cargo, Tauri, or FFmpeg.
- Place all system-level operations (screen capture, audio recording, file I/O, SQLite, FFmpeg, global input hooks) in the Rust backend under `desktop/src-tauri/src/`; validate payloads at the `commands/` boundary.
- Store recording metadata (`name`, `file_path`, `thumbnail_path`, `mime_type`, `duration`, `size`, `created_at`) in SQLite; play back videos directly from disk via `convertFileSrc()` instead of holding large `Blob` objects in RAM.
- Reuse existing components and hooks; register listeners and timers per lifecycle and clean them up thoroughly when stopping recording or closing windows.
- Handle error paths and OS permissions cleanly (Screen Recording, Microphone, Camera, Accessibility on macOS).

## Verification

- Frontend, from `desktop/`: `bun run typecheck`, `bun run lint`, `bun run build`.
- Rust backend, from `desktop/src-tauri/`: `cargo check`, `cargo test`, `cargo clippy`.
- End-to-end desktop testing from `desktop/`: `bun run desktop:dev` / `bun run desktop:build` to verify OS permissions, screen capture, SQLite persistence, preview, trimming, and GIF export.
