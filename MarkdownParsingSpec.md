# Markdown parsing and preview

This document describes the current implementation. See the [note page and preview editor spec](PreviewEditorSpec.md) for the target design.

## Current flow

```text
MarkdownDocument.editorContents → PreviewEditor.text → MarkdownParser.source
                                                        ↓
                                                   MarkdownAst
                                                        ↓
                                                 MarkdownRegion
                                                        ↓
                                                 MarkdownNode
```

The document owns the editable Markdown and handles file operations. The preview passes source snapshots to its parser between region edits. Parsing leaves the document source intact.

## C++ responsibilities

- `MarkdownParser` accepts a source string, runs md4c and maintains the AST. Changing the source triggers a full parse. `reparse()` explicitly repeats it. The preview enables asynchronous parsing, which coalesces pending requests and discards results for older revisions. Region model updates run on the QML thread.
- `MarkdownAst` is the stable QObject root. Its `children` property exposes the ordered region collection and notifies when that collection changes.
- `MarkdownRegion` is a QObject with an ID, UTF-16 `sourceStart` and `sourceLength`, and semantic children. Range and children changes have separate notifications.
- `MarkdownNode` is a C++ value type containing a type name, text, attributes, children and a block flag. Semantic nodes have no live properties or source ranges.

The parser owns the root and the root owns its regions through QObject parenting. Region IDs are session-local. Reconciliation retains matching prefix and suffix regions and can reuse a single changed region between them. Splits and merges can create new IDs. Removed regions are deleted later.

## Parsing and ranges

The adapter uses md4c's block, span and text callbacks to build the semantic tree. It enables `MD_FLAG_STRIKETHROUGH` and `MD_FLAG_TASKLISTS`. Adjacent text callbacks are combined. Link and image destinations, heading levels, list task state, ordered-list starts and code languages are retained where available. Obsidian image embeds in normal text runs also produce image nodes.

The parser first parses the full source. It proposes region boundaries at blank lines, parses candidates and extends them until their nodes match the next nodes in the full parse. A bounded amount of extra parsing is allowed. If matching fails or the budget is exceeded, the parser uses a single document-sized region.

Ranges use half-open UTF-16 indices into the parser's source string. They include the final nonblank line ending where present. Separating blank lines and source without rendered nodes can remain in gaps. A region can contain several semantic nodes. Task list items expose a UTF-16 position for the character inside their Markdown checkbox marker.

Matching the current AST is a conservative grouping heuristic. It cannot establish that future edits will be independent of neighbouring regions or document-wide references. Region edits use a full parse after the session ends.

## QML and preview

```js
var region = parser.root.children[0]
var raw = parser.source.substring(region.sourceStart,
                                  region.sourceStart + region.sourceLength)
var nodes = region.children
```

The root exposes region objects. Reading a region's `children` converts its value nodes into QML-compatible maps and lists. These values are snapshots. A region emits `childrenChanged` when its semantic tree changes.

`PreviewEditor` traverses the semantic nodes and generates a formatted, read-only view. Text leaves are escaped before insertion into the generated markup. The document resolves image URLs against its own vault and note path. Obsidian image embeds use the vault file index for unique filename or trailing-path matches, and the preview refreshes when the index changes. Image labels and inline image objects are ignored when mapping a tap on surrounding rendered text back to the source. Animated and inverted images use the rich-text layout's image position for a QML overlay.

Tapping a displayed text region mounts a native text area for its raw Markdown. Images open or follow their links on tap and offer a context menu on press-and-hold. Image resizing and removal use the region and the rendered image's ordinal, because md4c provides no image span offsets. Candidate label edits are reparsed and must preserve the rest of the semantic tree, the selected image's destination and caption, and its reference target. Removal temporarily replaces each candidate span with a text marker and verifies that the marker occupies exactly the selected image's position in the parsed tree before deleting that span. The document validates the captured note snapshot before either operation. Only the changed source slice is applied; if no candidate can be verified within the parsing budget, source editing remains available. Committed changes update the underlying source slice without rebinding the field. The preview refreshes after editing ends. Tapping another region opens it after reconciliation. Tapping below the note or focusing the filename closes the editor. The `finishOnKeyboardHide` property lets both keyboard-dismissal variants be tested on-device. Manual save and autosave share the same document session.

When enabled in settings, the preview shows a keyboard-styled toolbar above the software keyboard during region editing. Bold, italic and strikethrough wrap the selection or insert paired markers. Link inserts Markdown link syntax and selects the label or URL placeholder.

Heading and list keys apply their last chosen option on tap. Holding a key opens a bubble with H1–H6 or checkbox, bulleted and numbered lists. While holding the key, slide to highlight an option, then release to apply it. Heading changes the current line. Lists operate on the selected lines or the current line. Commands edit the native text document and restore the cursor or selection without reparsing.

## File layout

The implementation uses

- `markdownast.h/.cpp` for `MarkdownNode`, `MarkdownRegion`, `MarkdownAst` and QML conversion.
- `markdownparser.h/.cpp` for the md4c adapter, region construction and reconciliation.

The closely related AST types share a file pair.
