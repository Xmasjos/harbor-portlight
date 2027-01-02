---
name: sailfish-theming
description: Apply Sailfish Silica application conventions when implementing or reviewing QML UI, including styling, touch behavior, menus, editors, and navigation.
---

# Sailfish Silica application pitfalls

Apply these checks when changing app UI or reviewing QML:

- **Covers:** show a useful summary and shortcuts for common actions.
- **Colors:** interactive content uses `Theme.primaryColor`, descriptive labels use `Theme.highlightColor`; custom labels and icons switch to `highlightColor` while pressed.
- **Layout:** use `Theme` colors, dimensions, margins, and font sizes. Align custom text/control content with `Theme.horizontalPageMargin`; typical top/bottom spacing is `Theme.paddingLarge`.
- **Touch:** make touch areas at least `Theme.itemSizeSmall`; prefer `Theme.itemSizeMedium` or larger. Put spacing inside touch areas where practical.
- **Controls:** use standalone buttons only as a last resort. Prefer `TextSwitch` for toggles, `ValueButton` for pickers, `ComboBox` for choices, and menus or gestures where appropriate. Disable dependent controls without clearing their values.
- **Pulley menus:** keep `PullDownMenu`/`PushUpMenu` to four actions or fewer. Hide a menu that has no available actions.
- **Scrolling:** add the matching scroll decorator to views whose content can extend off-screen.
- **Gestures:** use dialog accept/reject gestures, page-stack back navigation, and pulley menus instead of duplicate accept/cancel, back/exit, or toolbar controls.
- **Text editors:** set both `placeholderText` and `label` on every `TextField` and `TextArea`; describe the expected input.
- **Enter key:** configure each single-line editor's `EnterKey` action and icon for next, accept, or close, as appropriate.
- **Navigation:** replace pages in repeated/deep flows when pushing would make the page stack unwieldy.
- Check Silica component defaults before overriding their behavior or styling.

Reference: [Common Pitfalls in Sailfish Application Development](https://sailfishos.org/develop/docs/silica/sailfish-application-pitfalls.html/).
