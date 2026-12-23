# Changelog

All notable changes to **ClipV** will be documented in this file.

## [1.1.0] - 2026-12-23

### Added
- **Emoji & Symbols tab** (Windows `Win+V`-style) with searchable 8-column grid, categories (`All`, `Recent`, `Smileys`, `Hands`, `Symbols`, `Mac`, `Math`, `Tech`), Mac key glyphs (`⌘`, `⌥`, `⇧`, `⌃`, `↵`, `⌫`, ``), currencies (`₹`, `$`, `€`, `£`, `¥`, `₿`), arrows, and recently used tracking.
- **Drag-and-drop & keyboard reorderable pins** — Drag pinned items by their handle (with live drop-target line) or press `⌥↑` / `⌥↓` to reorder; pin order persists across restarts.
- **Homebrew Cask** (`Casks/clipv.rb`) so users can install via `brew install --cask VAIBHAV0526/clipv/clipv`, plus `scripts/update_cask.sh` helper.
- New unit tests covering pin reordering/persistence and emoji catalog search/recents.

## [1.0.0] - 2026-12-23

### Added
- Native macOS menu bar clipboard history app inspired by Windows `Win+V`.
- Floating translucent `NSPanel` popup with smart text-caret / mouse-cursor positioning.
- Global hotkey support via Carbon `RegisterEventHotKey` (defaults to `⌘⇧V`, customizable with presets and live key recorder).
- Support for text, rich text (RTF), URLs, hex/RGB colors with live swatches, code snippets, images with thumbnails, and Finder file copies.
- **All** and **Pinned** tabs, instant search, quick paste (`⌘1`–`⌘9`), plain-text paste (`⇧↵`), pin/unpin (`⌘P`), copy-only (`⌘C`), and delete (`⌘⌫`).
- Direct auto-paste via Accessibility API with graceful copy-only fallback.
- Privacy-first filtering for concealed/transient pasteboard types and password managers, plus editable ignored app bundle IDs.
- Local atomic JSON + image persistence with configurable history limits and ephemeral mode.
- CoreGraphics `.icns` app icon generator, `.app` / `.dmg` / `.zip` packaging script, unit tests, and GitHub Actions CI & Release workflows.
