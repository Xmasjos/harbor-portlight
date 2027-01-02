import QtQuick 2.0
import Sailfish.Silica 1.0
import "../components/NoteTemplates.js" as NoteTemplates

Page {
    id: picker
    allowedOrientations: Orientation.All

    property string vaultRoot
    property string templateFolder
    property string pickerTitle
    property var applyTemplate
    property bool allowNone: false
    property var paths: []
    property string errorText: ""
    property string query: ""
    property int listingId: 0
    property bool loading: true

    Component.onCompleted: listingId = vault.listTemplatesAsync(vaultRoot, templateFolder, false)

    Connections {
        target: vault
        onTemplatesListed: {
            if (requestId !== picker.listingId) return
            picker.loading = false
            if (result.ok)
                picker.paths = result.paths
            else
                picker.errorText = result.error
        }
    }

    function choose(path) {
        if (picker.status !== PageStatus.Active || pageStack.busy) return
        var template = path ? vault.readTemplate(vaultRoot, templateFolder, path)
                            : { ok: true, content: "" }
        var outcome = template.ok ? applyTemplate(path, template.content) || {}
                                  : { error: template.error }
        errorText = outcome.error || ""
        if (errorText)
            templateList.positionViewAtBeginning()
        else if (outcome.notePath)
            appWindow.openVaultNote(vaultRoot, outcome.notePath, true, "", true)
        else
            pageStack.pop()
    }

    SilicaListView {
        id: templateList
        anchors.fill: parent
        model: NoteTemplates.matchingPaths(picker.paths, picker.query)

        header: Column {
            width: parent.width
            PageHeader { title: picker.pickerTitle }
            SearchField {
                width: parent.width
                placeholderText: qsTr("Search templates")
                EnterKey.iconSource: "image://theme/icon-m-enter-close"
                EnterKey.onClicked: focus = false
                onTextChanged: {
                    picker.query = text
                    if (picker.paths.length) picker.errorText = ""
                }
            }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: picker.allowNone
                text: qsTr("No template")
                onClicked: picker.choose("")
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: picker.errorText.length > 0
                color: Theme.highlightColor
                wrapMode: Text.Wrap
                text: picker.errorText
                textFormat: Text.PlainText
            }
        }

        delegate: BackgroundItem {
            width: ListView.view.width
            height: Theme.itemSizeSmall
            onClicked: picker.choose(modelData)

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                anchors.verticalCenter: parent.verticalCenter
                color: parent.highlighted ? Theme.highlightColor : Theme.primaryColor
                text: modelData
                textFormat: Text.PlainText
                elide: Text.ElideLeft
            }
        }

        ViewPlaceholder {
            flickable: templateList
            enabled: !picker.errorText && templateList.count === 0
            text: {
                if (picker.loading) return qsTr("Loading templates…")
                return picker.paths.length ? qsTr("No matching templates") : qsTr("No templates found")
            }
        }

        VerticalScrollDecorator {}
    }
}
