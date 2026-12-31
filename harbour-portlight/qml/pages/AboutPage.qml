import QtQuick 2.0
import Sailfish.Silica 1.0

Page {
    allowedOrientations: Orientation.All
    id: aboutPage

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: content.height + Theme.paddingLarge

        Column {
            id: content
            width: aboutPage.width
            spacing: Theme.paddingMedium

            PageHeader { title: "About Portlight" }

            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                source: "qrc:/assets/portlight.svg"
                width: Math.min(aboutPage.width * 0.6, 360)
                height: width
                fillMode: Image.PreserveAspectFit
                smooth: true
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                horizontalAlignment: Text.AlignHCenter
                text: "Portlight"
                font.pixelSize: Theme.fontSizeLarge
                font.family: Theme.fontFamilyHeading
                color: Theme.highlightColor
            }

            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: portlightBuildVersion
                color: Theme.secondaryColor
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                wrapMode: Text.Wrap
                color: Theme.highlightColor
                text: "A native SailfishOS companion for your Obsidian vault. Portlight lets you view, edit, and search Markdown notes in an existing vault on your phone."
            }

            SectionHeader { text: "Project" }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                wrapMode: Text.Wrap
                textFormat: Text.StyledText
                color: Theme.highlightColor
                linkColor: Theme.primaryColor
                text: '<a href="https://github.com/Xmasjos/harbor-portlight">GitHub repository</a>'
                onLinkActivated: Qt.openUrlExternally(link)
            }

            SectionHeader { text: "Open source" }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                wrapMode: Text.Wrap
                textFormat: Text.StyledText
                color: Theme.highlightColor
                linkColor: Theme.primaryColor
                text: '<a href="https://www.qt.io/">Qt</a> — application framework (<a href="https://www.qt.io/licensing/">LGPLv2.1 / LGPLv3</a>) and Sailfish Silica UI (BSD-3-Clause)<br><br><a href="https://github.com/mity/md4c">md4c</a> — Markdown parser (<a href="https://github.com/mity/md4c/blob/master/LICENSE.md">MIT</a>)'
                onLinkActivated: Qt.openUrlExternally(link)
            }
        }

        VerticalScrollDecorator {}
    }
}
