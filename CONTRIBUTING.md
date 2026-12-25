# Contributing

Bug reports, new buddies, new stretches and translations are welcome.

## Run your copy

```sh
git clone https://github.com/atomosdovini/omarchy-omalife
ln -s "$PWD/omarchy-omalife" ~/.config/omarchy/plugins/io.github.atomosdovini.omalife
omarchy-shell shell rescanPlugins && omarchy plugin enable io.github.atomosdovini.omalife
```

Remove an installed copy first. After editing QML, run `omarchy-restart-shell` (QML is cached). Logs: `journalctl -t omarchy-shell -f | grep -i omalife`.

## Layout

| Path | What |
| --- | --- |
| `Service.qml`, `BarWidget.qml` | What the shell loads |
| `engine/*.js` | Pure logic: settings, scheduler, stats, words, skins. All tested |
| `core/` | Persistence and the bridge to the bar widget |
| `ui/` | The buddy window, its speech bubble and the panel |
| `skins/` | Built-in buddies |
| `art/` | Source sprite sheets, the cutter and the walk cycles |
| `bin/omalife` | Command-line helper |

## Before a pull request

```sh
node tests/run.mjs
omarchy plugin validate .
```

Add a test for any change to `engine/`. Lines the buddy says live in `engine/Words.js`; keep them short, kind and in both languages.
