# Native preview editor source-mapping spike

This is a technical test case for the native editing approach. It is not a
replacement for the product requirements in [PreviewEditorSpec.md](./PreviewEditorSpec.md);
the editor must continue to meet those requirements as implementation proceeds.

## Goal

Verify that one native, formatted document surface can edit Markdown while
keeping the original Markdown string as the content source. The test should
prove that visible cursor positions and selections can be mapped to the
intended source positions without rebuilding or normalizing untouched text.

## Scope

- Use one native editable document surface. Do not use a WebView or create a
  separate text input for each rendered block.
- Render paragraphs and ATX headings (`#` through `######`) as formatted
  document content. Heading markers may be visually hidden while the heading
  is inactive.
- Leave unsupported Markdown syntax visible and clearly distinguish it from
  rendered content. Do not interpret or rewrite it.
- Test editing only; defer the rest of the feature set in
  [PreviewEditorSpec.md](./PreviewEditorSpec.md), including full GFM rendering,
  images, tables, link menus, and the formatting toolbar.

## Test document

Load this exact source string. The `\r\n` sequences below denote CRLF line
endings; they are not literal backslash characters:

```text
"# Café 😀\r\n\r\nKeep **bold** and [[unknown|syntax]].\r\n"
```

In the test fixture, the line endings are `\r\n` throughout. The heading is
rendered as a heading without its leading `# ` marker. The paragraph is
rendered normally. The `**bold**` and `[[unknown|syntax]]` sequences remain
visible and are marked unsupported; they are not formatted or rewritten.

## Test procedure

1. Load the test document and verify its rendered appearance and unsupported
   syntax markers.
2. Place the caret at the end of `Café 😀` and insert `!`.
3. Select `bold` within the visibly unsupported `**bold**` syntax and replace
   it with `strong`.
4. Delete the `!` inserted in step 2.
5. Read the resulting Markdown source through the editor's normal change
   contract.

## Acceptance criteria

- The document is presented as formatted content, not as visible input fields.
- Formatting updates immediately on the edited logical line without rebuilding
  unrelated lines or moving the caret or selection.
- Caret placement, selection, insertion, replacement, and deletion operate on
  the text the user sees, including text after a non-BMP character such as `😀`.
- Each edit changes only the intended source range. Heading syntax remains in
  the source after editing its visible heading text.
- Unsupported syntax and all untouched characters remain unchanged.
- CRLF line endings remain CRLF; they are not normalized during load, edit, or
  retrieval.
- After step 4, the resulting source is exactly:

  ```text
  # Café 😀\r\n\r\nKeep **strong** and [[unknown|syntax]].\r\n
  ```

- The test runs on the target Qt 5.6.3 / Sailfish environment with native
  keyboard and selection interaction. Record any platform limitation rather
  than substituting a desktop-only result.

## Deliverable

Provide a minimal native prototype and focused automated or repeatable manual
tests for this case. Report whether source mapping works, which Qt/Silica
primitives were used, and any unresolved input-method, cursor, selection, or
line-ending issues. Do not expand the spike into the full editor until this
test passes.

## Out of scope

- Supporting Markdown constructs beyond paragraphs, ATX headings, and
  visibly-marked unsupported syntax.
- Saving to disk, renaming notes, image resolution, or the complete autosave
  and conflict flow.
- Selecting a final production architecture if the spike exposes a blocking
  limitation.
