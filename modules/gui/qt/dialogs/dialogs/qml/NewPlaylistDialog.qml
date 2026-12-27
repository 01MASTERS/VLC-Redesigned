/*****************************************************************************
 * Copyright (C) 2026 VLC authors and VideoLAN
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 2 of the License, or
 * ( at your option ) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program; if not, write to the Free Software
 * Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston MA 02110-1301, USA.
 *****************************************************************************/

import QtQuick
import QtQuick.Templates as T
import QtQuick.Layouts

import VLC.MainInterface
import VLC.Style
import VLC.Widgets as Widgets
import VLC.Dialogs
import VLC.Playlist
import VLC.Util

T.Popup {
    id: root

    modal: true
    dim: true
    focus: true
    closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutside

    width: Math.min(parent ? parent.width * 0.92 : 0, VLCStyle.dp(520, VLCStyle.scale))
    height: Math.min(parent ? parent.height * 0.92 : 0, VLCStyle.dp(400, VLCStyle.scale))
    anchors.centerIn: parent
    padding: VLCStyle.dp(16, VLCStyle.scale)

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Window
    }

    // CloseOnEscape is not enough: text fields consume the key
    Shortcut {
        sequence: "Escape"
        enabled: root.opened
        onActivated: root.close()
    }

    T.Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.6) }

    background: Rectangle {
        radius: VLCStyle.dialog_radius
        color: theme.bg.primary
        border.width: 1
        border.color: theme.border
    }

    component Heading : T.Label {
        Layout.topMargin: VLCStyle.dp(8, VLCStyle.scale)
        color: theme.fg.primary
        font.pixelSize: VLCStyle.fontSize_normal
        font.weight: Font.DemiBold
    }

    component Hint : T.Label {
        color: theme.fg.secondary
        font.pixelSize: VLCStyle.fontSize_small
    }

    property var files: []

    function openClean() {
        nameField.clear()
        files = []
        open()
        nameField.forceActiveFocus()
    }

    function addFiles(urls) {
        files = files.concat(urls.filter((url) => !files.includes(url)))
    }

    function save() {
        if (!saveButton.enabled)
            return
        playlistHelper.item.createPlaylist(nameField.text.trim(), files)
        close()
    }

    Loader {
        id: playlistHelper
        active: MainCtx.mediaLibraryAvailable
        source: "qrc:///qt/qml/VLC/MediaLibrary/MLPlaylistHelper.qml"
    }

    contentItem: ColumnLayout {
        spacing: VLCStyle.dp(8, VLCStyle.scale)

        RowLayout {
            Layout.fillWidth: true
            T.Label {
                Layout.fillWidth: true
                text: qsTr("New Playlist")
                color: theme.fg.secondary
                font.pixelSize: VLCStyle.fontSize_large
            }
            Widgets.IconToolButton {
                text: VLCIcons.close
                description: qsTr("Close")
                onClicked: root.close()
            }
        }

        Heading { text: qsTr("Playlist Details") }
        Hint { text: qsTr("The playlist will be saved and displayed with this title.") }
        Widgets.TextFieldExt {
            id: nameField
            Layout.fillWidth: true
            font.pixelSize: VLCStyle.fontSize_normal
            placeholderText: qsTr("e.g. Favorite Videos")
            Accessible.name: qsTr("Playlist name")
            onAccepted: root.save()
        }

        Heading { text: qsTr("Select Files") }
        Hint { text: qsTr("These files will be added to the playlist.") }
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: VLCStyle.button_radius
            color: Qt.alpha(theme.fg.primary, dropArea.containsDrag ? 0.08 : 0.03)
            border.color: dropArea.containsDrag ? theme.accent : theme.border

            DropArea {
                id: dropArea
                anchors.fill: parent
                onDropped: (drop) => {
                    if (drop.hasUrls)
                        root.addFiles(drop.urls.map((url) => url.toString()))
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: VLCStyle.dp(8, VLCStyle.scale)

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.files.length > 0
                    clip: true
                    model: root.files
                    T.ScrollBar.vertical: Widgets.ScrollBarExt { }

                    delegate: RowLayout {
                        required property string modelData
                        required property int index
                        width: ListView.view.width
                        height: VLCStyle.dp(24, VLCStyle.scale)
                        Hint {
                            Layout.fillWidth: true
                            text: decodeURIComponent(modelData.split("/").pop())
                            elide: Text.ElideMiddle
                        }
                        Widgets.IconToolButton {
                            text: VLCIcons.close
                            description: qsTr("Remove")
                            font.pixelSize: VLCStyle.icon_small
                            onClicked: root.files = root.files.filter((_, i) => i !== index)
                        }
                    }
                }
                Hint {
                    Layout.alignment: Qt.AlignHCenter
                    visible: root.files.length === 0
                    text: qsTr("Drag files into the box or click here to select files.")
                }
                Widgets.PanelButton {
                    Layout.alignment: Qt.AlignHCenter
                    text: qsTr("Add files")
                    onClicked: root.addFiles(Redesign.browseFiles(qsTr("Select files"), "").map((path) => Redesign.fileUrl(path)))
                }
            }
        }

        RowLayout {
            Layout.topMargin: VLCStyle.dp(8, VLCStyle.scale)
            Layout.fillWidth: true
            Widgets.PanelButton { text: qsTr("Cancel"); onClicked: root.close() }
            Hint {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: MainCtx.mediaLibraryAvailable ? "" : qsTr("Playlists need the media library, which is turned off.")
            }
            Widgets.ActionButtonPrimary {
                id: saveButton
                text: qsTr("Save")
                enabled: nameField.text.trim() !== "" && playlistHelper.status === Loader.Ready
                onClicked: root.save()
            }
        }
    }
}
