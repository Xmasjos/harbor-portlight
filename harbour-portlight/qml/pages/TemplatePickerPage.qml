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
    property var paths: []
    property string errorText: ""
    property string query: ""
    property int listingId: 0
    property int readId: 0
    property bool loading: true

    Component.onCompleted: listingId = vault.listTemplatesAsync(vaultRoot, templateFolder, false)
    onStatusChanged: if (status !== PageStatus.Active) readId = 0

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
        onTemplateReadCompleted: {
            if (requestId !== picker.readId) return
            picker.readId = 0
            if (picker.status === PageStatus.Active && !pageStack.busy)
                picker.finishSelection(path, result)
        }
    }

    function choose(path) {
        if (readId || picker.status !== PageStatus.Active || pageStack.busy) return
        errorText = ""
        readId = vault.readTemplateAsync(vaultRoot, templateFolder, path)
    }

    function finishSelection(path, template) {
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
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: text.length > 0
                color: Theme.highlightColor
                wrapMode: Text.Wrap
                text: picker.readId ? qsTr("Loading template…") : picker.errorText
                textFormat: Text.PlainText
            }
        }

        delegate: BackgroundItem {
            id: templateRow
            readonly property int folderSeparator: modelData.lastIndexOf("/")
            width: ListView.view.width
            height: Math.max(Theme.itemSizeSmall, labels.height + 2 * Theme.paddingSmall)
            enabled: !picker.readId
            onClicked: picker.choose(modelData)

            Column {
                id: labels
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                anchors.verticalCenter: parent.verticalCenter

                Label {
                    width: parent.width
                    color: templateRow.highlighted ? Theme.highlightColor : Theme.primaryColor
                    text: modelData.substring(templateRow.folderSeparator + 1)
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                }
                Label {
                    width: parent.width
                    visible: templateRow.folderSeparator >= 0
                    color: Theme.highlightColor
                    font.pixelSize: Theme.fontSizeSmall
                    text: visible ? modelData.substring(0, templateRow.folderSeparator) : ""
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                }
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
