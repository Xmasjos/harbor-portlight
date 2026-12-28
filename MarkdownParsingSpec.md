# Markdown parsing and preview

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

The document owns the editable Markdown and handles file operations. The preview binds the source to its parser while visible. Parsing never writes to the document. The source editor remains available for editing the original text.

## C++ responsibilities

- `MarkdownParser` accepts a source string, runs md4c and maintains the AST. Parsing is synchronous. Changing the source triggers a full parse. `reparse()` explicitly repeats it.
- `MarkdownAst` is the stable QObject root. Its `children` property exposes the ordered region collection and notifies when that collection changes.
- `MarkdownRegion` is a QObject with an ID, UTF-16 `sourceStart` and `sourceLength`, and semantic children. Range and children changes have separate notifications.
- `MarkdownNode` is a C++ value type containing a type name, text, attributes, children and a block flag. Semantic nodes have no live properties or source ranges.

The parser owns the root and the root owns its regions through QObject parenting. Region IDs are session-local. Reconciliation retains matching prefix and suffix regions and can reuse a single changed region between them. Splits and merges can create new IDs. Removed regions are deleted later.

## Parsing and ranges

The adapter uses md4c's block, span and text callbacks to build the semantic tree. It currently uses standard Markdown with `flags = 0`. Adjacent text callbacks are combined. Link destinations, heading levels, ordered-list starts and code languages are retained where available.

The parser first parses the full source. It proposes region boundaries at blank lines, parses candidates and extends them until their nodes match the next nodes in the full parse. A bounded amount of extra parsing is allowed. If matching fails or the budget is exceeded, the parser uses a single document-sized region.

Ranges use half-open UTF-16 indices into the parser's source string. They include the final nonblank line ending where present. Separating blank lines and source without rendered nodes can remain in gaps. A region can contain several semantic nodes.

Matching the current AST is a conservative grouping heuristic. It cannot establish that future edits will be independent of neighbouring regions or document-wide references. Local reparsing and source replacement are not implemented.

## QML and preview

```js
var region = parser.root.children[0]
var raw = parser.source.substring(region.sourceStart,
                                  region.sourceStart + region.sourceLength)
var nodes = region.children
```

The root exposes region objects. Reading a region's `children` converts its value nodes into QML-compatible maps and lists. These values are snapshots. A region emits `childrenChanged` when its semantic tree changes.

`PreviewEditor` traverses the region children and displays plain text blocks. Its QML helpers collect inline text, preserve line breaks and traverse nested blocks. The parser does not expose a separate display-block list.

Tapping a displayed region opens its raw Markdown in a text area. Edits replace that slice in the document immediately. The parser keeps its original source while the region is active and reparses the current document when editing ends. Tapping another region opens it after reconciliation. Tapping below the note or focusing the filename closes the editor. Dismissing the keyboard leaves editing active. Saving still uses the document's existing manual save action.

When enabled in settings, the preview shows a keyboard-styled toolbar above the software keyboard during region editing. Bold wraps the selection or inserts paired markers. Heading 3 changes the current line. Bulleted and numbered lists operate on the selected lines or the current line. Commands update the raw draft and restore the cursor or selection without reparsing.

## File layout

The implementation uses

- `markdownast.h/.cpp` for `MarkdownNode`, `MarkdownRegion`, `MarkdownAst` and QML conversion.
- `markdownparser.h/.cpp` for the md4c adapter, region construction and reconciliation.

The closely related AST types share a file pair.

## Next steps

[SourceRegionEditingSpec.md](SourceRegionEditingSpec.md) describes the editing and autosave flow. Local parsing and 300 ms autosave remain pending. Full parsing remains available for changes that affect boundaries or document-wide context.
