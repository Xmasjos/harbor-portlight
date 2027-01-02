# Portlight

Portlight is an unofficial native SailfishOS companion for working with an existing Obsidian vault. It works with the vault's files; it does not run Obsidian or its plugins.

## Vault and notes

**Vault**:
A user's locally available collection of notes and related files; its files are the source of truth. A vault can have a custom display name without renaming its folder.

**Note**:
A Markdown file in a vault.

**Template**:
A Markdown note in the vault's designated template folder or one of its subfolders. Portlight can expand its variables when creating a note or inserting its contents into an open note.

**Default template**:
An optional template used for new notes in a vault. Quick notes can inherit the default from their destination vault.

**Markdown source**:
The plain-text contents of a note, including Markdown and unfamiliar syntax; the source being edited, not a rendered preview.

**Attachment**:
A non-note vault file, such as an image, that a note can link to or embed.

## Capture

**Quick note**:
A timestamp-named Markdown note for jotting down text. Saved in the configured quick-note folder, regardless of the folder being browsed.

## Editing

**Preview editor**:
A native editing view that renders Markdown and opens a region's source for editing when tapped.
_Avoid_: Preview mode

**Source region**:
A contiguous range of Markdown source that the preview can open for editing as a unit.

**External change**:
A change to an open note made outside the app; treated as a save conflict to prevent silently overwriting the newer file.
