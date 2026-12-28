# Preview editor spec

- **Purpose:** Edit notes through their formatted document while keeping the Markdown file as the content source. This editor does not add a raw-source editing surface.
- **Name:** The filename is editable and changes rename the note file. Pass edits through the existing `onTitleEdited callback`; preserve the extension and prevent conflicts without losing edits.
- **Content:** Support broad GitHub-Flavored Markdown, including task checkboxes, formatting, lists, links, fenced code, tables, and images. Preserve unfamiliar syntax without silently rewriting it, and visibly distinguish unsupported portions.
- **Direct editing:** Edit text in place; touch toggles task checkboxes. Tables allow cell-text editing, but structural row/column controls are out of scope. Tapping a code block makes it editable as plain multiline code.
- **Formatting:** Provide a compact, context-aware toolbar for bold, italic, strikethrough, links, headings, lists, quotes, inline code, and code blocks. Apply actions to selected text; without a selection, insert an editable placeholder and position the cursor usefully.
- **Links:** Tapping follows a link. Long-press offers **Edit**, **Open**, and **Copy**; editing exposes the label and URL without requiring Markdown syntax.
- **Images:** Render local and remote images. Remote loading is on by default and can be disabled in Settings. Provide basic add/remove controls; edit alt text and target as text.
- **Saving and status:** Use the normal autosave flow. Show a non-persisted status indicator at the bottom: **Saved**, **Saving**, **Unsaved changes**, **Save failed**, or **Renamed**. A rename status remains until another state replaces it. Retain edits and show the failure when saving fails; retry handling stays with the surrounding page.
