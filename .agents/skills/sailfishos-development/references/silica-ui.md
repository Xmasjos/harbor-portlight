# Sailfish Silica UI

Use Silica components and interaction patterns for native Sailfish applications.
Do not infer that a type exists just because it appears somewhere.

## Components

- Use `Page` as the standard page container.
- Use `PageHeader` for page headings.
- Use `SilicaListView` for standard scrolling lists.
- Use `ContextMenu` for contextual actions.
- Use `PullDownMenu` and `PushUpMenu` for page-level actions.
- Use `Dialog` and Silica dialog components for modal interaction.
- Use `TextField` and other Silica inputs for native forms.
- Check component availability in the target SDK.

## Interaction

- Prefer touch-friendly controls and spacing.
- Follow Sailfish navigation and page-stack conventions.
- Use platform gestures and menus where appropriate.
- Avoid desktop-style toolbars, tiny controls and hover-dependent interaction.
- Keep primary actions discoverable.

## Layout

- Use anchors, layouts and Silica sizing conventions appropriately.
- Avoid fixed dimensions unless required.
- Account for varying screen sizes and orientation.
- Use platform themes and palette values rather than hard-coded colors.
- Check behavior with the device's theme and font scaling.

## Compatibility

- Verify imports and component properties against the installed Silica version.
- Do not assume current Silica documentation describes the target SDK.
- Prefer existing project patterns when documentation is ambiguous.