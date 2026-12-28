# Source-region editing

## Goal

Extend the [Markdown parsing flow](MarkdownParsingSpec.md) with editable source regions in the preview. Keep md4c unmodified. A region can contain several AST nodes, and the original Markdown remains the source of truth.

The normal path updates source immediately, saves after inactivity, and reparses only the affected region when safe. A full-document parse remains available at all times.

## Model

The parser owns a stable `MarkdownAst` root. Its children are live `MarkdownRegion` objects. Each region owns its source range and plain C++ `MarkdownNode` children.

```js
parser.root.children[0]       // MarkdownRegion
region.id
region.sourceStart
region.sourceLength
region.children              // semantic nodes as QVariant maps and lists
```

- Regions notify QML when their range or children change. The root notifies when its region collection changes.
- Semantic nodes are value types. QML receives a snapshot of a region's children when the property is read.
- The preview traverses the AST directly. The parser has no separate display-block model.
- Ranges are half-open UTF-16 offsets into the current `editorContents` string, using Qt indexing.
- Store source once in the document. Read a region's raw Markdown with `mid(start, length)`.
- Region IDs are session-local and stable while the region survives. A split or merge may create new IDs.
- Preserve separators and source not represented by md4c, such as reference definitions. Gaps are the source between region ranges, including any leading and trailing source. Keep them unchanged during region edits. Never regenerate the document from AST text.
- Track the source revision associated with the AST. Do not apply a range to a different revision without updating it.

## Region construction

Parse the full document with md4c. Propose source boundaries independently, initially at blank-line runs. Parse the proposed regions and compare their combined AST with the full parse, accounting for equivalent adjacent text leaves.

If the results differ, merge neighbouring candidates and retry within a bounded amount of work. Fall back to a single document-sized region when correspondence is uncertain. This comparison checks the current result and does not guarantee that future edits will remain local.

Keep separating blank lines in gaps where practical. Preserve exact line endings, whitespace and unrepresented syntax. Source without a rendered node remains accessible through the source editor. Test boundaries around fences, lists, quotes, setext headings, HTML blocks and reference definitions. Do not infer complete ranges from md4c text pointers.

The initial implementation uses blank-line candidates, extends a candidate until its nodes match the next full-parse nodes, and falls back to one region if matching fails or the work budget is exceeded. Ranges include the line ending of the final nonblank line. Reparse retains matching prefix and suffix regions and can reuse a single changed region between them. Splits and merges can create new IDs.

`MarkdownParser.reparse()` rebuilds the full AST and ranges explicitly. Changing `source` also performs a full parse. The preview derives its plain-text display from region children.

## Editing units

Keep the choice of editing unit separate from region construction. Begin by editing a whole region as raw Markdown. Later, the preview can offer per-line, paragraph or checkbox interactions where a verified source slice is available.

A smaller interaction may replace a verified slice inside its owning region. If the slice is unknown, open the region editor. Different interaction styles share the same source replacement and saving path.

## Edit and save flow

The preview supports raw region editing. It updates the document on each edit, freezes the parser source during the session, and reparses when editing ends. Tapping another region opens the reconciled region at the adjusted source position. Tapping below the note or focusing the filename closes editing. Keyboard dismissal keeps editing active. Manual saving remains available. The autosave and local-parse steps below are planned.

1. Open a region's raw source in a stable editor.
2. On each user edit, replace the corresponding slice in `MarkdownDocument.editorContents`. Update the region length and shift subsequent ranges by the UTF-16 length difference.
3. Keep the active editor and cursor intact. Mark the region's parsed children stale while editing.
4. After 300 ms of inactivity, request a document save if modified. Saving uses the current source snapshot and requires no parse.
5. On leaving the region, refresh its parsed children if the boundaries and context remain safe. Otherwise reconcile a larger area or perform a full parse.

If a save is already running, retain the need to save newer changes and retry when the document is idle. A successful save acknowledges only the snapshot sent to the worker. Keep newer edits dirty. Surface save failures and retain the source in memory for retry.

Saving does not reload the file or replace the active editor. External changes follow the document's conflict handling.

## Parsing and reconciliation

Local parsing is appropriate only when the region can be interpreted independently. Editing a fence, list boundary or other block delimiter can affect adjacent regions. Reference definitions can affect distant links.

- If the edit may cross a boundary or change document-wide context, expand the parse scope or use the full parse.
- A standalone region parse can resolve references differently from the full document. Use the full parse when such context is needed or cannot be ruled out.
- Start conservatively. Full parsing on region exit is acceptable until tests establish safe local cases.
- Full reconciliation rebuilds regions from the current source. Preserve IDs where correspondence is clear and replace affected regions otherwise.
- If parsing becomes asynchronous, discard results whose source revision is stale. Never overwrite newer source or active input with a parse result.

Expose an explicit full-parse operation for source-editor changes, reloads, recovery and diagnostics. Do not require it for saving.

## Preview

Render each region from its children. The initial renderer can continue showing plain text blocks. Opening an editor replaces the region's presentation with its raw source. After reconciliation, update the affected presentation and preserve scroll position where practical.

## Acceptance checks

- Editing one region preserves all source outside the replaced slice, including gaps and line endings.
- Repeated edits update later offsets correctly with non-BMP Unicode and multiline input.
- Autosave works during an active edit without resetting the cursor or invoking a full parse.
- Edits made during an in-flight save remain dirty and are saved on a later successful attempt.
- Boundary-changing edits and reference changes produce the same result as a full parse after reconciliation.
- Ambiguous source mappings remain editable as larger regions without losing source.
- Full parsing is available independently of local parsing and saving.
