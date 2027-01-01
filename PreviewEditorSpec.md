# Note page and preview editor

Portlight offers two ways to edit the same note. **Source** edits the whole Markdown file in one native multiline input. **Preview editor** renders the note and opens one region's Markdown source in place when the user taps it. Both work with the same unsaved document and use the same save and conflict handling.

## What the user sees

- The note page shows save status in the filename label and provides a way to switch editors and save manually. Switching editors keeps unsaved changes and, where possible, the user's place in the note. Renaming preserves the file extension and reports a name conflict without losing edits.
- In the preview editor, headings, paragraphs, emphasis, lists, quotes, and fenced code have distinct formatting. Tapping the body of a rendered region replaces it with its raw Markdown and places the cursor at the corresponding text. Only one region is open for editing at a time.
- A region is a contiguous piece of the file that can be mapped to the preview reliably. It may be a paragraph, a heading, or a larger unit such as a whole list or fenced code block. When the parser cannot map a smaller piece safely, use a larger region. Source remains available for content that has no visible preview.
- A single newline within a paragraph appears as a line break in the preview. The paragraph stays in one editing region.
- In either editor, Return continues a Markdown list at the current indentation. Text after the cursor moves to the new item. Numbered items advance by one, new task items start unchecked, and Return on an empty item ends the list.
- An empty note offers **Start writing** and opens an empty source field when tapped. If a nonempty note has no editable preview target or preview parsing fails, offer **Use source editor**.
- Tapping a task checkbox toggles its Markdown marker and uses the normal save behavior. Checked tasks display their text with strikethrough. Tapping the task text opens the region for source editing. Links and tables use source edits. Unfamiliar syntax stays in the source.

## Leaving a region

- When focus moves from the region to another part of the note, such as the filename or another region, finish the active edit and return that region to its rendered view. Tapping blank space in the preview also finishes the edit. Tapping another region then opens it using the updated source ranges.
- The Markdown toolbar belongs to the active editor. Using it keeps the region open and preserves its selection as appropriate. An app interruption keeps the draft available on return.
- Dismissing the keyboard finishes the active edit and restores the rendered view, preserving pending text. Tapping the region opens it for editing again.
- Switching modes settles pending input-method composition and closes the region. **Save** settles composition and can leave the region open. Autosave writes committed text after a brief pause and leaves composition alone. The regular Silica Back gesture is available once the note is saved and composition is settled. A pending edit, in-flight save, or failed save keeps the note open.

## Implementation

- **Note page.** Owns note navigation, editor selection, the filename field, and save status. Browser open, new-note creation, and Quick Capture open the same document interface with a vault and a vault-relative note path.
- **Native editor.** Mount one editable text field for the current editing surface. Rendered rows and the inactive mode have no text fields bound to the draft. Load text into the field when opening a note or entering an edit, then let Qt own its text, cursor, selection, undo, and keyboard composition. Report committed user edits to the document without feeding the resulting Markdown back into the field. Apply toolbar commands through the active field's editing operations.
- **Document session.** Owns Markdown source, the saved baseline, and the current revision. Replace only the intended source range and preserve untouched text, including whitespace and line endings. Use the same vault-backed storage operations for both editors. Save atomically after checking for an external change. A successful save acknowledges only the revision written. On conflict, keep the draft and offer to save it as a copy or explicitly discard it and load the disk version if the file still exists. After saving a copy, the note page continues with that file. Autosave uses the same path as manual save and is enabled by default with a 300 ms delay.
- **Preview.** Derive display and source regions from the md4c parse. Keep the active region's layout stable during typing. After the edit ends, parse a source snapshot off the UI thread, then apply the result only if its revision is still current. Preserve the scroll anchor where possible. Start with a full parse and use the existing [range reconciliation approach](MarkdownParsingSpec.md#parsing-and-ranges). Save does not wait for a parse.

## Acceptance checks

The [demo vault fixture](harbour-portlight/assets/demo-vault) contains sample notes and offline attachments for manual regression checks. Copy the entire folder to a disposable vault to exercise it manually. Update `Preview editor.md` when supported Markdown or preview interactions change. The image examples exercise the preview image support, and the ordinary note links serve as source fixtures for future navigation support.

- Open an existing note, create an empty one from the vault browser, and create a Quick note. Edit in either mode, save, reopen, and verify the source.
- On the Sailfish device, test the on-screen keyboard with prediction enabled. With no selection or pending autocorrection, verify that Backspace removes the intended character and preserves the preceding space or Markdown marker. Test near `*` and with Unicode, across multiple regions, and after using the toolbar. Verify cursor, selection, and undo within the active input.
- Tap a region and type, then tap between regions or below the note. Verify that a blank-space tap closes the region and that tapping another region opens it. Try a toolbar tap and a press-and-hold option with text selected. Verify that the command uses the selection, keeps the keyboard open, and leaves the region editable. Dismiss the keyboard with pending composition and verify the edit is preserved and the rendered view returns, then reopen the region and try navigating back.
- Tap inside a word on a wrapped line, inside bold or linked text, and on a task label. Verify that typing starts by the tapped character. Repeat after changing the length of a region above the tap while it is still open.
- Edit content next to CRLF line endings, Unicode, and unfamiliar Markdown. Verify that untouched source remains exact. Change a fence or list boundary, and verify that the reconciled preview matches a fresh full parse.
- Tap checked and unchecked task boxes, including nested tasks and tasks after non-ASCII text. Verify that only the tapped marker changes in source and that tapping the task text still opens the region. Repeat with an earlier region open for editing.
- Edit during autosave and try Back before and after the latest edit is saved. Verify that Back becomes available after a successful save, newer edits stay dirty, and the filename label shows the save state. Repeat after an external modification or deletion, and verify that saving a copy preserves the draft and allows Back again.
