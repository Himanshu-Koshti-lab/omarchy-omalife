# Changelog

## 1.0.1

- History is only written after a clean read. If `state.json` cannot be read (for example a permission error), the session runs in memory and the file is left untouched. A file that does not parse is copied aside and the copy is read back before the original is ever replaced.
- Every text the buddy shows is rendered as plain text, so messages sent with `omalife say` (or names in settings and skins) can never be read as markup or load anything.

## 1.0.0 (2026-12-23)

First release.

- A pixel buddy in a screen corner that asks for water, stretches, walks and optional eye breaks, each on its own interval of active time.
- Done / Later / Skip; nudges twice when ignored, then counts the break as missed.
- Away time, fullscreen windows, quiet hours and pauses never count; coming back after 5+ minutes counts as a break.
- Mood from today's breaks, a streak, a best streak and a 53-week heatmap in the panel.
- Three built-in buddies (Sprout, Drip, Mochi) and user skins in `~/.config/omalife/skins/`.
- English and Brazilian Portuguese.
- Bar widget, `omarchy-shell omalife` IPC and the `omalife` command.
