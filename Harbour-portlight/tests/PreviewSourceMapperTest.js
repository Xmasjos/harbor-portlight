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

assert(model.visible === "Café 😀\n\nKeep **bold** and [[unknown|syntax]].\n",
       "visible fixture mapping mismatch");
const rendered = mapper.renderHtml(model);
assert(rendered.indexOf("<u>**bold**</u>") >= 0
       && rendered.indexOf("<u>[[unknown|syntax]]</u>") >= 0,
       "unsupported syntax is not visibly marked");

const headingEnd = model.visible.indexOf("\n");
assert(mapper.visibleToSource(model, headingEnd) === source.indexOf("\r\n"),
       "heading end maps to the wrong source offset");

const boldStart = model.visible.indexOf("bold");
assert(mapper.visibleToSource(model, boldStart) === source.indexOf("bold"),
       "bold start maps to the wrong source offset");
assert(mapper.visibleToSource(model, boldStart + 4)
       === source.indexOf("bold") + 4,
       "bold end maps to the wrong source offset");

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
