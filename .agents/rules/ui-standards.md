---
trigger: always_on
description: Script Pro visual design tokens, typography, radii, shadcn/ui usage, and overlay interaction rules.
---

# UI Standards

- Use the Script Pro dark palette defined in `desktop/src/index.css` (and mirrored in `web/src/app/globals.css`).
  - Frame `#181818`, sidebar/nav `#202020`, card/panel `#262626`, secondary/toolbar `#2e2e2e`, popover/dialog `#333333`, border/muted `#363636`, and teal `#36b5ba` for primary actions and active states.
  - Keep `desktop/` single-theme dark (`defaultTheme="dark"` in `desktop/src/main.tsx`) to match the native dark window frame (`#181818`).
- Use bundled `Inter Variable` (`@fontsource-variable/inter`) in `desktop/` and `Inter` in `web/`. Keep root font size at `16px`; use `12px`/`18px` for body, buttons, inputs, menus, and list items, `11px`/`16px` for captions, and `14px`/`20px` for card/dialog titles.
- Use `4px` radius (`rounded-sm`) for buttons and inputs, `6px` (`rounded-md`) for menus, and `8px` (`--radius: 0.5rem`, `rounded-lg`) for panels and dialogs.
- Keep UI consistent with `shadcn/ui` (`desktop/src/components/ui/`, `web/src/components/ui/`) and `lucide-react` icons; provide clear `aria-label` or tooltips for icon-only buttons.
- The recording overlay window (`/?window=overlay`: mouse highlighter, keystroke display) must manage mouse pass-through (`setIgnoreCursorEvents`) so it does not block clicks to underlying applications while recording.
