# Changelog

## Unreleased

- The built-in buddies really walk: a walk cycle of 16 frames each, facing the way they go, instead of one pose flipped back and forth (which turned Mochi, drawn from the side, around at every step). The frames follow the ground covered, so feet do not slide at any size. Drip flows instead: it slides along, its tip trailing and drops pinching off behind, rests as a wobbling drop, and never rolls.
- Skins may list `steps`, the frames of a walk cycle, and `stride`, the ground one cycle covers; `rest`, a loop for standing still; and `"roll": false` for a buddy that never rolls.

## 1.1.1 (2026-12-24)

- The buddy and its panel always stay on screen. A position saved on a wider monitor, another layout or a scaled display (where it is counted in logical pixels) could put them out of sight.

## 1.1.0 (2026-12-24)

Thanks to @Himanshu-Koshti-lab for Zuzu and roaming (#1).

- Zuzu, a fourth built-in buddy: a curly-haired kid with flying goggles, drawn by `art/zuzu.py`.
- Roaming: with `"roll": true` (Settings, or `omalife roll`) the buddy rolls and walks along the bottom edge and sometimes walks up the left or right wall, resting a random 2 to 25 seconds in between. It stops for questions, remarks, the pointer, pauses and sleep.
- In a bottom corner the buddy now stands on the screen edge; dragging moves it sideways. Skins may give `ground`, the empty art rows under the feet.
- With several monitors a roaming buddy now and then walks over to the next one, leaving and arriving on the sides where they meet. `"roamScreens": false` keeps it on one. It never goes to a monitor showing a fullscreen window while it hides from those.
- A roaming buddy jumps onto the windows on its screen and walks along their tops. It rides along when a window moves, and falls when it closes, gets covered or its workspace goes away. `"climbWindows": false` turns it off.
- Throw it: drag a roaming buddy and let go, and it falls, bounces off the sides and rolls to a stop, or lands on a window. Put down gently against a wall, it stays there.
- It comes down from a wall before it falls asleep.
- Skins may list `roll` frames; skins without them tumble their normal pose.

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
