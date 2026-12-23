# OmaLife: a desk buddy that keeps you moving

Date: 2026-12-23. Status: approved in conversation ("manda bala, faz tudo").

## Intent

People who sit at a computer all day forget to drink water, stretch and get up.
OmaLife is a tiny Tamagotchi-style pixel buddy that lives in a corner of the
Omarchy desktop all day. It is good company most of the time, and when it is
time for a break it asks for one: drink water, roll your neck, stretch your
arms, stand up, take a short walk. Its mood reflects how well you looked after
yourself today; a streak and a GitHub-style year of squares show the habit
building up.

Goal: be the break reminder Omarchy users actually keep installed, and spread
because it is cute and genuinely useful. Public material in English, UI in
English and Brazilian Portuguese.

## Goals

- Always-present companion in a screen corner, crisp pixel art, theme-aware UI.
- Several habits with their own cadence: water, stretch (rotating exercises),
  stand/walk, optional 20-20-20 eye break.
- Mode 1 "remind": bubble with Done / Later / Skip. Ignored, it insists a
  couple of times, more dramatically, then gives up looking disappointed.
- Mood (thriving → wilting) from today's done vs. asked.
- Streak (a day counts at ≥ 70 % of the day's reminders done) and a 365-day
  heatmap in the panel.
- Time away (idle, locked) never counts against you; coming back after 5+
  minutes away counts as having moved.
- Skins: a folder with PNG frames and `skin.json`; built-in skin made with AI
  image generation, Tamagotchi pixel-art style.
- Bar widget (mood + streak), IPC/CLI, one-click pause.
- Installable with `omarchy plugin add`, listed in the marketplace, GitHub
  Pages landing page.

## Non-goals (v1)

- Mode 2 "break with countdown overlay" (designed for: a `strictness`
  setting exists, only `remind` is offered in v1).
- Accounts, sync, network, telemetry.
- Pomodoro / task tracking.

## Anti-goals

- Nagging that makes people uninstall: no sound by default, no reminders
  while fullscreen (meetings, video, games) or away, a quiet "Pause for 1 h".
- Guilt: the buddy never dies; a bad day just makes it droop.

## Constraints

- Omarchy 4.6 shell (Quickshell). Third-party plugins get a scoped `shell`
  API; no first-party services (DND) for non-bar plugins.
- Marketplace rules: root manifest, README with install/remove, license,
  `preview.png`/`preview.gif`, unique id `io.github.atomosdovini.omalife`.
- Must stay light: timers at minute granularity, animation only while visible
  and someone is at the keyboard.

## Approaches

1. **All in the shell (chosen):** `service` + `bar-widget` QML plugin; timers
   in QML, state persisted to JSON so restarts lose nothing. Native, themed,
   no extra process.
2. Shell UI plus a bash/python daemon for timers and data: survives shell
   crashes, but two moving parts and more for the marketplace to check.
3. Separate app outside the shell: not a native plugin. Dropped.

The user picked 1.

## Design

- `Service.qml`: owns settings, state, the scheduler tick, IPC
  (`omarchy-shell omalife …`) and the bridge to the bar widget.
- `engine/*.js` (pure, Node-tested): `Settings` (defaults/normalize),
  `Schedule` (active-time accumulation per habit, due/snooze/insist logic,
  away credit), `Stats` (day records, ratio, mood, streak, heatmap levels),
  `Skin` (validate `skin.json`), `Words` (phrases EN/pt-BR, exercises).
- `ui/Buddy.qml`: layer-shell window in the chosen corner, draggable, input
  mask on buddy + bubble only; `ui/Bubble.qml`; `ui/Panel.qml` (today,
  streak, heatmap, quick log, settings).
- Persistence: settings `~/.config/omalife/settings.json` (watched), state
  `~/.local/state/omalife/state.json` (atomic, debounced, corrupt-file
  backup), user skins `~/.config/omalife/skins/<id>/`.
- Scheduler: once a minute, if the user is active (IdleMonitor, not
  fullscreen, not paused, not quiet hours) each enabled habit gains a minute;
  at its interval it becomes due. Due → call; no answer → insist at +2 and
  +5 min; then missed. Later → due again in 10 min. Away ≥ 5 min resets
  stretch/move/eyes and logs a "move" as done if one was due or ≥ half due.
- Defaults: water 45 min, stretch 60, move 90, eyes 20 (off).

## Left to the builder

Sprite count/size, exact phrase list, panel layout, landing page design.
