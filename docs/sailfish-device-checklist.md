# Sailfish device checklist

Use Portlight Dev and a disposable vault. Include a nested note with Unicode, CRLF line endings, frontmatter, wrapped formatted text, nested task lists, and local and remote images. Enable prediction on the Sailfish keyboard.

## Vault launch

- [ ] With no registered vaults, check that **Add your first vault** opens the folder picker. Register one vault and restart. Check that it opens automatically and its menu has no launch option.
- [ ] Register a second vault and restart with no launch choice. Check that the Vaults view appears. Open a vault and use Back from its root to return to Vaults.
- [ ] Select **Open on launch** for the second vault and restart. Check that it opens. Select **Stop opening on launch**, restart again, and check that the Vaults view appears.

## Editing and saving

- [ ] Open an existing note, create an empty note from the vault browser, and create a Quick note. Switch between Source and the preview editor, save, reopen, and check that the edits and untouched Markdown survive.
- [ ] In the preview editor, tap inside a wrapped word, bold text, and a task label. Check the cursor placement, including after changing the length of an earlier region. Toggle a nested task after Unicode text and check that only its checkbox marker changes.
- [ ] With no selection or pending autocorrection, use Backspace next to a space or Markdown marker and after Unicode text. Check selection and undo. Use both a toolbar tap and a press-and-hold option with text selected. Check that the command uses the selection and keeps the editor open.
- [ ] Dismiss the keyboard with composition pending, tap below the note, and tap another region. Check that the previous region returns to rendered text and committed edits survive. Background and resume the app with an unsaved draft and check that it is still available.
- [ ] Rename a note and try an existing filename. Check that a name conflict preserves the draft. Try Back during autosave and after saving. Make a newer edit during a save and check that it remains marked unsaved until written. Modify or delete the file externally, check that the draft is preserved, and save it as a copy.

## Images and vault browsing

- [ ] Check note-relative, reference-style, and Obsidian image embeds in a nested note. Open a linked image, check a missing-image fallback, and check GIF playback and dark-ambience inversion. With **Load remote images** off, open a note that contains a local image and an uncached HTTPS image. Check that the local image renders and the remote image stays unavailable. Turn the setting on and check that the same remote image renders.
- [ ] Insert an attachment from the vault, gallery, and a URL, including with a selection. Check that picker cancellation leaves the note and vault unchanged.
- [ ] From a nested note, import a gallery image once with each **Save attachments in** option (**Vault root**, **Same folder as current note**, **Subfolder of current folder**, and **Specified vault folder**). Use a new folder for each custom option. Check that the copy is saved in the selected destination and the embed renders after reopening the note.
- [ ] Choose different attachment locations in two vaults and restart. Check that each vault retains its own setting. While browsing the first vault, create a Quick note configured to save in the second vault. Import a gallery image there and check that the second vault's attachment setting determines the destination.
- [ ] Press and hold an image to edit its source, resize it, copy its destination, and remove it. With two identical embeds, check that resizing and removal affect only the selected embed and leave the attachment file in place. Cancel removal and try navigating away before the timer expires.
- [ ] While a filename-only embed is visible, add, rename, and remove its attachment externally. Check that the preview updates and that an ambiguous filename falls back. Switch vaults with a Quick note open in another vault and check that its attachments still resolve.
- [ ] Browse while the vault is indexing. Check folder contents, search, visibility of unsupported files, and attachment selection. Move or rename a populated folder externally and check that the browser shows its new location.
