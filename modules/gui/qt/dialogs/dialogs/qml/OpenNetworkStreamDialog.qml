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

    width: Math.min(parent ? parent.width * 0.92 : 0, VLCStyle.dp(560, VLCStyle.scale))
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

    readonly property var urls: urlField.text.split(/\s+/).filter((url) => url !== "")

    function openClean() {
        urlField.clear()
        nameField.clear()
        open()
        urlField.forceActiveFocus()
    }

    function openStreams(play) {
        // a named list is saved; anonymous streams are only opened
        if (nameField.text.trim() !== "")
            Redesign.addStreamPlaylist(nameField.text, urls)
        MainPlaylistController.append(urls, play)
        close()
    }

    contentItem: ColumnLayout {
        spacing: VLCStyle.dp(8, VLCStyle.scale)

        RowLayout {
            Layout.fillWidth: true
            T.Label {
                Layout.fillWidth: true
                text: qsTr("Open Network Stream")
                color: theme.fg.secondary
                font.pixelSize: VLCStyle.fontSize_large
            }
            Widgets.IconToolButton {
                text: VLCIcons.close
                description: qsTr("Close")
                onClicked: root.close()
            }
        }

        Heading { text: qsTr("Network URL") }
        Hint { text: qsTr("You can enter multiple links to load, one per line.") }
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: VLCStyle.button_radius
            color: Qt.alpha(theme.fg.primary, 0.03)
            border.color: urlField.activeFocus ? theme.accent : theme.border

            Flickable {
                id: urlFlickable
                anchors.fill: parent
                anchors.margins: VLCStyle.dp(8, VLCStyle.scale)
                clip: true
                contentWidth: width
                contentHeight: urlField.height

                TextEdit {
                    id: urlField
                    width: urlFlickable.width
                    height: Math.max(implicitHeight, urlFlickable.height)
                    color: theme.fg.primary
                    font.pixelSize: VLCStyle.fontSize_normal
                    wrapMode: TextEdit.WrapAnywhere
                    textFormat: TextEdit.PlainText
                    selectByMouse: true
                    selectionColor: theme.accent
                    Accessible.role: Accessible.EditableText
                    Accessible.name: qsTr("Network URL")
                    KeyNavigation.priority: KeyNavigation.BeforeItem
                    KeyNavigation.tab: nameField

                    Hint {
                        visible: urlField.text === ""
                        text: "e.g. https://www.example.com/stream.m3u8"
                        font.pixelSize: VLCStyle.fontSize_normal
                    }
                }
            }
        }

        Heading { text: qsTr("Playlist Name (optional)") }
        Hint { text: qsTr("The playlist will be saved and displayed with this title.") }
        Widgets.TextFieldExt {
            id: nameField
            Layout.fillWidth: true
            font.pixelSize: VLCStyle.fontSize_normal
            placeholderText: qsTr("e.g. Favorite TV Channels")
            Accessible.name: qsTr("Playlist name")
            onAccepted: if (root.urls.length > 0) root.openStreams(true)
        }

        RowLayout {
            Layout.topMargin: VLCStyle.dp(8, VLCStyle.scale)
            Layout.fillWidth: true
            Widgets.PanelButton { text: qsTr("Cancel"); onClicked: root.close() }
            Item { Layout.fillWidth: true }
            Widgets.PanelButton {
                text: qsTr("Add to Queue")
                enabled: root.urls.length > 0
                onClicked: root.openStreams(false)
            }
            Widgets.ActionButtonPrimary {
                text: qsTr("Open")
                enabled: root.urls.length > 0
                onClicked: root.openStreams(true)
            }
        }
    }
}
