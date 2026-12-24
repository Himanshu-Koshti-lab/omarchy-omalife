<p align="center"><img src="docs/media/hero.png" alt="OmaLife: a pixel buddy in the corner of an Omarchy desktop asking for a stretch break" width="100%"></p>

<h1 align="center">OmaLife</h1>

<p align="center"><b>A tiny pixel buddy that keeps you healthy at your desk.</b><br>
It lives in the corner of your Omarchy screen all day. When it's time, it asks you to drink water, stretch your neck, get up and walk.<br>
Its mood mirrors how well you looked after yourself, and a year of green squares shows the habit growing.</p>

<p align="center">
  <a href="https://atomosdovini.github.io/omarchy-omalife/">Website</a> ·
  <a href="#install">Install</a> ·
  <a href="#make-your-own-buddy">Make your own buddy</a>
</p>

---

You sit for hours. You forget to drink water until you have a headache, and your neck reminds you at 6 pm what you did to it at 10 am. Break timers exist, but you mute them by Tuesday.

OmaLife is a break reminder you won't mute, because it's not a timer: it's a little friend. It blinks, breathes and naps in the corner of your screen. When you've been at it too long, it waves at you with something small to do. Do it and it cheers. Ignore it and it insists, gets dramatic, and finally gives up looking disappointed. That's the whole trick.

## What it does

- **Asks at the right time.** Water every 45 min, a stretch every hour, a walk every 90 min, an optional 20-20-20 eye break. Every interval is yours to change.
- **Shows you what to do.** Seven rotating desk stretches for your neck, shoulders, wrists, back and chest, one short line each.
- **Done, Later or Skip.** One click. Later comes back in 10 minutes. Ignored, it nudges twice, then counts it as missed.
- **Never nags at the wrong time.** Only counts minutes you're actually at the keyboard. Quiet while a window is fullscreen (calls, films, games), during quiet hours, or when you hit *Pause 1 h*.
- **Knows you got up.** Away for 5+ minutes? That's a break: the stretch timer resets and a walk is logged for you.
- **A mood that mirrors your day.** Fresh, thriving, happy, okay, tired, wilting. You'll see it on its face before you read any number.
- **A streak and a year of squares.** A day counts when you took 70% of its breaks. Days you're not at the computer never break the streak. Click the buddy for today's count and a GitHub-style year.
- **Four buddies, and room for yours.** Sprout, Drip, Mochi and Zuzu come built in; a skin is a folder of PNGs and a small JSON file.
- **English and Português.** Follows your system language, or pick one.
- **Light and private.** One timer a minute inside the Omarchy shell. No network, no accounts, no telemetry. Your history is a JSON file on your disk.

<p align="center"><img src="docs/media/buddies.png" alt="Sprout, Drip and Mochi, the three built-in buddies, in their twelve poses" width="100%"></p>

<p align="center"><img src="docs/media/panel.png" alt="The panel: today's breaks, the streak and a year of squares" width="80%"></p>

## Install

```bash
omarchy plugin add https://github.com/atomosdovini/omarchy-omalife --enable
```

Your buddy appears in the bottom-right corner and introduces itself. The bar gets a tiny face with your streak.

Optional command-line helper:

```bash
ln -s ~/.config/omarchy/plugins/io.github.atomosdovini.omalife/bin/omalife ~/.local/bin/omalife
```

### Remove

```bash
omarchy plugin remove io.github.atomosdovini.omalife
```

Your history stays in `~/.local/state/omalife/` and your settings in `~/.config/omalife/`, in case you come back. Delete both folders to forget everything.

## Using it

| Do this | And |
| --- | --- |
| Click the buddy | Opens the panel: today, streak, your year, settings. While it's asking, a click shows the question again. |
| Right-click the buddy | It says something. |
| Drag the buddy | Put it anywhere along the edges; it remembers. |
| Bar icon | Click for the panel, middle-click to hide or show the buddy, right-click answers *Done* while it's asking. |
| `+` on a habit in the panel | Logs a break you took on your own. |

Hotkey ideas for `~/.config/hypr/bindings.conf`:

```
bind = SUPER ALT, B, exec, omarchy-shell omalife panel
bind = SUPER ALT, D, exec, omarchy-shell omalife done
```

## Settings

Everything common is in the panel (click the buddy, then **Settings**): which habits and how often, buddy, size, corner, language, streak goal, little remarks, quiet during fullscreen.

The rest lives in `~/.config/omalife/settings.json`, which is watched, so edits apply live:

```jsonc
{
  "habits": {
    "water":   { "on": true,  "every": 45 },
    "stretch": { "on": true,  "every": 60 },
    "move":    { "on": true,  "every": 90 },
    "eyes":    { "on": false, "every": 20 }
  },
  "quietStart": "22:00",   // no reminders between these times
  "quietEnd": "08:00",
  "awayMinutes": 5,        // away this long counts as a break
  "snoozeMinutes": 10,     // what "Later" means
  "goal": 70,              // % of a day's breaks that keeps the streak
  "name": "",              // rename your buddy
  "layer": "top",          // "bottom" keeps it under windows
  "monitor": "",           // output name, e.g. "DP-1"; empty = focused at startup
  "roll": false,           // true: roll and walk along the bottom and up the side walls
  "roamScreens": true,     // when roaming, visit the other monitors too
  "climbWindows": true,    // when roaming, jump onto windows and walk along their tops
  "reducedMotion": false
}
```

## Command line

```bash
omalife status          # JSON: mood, streak, next break, today
omalife done            # answer the current break (also: later, skip)
omalife log water       # you drank without being asked
omalife remind stretch  # ask me right now
omalife roll            # roaming the screen edges on or off
omalife pause 30        # quiet for 30 minutes; omalife resume
omalife say "Deploy finished!"
```

Every command is also `omarchy-shell omalife <command>`, so scripts and keybindings need nothing else.

## Make your own buddy

A buddy is a folder in `~/.config/omalife/skins/<id>/` with a `skin.json` and square PNGs:

```json
{
  "name": "Pixel",
  "author": "you",
  "size": 32,
  "accent": "#ff9ecd",
  "frames": { "idle": "idle.png", "blink": "blink.png", "drink": "drink.png" }
}
```

Only `idle` is required. The full set is `idle`, `blink`, `call`, `alert`, `drink`, `neck`, `reach`, `walk`, `cheer`, `sad`, `sleep` and `proud`, and any missing pose falls back to a close one. `size` is the art size in pixels; OmaLife scales it by whole device pixels so it stays crisp at any monitor scale. It shows up in **Settings → Buddy** right away. See [docs/skins.md](docs/skins.md) for poses, tips, and how the built-in buddies were made from one AI-generated sprite sheet with `art/cut.py`.

## How it decides

- Only minutes with someone at the keyboard count (no input for 90 s = away). Fullscreen, quiet hours and pauses freeze the timers too.
- One question at a time, the most overdue first, at least 3 minutes apart.
- Unanswered: a nudge at 2 and 5 minutes, then it's missed at 9.
- Back from 5+ minutes away: stretch, walk and eye timers reset, and a walk is logged if one was at least half due. Water still needs drinking.
- The computer was off or asleep? Same as being away.

## Honest notes

- It reminds; it does not force. A stricter mode that dims the screen for the length of a stretch is planned as an option.
- Sprites were generated with an AI image model from text prompts, then cut, cleaned and palette-reduced by `art/cut.py`. The source sheets are in `art/source/`.
- This is not medical advice. If something hurts, see a professional.

## Contributing

Issues and pull requests are welcome, especially new buddies and stretches. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT. See [LICENSE](LICENSE).
