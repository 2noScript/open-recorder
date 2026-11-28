# Working Guidelines for Open Recorder

Read the relevant rules and source files before making changes. Verify file paths, commands, and symbol names directly from the repository before citing them.

## Repository Structure

- `AGENTS.md`: Root workspace overview and cross-project conventions.
- `.agents/rules/`: Modular project rules (`desktop-architecture.md`, `ui-standards.md`, `web-landing.md`).
- `desktop/`: Desktop application (React 19 + TypeScript + Vite + Tailwind CSS v4 + shadcn/ui + Rust Tauri v2).
- `web/`: Product landing page (Next.js App Router static export deployed to GitHub Pages).
- `docs/`: Documentation and preview assets (`docs/assets/open-recorder-preview.png`).
- `.github/workflows/`: CI/CD workflows for cross-platform Tauri releases (`release.yml`) and GitHub Pages (`pages.yml`).

## General Conventions

- Keep `desktop/` and `web/` cleanly separated; each package manages its own dependencies and lockfile (`desktop/bun.lock`, `web/bun.lock`).
- Reuse existing components, hooks, and helpers rather than duplicating logic.
- Only report success after file writes, SQLite persistence, builds, or exports have completed cleanly and passed verification.
- See [.agents/rules/](.agents/rules/) for detailed rules covering desktop architecture, UI design tokens, and the web landing page.

## Quick Verification

- Desktop frontend (`desktop/`): `bun run typecheck && bun run lint && bun run build`
- Desktop Rust backend (`desktop/src-tauri/`): `cargo check && cargo test && cargo clippy`
- Landing page (`web/`): `bun run typecheck && bun run lint && GITHUB_PAGES=true bun run build`
