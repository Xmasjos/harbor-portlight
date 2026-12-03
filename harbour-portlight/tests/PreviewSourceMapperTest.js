const fs = require("fs");
const vm = require("vm");

function loadMapper(path) {
    const context = { console };
    vm.createContext(context);
    const source = fs.readFileSync(path, "utf8")
                     .replace(".pragma library", "");
    vm.runInContext(source, context);
    return context;
}

function assert(condition, message) {
    if (!condition)
        throw new Error(message);
}

const mapper = loadMapper(
    "harbour-portlight/qml/components/PreviewSourceMapper.js");
const source = "# Café 😀\r\n\r\nKeep **bold** and [[unknown|syntax]].\r\n";
const model = mapper.build(source);

assert(model.visible === "Café 😀\n\nKeep bold and [[unknown|syntax]].\n",
       "visible fixture mapping mismatch");
const rendered = mapper.renderHtml(model);
assert(rendered.indexOf("<b>bold</b>") >= 0
       && rendered.indexOf("<u>[[unknown|syntax]]</u>") >= 0,
       "inline formatting or unsupported syntax rendering mismatch");

const headingEnd = model.visible.indexOf("\n");
assert(mapper.visibleToSource(model, headingEnd) === source.indexOf("\r\n"),
       "heading end maps to the wrong source offset");

const boldStart = model.visible.indexOf("bold");
assert(mapper.visibleToSource(model, boldStart, "start") === source.indexOf("bold"),
       "bold start maps to the wrong source offset");
assert(mapper.visibleToSource(model, boldStart + 4, "end")
       === source.indexOf("bold") + 4,
       "bold end maps to the wrong source offset");
assert(mapper.sourceToVisible(model, source.indexOf("bold")) === boldStart,
       "bold source offset maps to the wrong visible position");

const inlineSource = "plain *italic* ~~removed~~ `code`";
const inlineModel = mapper.build(inlineSource);
assert(inlineModel.visible === "plain italic removed code",
       "inline Markdown delimiters were not hidden");
const inlineHtml = mapper.renderHtml(inlineModel);
assert(inlineHtml.indexOf("<i>italic</i>") >= 0
       && inlineHtml.indexOf("<s>removed</s>") >= 0
       && inlineHtml.indexOf("<tt>code</tt>") >= 0,
       "italic, strikethrough, or code formatting missing");

const typingModel = mapper.build("note");
const typedMarkup = "note **bold**";
const typedEdit = mapper.applyVisibleChange(typingModel, typedMarkup);
assert(typedEdit.source === typedMarkup
       && typedEdit.model.visible === typedMarkup,
       "live model diverged while typing inline delimiters");
const typedReturn = mapper.applyVisibleChange(typedEdit.model, typedMarkup + "\n");
assert(typedReturn.source === "note **bold**\r\n"
       && typedReturn.model.visible === typedMarkup + "\n",
       "edit after completed inline delimiters changed the wrong source");
assert(mapper.build(typedReturn.source).visible === "note bold\n",
       "completed delimiters do not render after editing ends");

const liveMarkup = "title\nKeep **bold**";
const pendingLiveEdit = mapper.applyVisibleChange(
    mapper.build("# title\nKeep bold"), liveMarkup);
const liveUpdate = mapper.refreshLines(
    pendingLiveEdit.model, pendingLiveEdit.model.visible.length,
    pendingLiveEdit.model.visible.length);
assert(liveUpdate.model.visible === "title\nKeep bold",
       "live refresh did not hide the edited line's Markdown markers");
assert(liveUpdate.model.source === "# title\nKeep **bold**"
       && mapper.renderHtmlLine(liveUpdate.model, liveUpdate.oldStart)
          === "Keep <b>bold</b>",
       "live refresh did not render the edited line from the unchanged source");
assert(liveUpdate.model.headingRanges.length === 1,
       "live refresh changed formatting metadata on an untouched line");
assert(mapper.sourceToVisible(liveUpdate.model, liveUpdate.model.source.length)
       === liveUpdate.model.visible.length,
       "cursor after a closing Markdown marker mapped to the wrong position");

const liveEditor = {
    cursorPosition: pendingLiveEdit.model.visible.length,
    selectionStart: pendingLiveEdit.model.visible.length,
    selectionEnd: pendingLiveEdit.model.visible.length,
    remove(start, end) {
        this.removedRange = { start, end };
    },
    insert(position, text) {
        this.insertedLine = { position, text };
    },
    select(start, end) {
        this.selectionStart = start;
        this.selectionEnd = end;
    }
};
mapper.replaceEditorRange(liveEditor, pendingLiveEdit.model, liveUpdate);
assert(liveEditor.removedRange.start === liveUpdate.oldStart
       && liveEditor.removedRange.end === liveUpdate.oldEnd,
       "live refresh replaced more than the active line");
assert(liveEditor.insertedLine.text === "Keep <b>bold</b>"
       && liveEditor.cursorPosition === liveUpdate.model.visible.length,
       "live refresh did not preserve the caret after hiding Markdown markers");

const selectionStart = pendingLiveEdit.model.visible.indexOf("bold");
const selectedEditor = {
    cursorPosition: selectionStart + 4,
    selectionStart: selectionStart,
    selectionEnd: selectionStart + 4,
    remove() {},
    insert() {},
    select(start, end) {
        this.selectionStart = start;
        this.selectionEnd = end;
    }
};
mapper.replaceEditorRange(selectedEditor, pendingLiveEdit.model, liveUpdate);
assert(selectedEditor.selectionStart === liveUpdate.model.visible.indexOf("bold")
       && selectedEditor.selectionEnd === liveUpdate.model.visible.indexOf("bold") + 4,
       "live refresh moved the selected text");

const afterLiveEdit = mapper.applyVisibleChange(
    liveUpdate.model, liveUpdate.model.visible + "!");
assert(afterLiveEdit.source === "# title\nKeep **bold!**",
       "editing after live formatting changed the wrong source range");
const refreshedAfterLiveEdit = mapper.refreshLines(
    afterLiveEdit.model, afterLiveEdit.model.visible.length,
    afterLiveEdit.model.visible.length);
assert(refreshedAfterLiveEdit.model.visible === "title\nKeep bold!",
       "subsequent edit diverged from the live-rendered model");
assert(refreshedAfterLiveEdit.model.headingRanges.length === 1,
       "subsequent line refresh lost the untouched heading");

const laterHeadingSource = "first\nKeep **bold**\n# Later";
const laterHeadingBase = mapper.build("first\nKeep bold\n# Later");
const laterHeadingEdit = mapper.applyVisibleChange(
    laterHeadingBase, laterHeadingBase.visible.replace("Keep bold", "Keep **bold**"));
const laterHeadingUpdate = mapper.refreshLines(
    laterHeadingEdit.model, laterHeadingEdit.diff.oldStart,
    laterHeadingEdit.diff.oldStart + laterHeadingEdit.diff.newText.length);
assert(laterHeadingUpdate.model.visible === "first\nKeep bold\nLater"
       && laterHeadingUpdate.model.headingRanges[0].visibleStart
          === "first\nKeep bold\n".length,
       "live refresh did not shift an untouched later heading");

const splitEdit = mapper.applyVisibleChange(
    mapper.build("Keep **bold**"), "Keep bo\nld");
const splitUpdate = mapper.refreshLines(
    splitEdit.model, splitEdit.diff.oldStart,
    splitEdit.diff.oldStart + splitEdit.diff.newText.length);
assert(splitEdit.source === "Keep **bo\r\nld**"
       && splitUpdate.model.visible === "Keep **bo\nld**",
       "splitting a formatted line did not refresh both affected lines");
assert(mapper.renderHtmlRange(splitUpdate.model, splitUpdate.oldStart,
                              splitUpdate.newEnd)
       === mapper.renderHtml(splitUpdate.model),
       "multi-line refresh rendered an incomplete range");

const crlfLiveSource = "# Café 😀\r\nKeep **bold**";
const crlfLiveBase = mapper.build("# Café 😀\r\nKeep bold");
const crlfLiveInput = crlfLiveBase.visible.replace("Keep bold", "Keep **bold**");
const crlfLiveEdit = mapper.applyVisibleChange(crlfLiveBase, crlfLiveInput);
const crlfLiveUpdate = mapper.refreshLines(
    crlfLiveEdit.model, crlfLiveEdit.model.visible.length,
    crlfLiveEdit.model.visible.length);
assert(crlfLiveUpdate.model.source === crlfLiveSource
       && crlfLiveUpdate.model.source.indexOf("\r\n") >= 0,
       "live refresh normalized untouched CRLF source");
assert(crlfLiveUpdate.model.visible === mapper.build(crlfLiveSource).visible,
       "live refresh after a non-BMP character produced an invalid mapping");

function applyAndAssert(model, visibleText, expectedSource, message) {
    const edit = mapper.applyVisibleChange(model, visibleText);
    assert(edit.source === expectedSource, message);
    assert(edit.model.visible === visibleText,
           "incremental visible model diverged after edit");
    return edit.model;
}

let repeatedEditModel = model;
let editPosition = repeatedEditModel.visible.indexOf("Keep") + 4;
let visibleAfterEdit = repeatedEditModel.visible.substring(0, editPosition)
                    + " " + repeatedEditModel.visible.substring(editPosition);
repeatedEditModel = applyAndAssert(
    repeatedEditModel, visibleAfterEdit,
    source.replace("Keep ", "Keep  "),
    "space insertion changed the wrong source range");

visibleAfterEdit = visibleAfterEdit.substring(0, editPosition)
                 + visibleAfterEdit.substring(editPosition + 1);
repeatedEditModel = applyAndAssert(
    repeatedEditModel, visibleAfterEdit, source,
    "backspace changed the wrong source range");

editPosition = repeatedEditModel.visible.indexOf("Keep") + 4;
visibleAfterEdit = repeatedEditModel.visible.substring(0, editPosition)
                 + "\n" + repeatedEditModel.visible.substring(editPosition);
const afterEnter = source.replace("Keep ", "Keep\r\n ");
repeatedEditModel = applyAndAssert(
    repeatedEditModel, visibleAfterEdit, afterEnter,
    "enter changed the wrong source range");

visibleAfterEdit = visibleAfterEdit.substring(0, editPosition + 1)
                 + " " + visibleAfterEdit.substring(editPosition + 1);
repeatedEditModel = applyAndAssert(
    repeatedEditModel, visibleAfterEdit,
    afterEnter.replace("\r\n ", "\r\n  "),
    "space after enter changed the wrong source range");

let headingVisible = model.visible.replace("😀", "😀!");
let headingEdit = mapper.applyVisibleChange(model, headingVisible);
assert(headingEdit.source === source.replace("😀", "😀!"),
       "heading edit changed or lost its Markdown marker");
headingVisible = headingVisible.replace("😀!", "😀");
headingEdit = mapper.applyVisibleChange(headingEdit.model, headingVisible);
assert(headingEdit.source === source,
       "heading backspace changed the wrong source range");

assert(mapper.isPendingEditorUpdate("edited source", "edited source"),
       "editor-originated update should not rebuild the text surface");
assert(!mapper.isPendingEditorUpdate("external source", "edited source"),
       "external update should rebuild the text surface");

const editor = {
    cursorPosition: 7,
    selectionStart: 2,
    selectionEnd: 5,
    length: 10,
    _text: "",
    set text(value) {
        this._text = value;
        this.length = value.length;
        this.cursorPosition = 0;
        this.selectionStart = 0;
        this.selectionEnd = 0;
    },
    select(start, end) {
        this.selectionStart = start;
        this.selectionEnd = end;
        this.cursorPosition = end;
    }
};
mapper.setEditorText(editor, "refreshed rich text");
assert(editor.selectionStart === 2 && editor.selectionEnd === 5,
       "refresh moved the selection");
editor.cursorPosition = 7;
editor.selectionStart = 7;
editor.selectionEnd = 7;
mapper.setEditorText(editor, "refreshed rich text again");
assert(editor.cursorPosition === 7,
       "refresh moved the caret to the start");

const withBang = "# Café 😀!\r\n\r\nKeep **bold** and [[unknown|syntax]].\r\n";
const withBangModel = mapper.build(withBang);
const baseModel = mapper.build(source);
let changed = mapper.applyVisibleEdit(
    baseModel,
    baseModel.visible,
    baseModel.visible.replace("😀", "😀!"));
assert(changed === withBang, "inserting a character changed the wrong source");

const strongVisible = withBangModel.visible.replace("bold", "strong");
changed = mapper.applyVisibleEdit(withBangModel,
                                  withBangModel.visible,
                                  strongVisible);
assert(changed === "# Café 😀!\r\n\r\nKeep **strong** and [[unknown|syntax]].\r\n",
       "bold replacement changed the wrong source range");

changed = mapper.applyVisibleEdit(
    mapper.build(changed),
    mapper.build(changed).visible,
    mapper.build(changed).visible.replace("😀!", "😀"));
assert(changed === "# Café 😀\r\n\r\nKeep **strong** and [[unknown|syntax]].\r\n",
       "final fixture result mismatch");

console.log("PreviewSourceMapperTest: PASS");
