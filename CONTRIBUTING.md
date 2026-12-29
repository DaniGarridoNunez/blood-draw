# Contributing

For anything large, open an issue first. What you send in is under the [MIT license](LICENSE), like the rest.

## Before a pull request

```sh
blood check && blood lint && blood test
```

All three must pass. A new behavior comes with a test. Use made-up names, paths and pictures in tests, never real ones.

To see a change without opening a window:

```sh
./blood-draw --headless-render board.png --demo --width 1440 --height 900
```

`--run "Select all"` runs a command from the palette first, `--dark` takes the dark theme, `--retina` doubles the resolution
and `--frames N` sets how many frames run before the picture is taken.

## Where things are

Everything is in `src/`, apart from the Objective-C in `native/`.

| File | What it holds |
| --- | --- |
| `doc.blood` | Elements, looks, camera and paint order |
| `geom.blood` | Hit-testing, handles, snapping, guides, arrow bindings |
| `text_layout.blood`, `font_metrics.blood` | Line breaking and carets, from generated glyph widths |
| `sketch.blood` | The hand-drawn strokes and hatching, from each element's seed |
| `editor.blood` | Selection, clipboard, undo, grouping, alignment |
| `actions.blood` | The one table of commands behind keys, menus and the palette |
| `app.blood`, `pointer.blood`, `linework.blood` | Messages, pointer gestures, lines point by point |
| `typing.blood`, `text_edit.blood` | Inline typing, its keys, its undo and input methods |
| `render_plan.blood`, `marks_plan.blood` | Culling and batching of the board; selection marks |
| `canvas_view.blood` | Paints the plans and takes the board's input |
| `assets.blood` | Images: reading, scaling, turning, and which ones the window holds |
| `persist.blood`, `excalidraw.blood` | The `.bdraw` format and the `.excalidraw` import |
| `clipboard.blood` | Copies between windows |
| `lifecycle.blood`, `recovery.blood`, `prefs.blood` | Questions about unsaved changes, the copy for a crash, the user's settings |
| `export.blood`, `export_png.blood`, `font_subset.blood` | SVG and PNG export, and the letters an SVG carries |
| `fonts.blood`, `embedded_fonts.blood` | The fonts inside the program |
| `files.blood`, `platform_io.blood`, `file_dialog.blood` | Opening and saving, system dialogs and clipboard, the file browser |
| `chrome.blood`, `welcome.blood`, `inspector.blood`, `colors.blood`, `dialogs.blood`, `tooltip.blood`, `icons.blood` | Toolbar, panels, menus and dialogs |
| `mac_bridge.blood`, `native/` | Drops and trackpad gestures on a Mac, which Blood does not pass on |
| `main.blood` | Command line, window loop and PNG rendering |

After a font change, run `tools/gen_font_metrics.py` for `font_metrics.blood` and `tools/gen_embedded_fonts.py` for
`embedded_fonts.blood`. The head of each script says how. `tools/gen_icon.py` draws the layers of the app icon, and
`tools/gen_disk_window.swift` the background of the disk image.

## Where the app keeps things

| | Linux | macOS |
| --- | --- | --- |
| Settings | `~/.config/blood-draw` | `~/Library/Application Support/blood-draw` |
| Crash recovery and unpacked fonts | `~/.cache/blood-draw` | `~/Library/Caches/blood-draw` |

A `.bdraw` file is JSON, with the original bytes of every image inside. `BLOOD_DRAW_FILE_BROWSER=1` selects the built-in file
browser on Linux, and `BLOOD_DRAW_ASSETS` names a folder whose `fonts` go before the bundled ones.

## Releases

`scripts/release.sh` makes the signed and notarized disk image. It needs a paid Apple developer account, so you can leave it
alone. `NOTARY_PROFILE` names your notarytool Keychain profile.
