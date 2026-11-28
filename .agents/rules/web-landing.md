---
trigger: always_on
description: Conventions for the Next.js landing page in web/ and GitHub Pages static deployment.
---

# Landing Page (`web/`) Conventions

- Preserve the Next.js notices in `web/AGENTS.md` (automatically managed by `next dev`).
- `web/` is deployed as a static site via GitHub Pages (`.github/workflows/pages.yml`):
  - Keep `output: "export"` and `images: { unoptimized: true }` in `web/next.config.ts`.
  - Prefix public asset references (such as `/logo.png`, `/preview.png`) with `process.env.NEXT_PUBLIC_BASE_PATH ?? ""` so builds work both locally at `/` and under `/open-recorder/` when `GITHUB_PAGES=true`.
- Keep download links synced dynamically with `https://api.github.com/repos/2noScript/open-recorder/releases/latest` (with a fallback to `https://github.com/2noScript/open-recorder/releases/latest`).
- Verify changes from `web/` before committing: `bun run typecheck`, `bun run lint`, and `GITHUB_PAGES=true bun run build`.
