# Making a buddy

A buddy (skin) is a folder:

```
~/.config/omalife/skins/<id>/
  skin.json
  idle.png
  blink.png
  ...
```

`<id>` is lowercase letters, digits, `.`, `_` or `-`. A user skin with the same id as a built-in one (`sprout`, `drip`, `mochi`) replaces it.

## skin.json

| Key | Required | What |
| --- | --- | --- |
| `name` | yes | Shown in the panel and in the buddy's lines (24 characters max) |
| `size` | yes | Width and height of every frame in art pixels (8 to 128) |
| `frames` | yes | Pose → PNG file name in the same folder; `idle` is required |
| `roll` | no | 2 to 32 PNG names: one full clockwise turn, evenly spaced, starting upright. Without it the buddy tumbles its normal pose; `false` means it never rolls and walks instead |
| `steps` | no | 2 to 32 PNG names: one full walk cycle, evenly spaced, facing left (mirrored to walk right). Without it the buddy flips its `walk` pose back and forth, which only suits one that faces you |
| `stride` | no | 2 to 256: art pixels of ground one walk cycle covers (default 40% of `size`). A planted foot should move back `stride` / number of steps per frame, then it does not slide |
| `rest` | no | 2 to 32 PNG names: a loop for standing still, 200 ms a frame, blinks included. Without it the buddy breathes its `idle` pose and blinks |
| `ground` | no | 0 to 16: empty art rows under the feet, so the buddy stands right on the bottom edge |
| `author` | no | Credit |
| `accent` | no | `#rrggbb` used for the sleeping "z" |

## Poses

| Pose | Used when | Falls back to |
| --- | --- | --- |
| `idle` | most of the time | (required) |
| `blink` | every few seconds | `idle` |
| `call` | asking for a break (alternates with the habit pose) | `alert` |
| `alert` | eye breaks | `idle` |
| `drink` | water | `call` |
| `neck` | neck and shoulder stretches (mirrored back and forth) | `reach` |
| `reach` | arm, wrist, back and chest stretches | `cheer` |
| `walk` | walks (mirrored to look like stepping, unless the skin has `steps`) | `idle` |
| `cheer` | a break was taken | `proud` |
| `proud` | the day just started counting for the streak | `idle` |
| `sad` | skipped or missed; a wilting mood | `idle` |
| `sleep` | you're away, or quiet hours | `blink` |

## Tips

- Draw every frame on the same square canvas with the feet on the same row, one empty row below. The buddy is anchored by its bottom edge.
- Keep a dark outline: the buddy sits on every theme and wallpaper.
- Hard pixels only (no anti-aliasing). OmaLife scales by whole device pixels.

## From one AI sprite sheet

The built-in buddies came from a single generated image each: 12 poses in a 4×3 grid. `art/cut.py` splits the grid, finds the art-pixel size, samples one colour per art pixel, removes glow and haze, reduces everything to a shared 16-colour palette and writes frames on one canvas with a common baseline:

```bash
python -m venv /tmp/v && /tmp/v/bin/pip install pillow numpy
/tmp/v/bin/python art/cut.py art/source/sheet-v1.png out \
  idle,blink,call,alert,drink,neck,reach,walk,cheer,sad,sleep,proud
```

Prompt shape that worked: *"Pixel art sprite sheet of one cute virtual pet character in classic Tamagotchi style, crisp hard pixel edges, limited palette, thick dark outline. The character: … Exactly 12 poses of the SAME character in a strict grid of 4 columns and 3 rows … Row 1: idle; blinking; waving with an exclamation mark; surprised. Row 2: drinking from a glass of water; tilting to stretch its neck; arms straight up; walking. Row 3: jumping with sparkles; sad; sleeping; proud with a star. Plain background, no text."*

The walk cycles are drawn from the walk poses by `art/walk.py` (Zuzu's by `art/zuzu.py`).

Then look at every frame at 1× and 4× and fix the odd pixel by hand.
