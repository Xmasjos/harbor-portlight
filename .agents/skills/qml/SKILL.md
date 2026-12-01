---
name: qml
description: Use when writing or editing QML files in this repository.
---

# QML

- Keep ternaries flat and binary. For three or more cases, use a lookup or helper; when possible, let the component that owns the value provide it.
- When performance matters, move parts to c++ instead of js in QML.
- Use `PullDownMenu.busy` for Silica loading feedback instead of a separate spinner.
- QML Live works for live-reloading already deployed QML.
