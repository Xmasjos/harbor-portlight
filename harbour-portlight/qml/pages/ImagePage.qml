import QtQuick 2.5
import Sailfish.Silica 1.0
import harbour.portlight 1.0
import "../components"

Page {
    id: imagePage
    allowedOrientations: Orientation.All
    property string imagePath: ""
    property string imageSource: ""
    property bool invert: false
    readonly property bool animated: /\.gif(?:[?#]|$)/i.test(imageSource)
    readonly property bool inverted: invert && Theme.colorScheme === Theme.LightOnDark

    Column {
        anchors.fill: parent
        PageHeader { title: imagePage.imagePath.substring(imagePage.imagePath.lastIndexOf("/") + 1) }
        Item {
            width: parent.width
            height: parent.height - y
            GifSource {
                id: gif
                source: imagePage.animated ? imagePage.imageSource : ""
            }
            Image {
                id: image
                anchors.fill: parent
                visible: (!imagePage.animated || animation.status === Image.Error)
                         && (!imagePage.inverted || inversion.status === ShaderEffect.Error)
                source: {
                    if (!imagePage.animated)
                        return imagePage.imageSource
                    return animation.status === Image.Error ? gif.fileUrl : ""
                }
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: false
                smooth: false
                autoTransform: true
                sourceSize.width: Screen.width
                sourceSize.height: Screen.height
            }
            AnimatedImage {
                id: animation
                anchors.fill: parent
                visible: imagePage.animated && status !== Image.Error
                         && (!imagePage.inverted || inversion.status === ShaderEffect.Error)
                source: gif.fileUrl
                playing: imagePage.status === PageStatus.Active
                fillMode: Image.PreserveAspectFit
                cache: false
            }
            ImageInversion {
                id: inversion
                property var imageItem: imagePage.animated && animation.status !== Image.Error ? animation : image
                x: imageItem.x + (imageItem.width - imageItem.paintedWidth) / 2
                y: imageItem.y + (imageItem.height - imageItem.paintedHeight) / 2
                width: imageItem.paintedWidth
                height: imageItem.paintedHeight
                visible: imagePage.inverted && status !== ShaderEffect.Error
                source: imageItem
            }
            Label {
                anchors.centerIn: parent
                visible: gif.status === GifSource.Error || image.status === Image.Error
                text: qsTr("Image unavailable or unsupported")
                color: Theme.highlightColor
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Theme.paddingMedium
                visible: (imagePage.animated && animation.status === Image.Error)
                         || (imagePage.inverted && inversion.status === ShaderEffect.Error)
                text: imagePage.animated && animation.status === Image.Error
                      ? qsTr("Animation unavailable") : qsTr("Image inversion unavailable")
                color: Theme.highlightColor
            }
        }
    }

    BusyLabel {
        anchors.centerIn: parent
        visible: gif.status === GifSource.Loading || image.status === Image.Loading
                 || animation.status === Image.Loading
        text: "Loading image"
        running: visible
    }
}
