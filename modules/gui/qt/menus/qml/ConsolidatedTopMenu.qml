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
import QtQuick.Window
import QtQuick.Templates as T
import QtQuick.Layouts

import VLC.MainInterface
import VLC.Dialogs
import VLC.Style
import VLC.Util
import VLC.Widgets as Widgets

T.Popup {
    id: root

    property bool shown: visible
    signal aboutToShow()
    signal aboutToHide()

    // position relative to the parent, which is the button opening the menu
    function popup(item, offsetX, offsetY) {
        x = offsetX
        y = offsetY
        open()
    }

    // keep the menu inside the window
    margins: VLCStyle.dp(4, VLCStyle.scale)

    width: VLCStyle.dp(290, VLCStyle.scale)
    // a template Popup has no implicit size: without this it is 0 high and has no background
    implicitHeight: contentHeight + topPadding + bottomPadding
    padding: VLCStyle.dp(6, VLCStyle.scale)
    modal: false
    focus: true
    closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutside

    onOpened: {
        forceActiveFocus() // or Escape and the arrow keys go to the player
        aboutToShow()
    }
    onClosed: {
        subMenuMode = ""
        aboutToHide()
    }

    property string subMenuMode: "" // "", "recent", "profile", "plugins"

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Window
    }

    Loader {
        id: recentModelLoader
        active: MainCtx.mediaLibraryAvailable
        source: "qrc:///qt/qml/VLC/MediaLibrary/MLRecentHelper.qml"
    }

    background: Rectangle {
        color: theme.bg.primary
        radius: VLCStyle.card_radius
        border.width: VLCStyle.border
        border.color: theme.palette.isDark ? "#2B2B2B" : theme.border

        Widgets.RoundedRectangleShadow {
            yOffset: VLCStyle.dp(8, VLCStyle.scale)
            blurRadius: VLCStyle.dp(24, VLCStyle.scale)
            opacity: 0.45
            color: Qt.rgba(0, 0, 0, 0.7)
        }
    }

    component MenuEntryRow: T.ItemDelegate {
        id: rowBtn
        property string iconPath: ""
        property string shortcutHint: ""
        property bool hasSubmenu: false
        property bool destructive: false
        property bool showBackArrow: false

        Layout.fillWidth: true
        implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
        hoverEnabled: true
        focusPolicy: Qt.StrongFocus
        Accessible.name: text
        Keys.onReturnPressed: click()
        Keys.onEnterPressed: click()
        padding: 0
        leftPadding: VLCStyle.dp(8, VLCStyle.scale)
        rightPadding: VLCStyle.dp(8, VLCStyle.scale)

        background: Rectangle {
            radius: VLCStyle.button_radius
            color: (rowBtn.hovered || rowBtn.highlighted || rowBtn.visualFocus)
                   ? (theme.palette.isDark ? "#252525" : Qt.alpha(theme.fg.primary, 0.08))
                   : "transparent"
        }

        contentItem: RowLayout {
            spacing: VLCStyle.dp(10, VLCStyle.scale)

            Image {
                visible: rowBtn.iconPath !== ""
                Layout.preferredWidth: VLCStyle.dp(17, VLCStyle.scale)
                Layout.preferredHeight: VLCStyle.dp(17, VLCStyle.scale)
                sourceSize: Qt.size(width * 2, height * 2)
                source: rowBtn.iconPath !== ""
                        ? SVGColorImage.colorize(rowBtn.iconPath)
                              .color1(Qt.tint(theme.bg.primary, theme.fg.secondary))
                              .accent(theme.accent)
                              .uri()
                        : ""
            }

            T.Label {
                visible: rowBtn.showBackArrow
                text: "<"
                color: theme.fg.secondary
                font.pixelSize: VLCStyle.fontSize_normal
                font.bold: true
            }

            T.Label {
                Layout.fillWidth: true
                text: rowBtn.text
                color: rowBtn.hovered ? theme.fg.primary : theme.fg.secondary
                font.pixelSize: VLCStyle.fontSize_normal
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }

            T.Label {
                visible: rowBtn.shortcutHint !== ""
                text: rowBtn.shortcutHint
                color: Qt.alpha(theme.fg.secondary, 0.65)
                font.pixelSize: VLCStyle.fontSize_small
                verticalAlignment: Text.AlignVCenter
            }

            T.Label {
                visible: rowBtn.hasSubmenu
                text: ">"
                color: theme.fg.secondary
                font.pixelSize: VLCStyle.fontSize_normal
            }
        }
    }

    component MenuDivider: Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: VLCStyle.dp(3, VLCStyle.scale)
        Layout.bottomMargin: VLCStyle.dp(3, VLCStyle.scale)
        Layout.leftMargin: VLCStyle.dp(6, VLCStyle.scale)
        Layout.rightMargin: VLCStyle.dp(6, VLCStyle.scale)
        implicitHeight: 1
        color: theme.palette.isDark ? "#262626" : theme.separator
    }

    contentItem: ColumnLayout {
        id: menuContent
        focus: true
        spacing: VLCStyle.dp(1, VLCStyle.scale)

        function moveFocus(forward) {
            const current = Window.activeFocusItem ?? menuContent
            current.nextItemInFocusChain(forward).forceActiveFocus(Qt.TabFocusReason)
        }
        Keys.onDownPressed: moveFocus(true)
        Keys.onUpPressed: moveFocus(false)

        // Main root view
        ColumnLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(1, VLCStyle.scale)
            visible: root.subMenuMode === ""

            MenuEntryRow {
                text: qsTr("Open File")
                iconPath: "qrc:///twotone/open_file.svg"
                shortcutHint: "Ctrl + O"
                onClicked: { root.close(); DialogsProvider.simpleOpenDialog() }
            }
            MenuEntryRow {
                text: qsTr("Open Multiple Files")
                iconPath: "qrc:///twotone/open_multiple.svg"
                shortcutHint: "Ctrl + Shift + O"
                onClicked: { root.close(); DialogsProvider.openFileDialog() }
            }
            MenuEntryRow {
                text: qsTr("Open Directory")
                iconPath: "qrc:///twotone/open_folder.svg"
                shortcutHint: "Ctrl + F"
                onClicked: { root.close(); DialogsProvider.PLOpenDir() }
            }
            MenuEntryRow {
                text: qsTr("Open Disc")
                iconPath: "qrc:///twotone/open_disc.svg"
                shortcutHint: "Ctrl + D"
                onClicked: { root.close(); DialogsProvider.openDiscDialog() }
            }
            MenuEntryRow {
                text: qsTr("Open Network Stream")
                iconPath: "qrc:///twotone/open_network.svg"
                shortcutHint: "Ctrl + N"
                onClicked: { root.close(); Redesign.openNetworkStreamDialog() }
            }
            MenuEntryRow {
                text: qsTr("Open Capture Device")
                iconPath: "qrc:///twotone/open_capture.svg"
                shortcutHint: "Ctrl + C"
                onClicked: { root.close(); DialogsProvider.openCaptureDialog() }
            }
            MenuEntryRow {
                text: qsTr("Open Location from Clipboard")
                iconPath: "qrc:///twotone/open_clipboard.svg"
                shortcutHint: "Ctrl + V"
                onClicked: { root.close(); MainCtx.pasteFromClipboard() }
            }
            MenuEntryRow {
                text: qsTr("Open Recent")
                iconPath: "qrc:///twotone/open_recent.svg"
                hasSubmenu: true
                onClicked: root.subMenuMode = "recent"
            }

            MenuDivider {}

            MenuEntryRow {
                text: qsTr("Save Playlist to File")
                iconPath: "qrc:///twotone/save_playlist.svg"
                shortcutHint: "Ctrl + Y"
                onClicked: { root.close(); DialogsProvider.savePlayingToPlaylist() }
            }
            MenuEntryRow {
                text: qsTr("Convert / Save")
                iconPath: "qrc:///twotone/convert.svg"
                shortcutHint: "Ctrl + R"
                onClicked: { root.close(); DialogsProvider.openAndTranscodingDialogs() }
            }
            MenuEntryRow {
                text: qsTr("Stream")
                iconPath: "qrc:///twotone/stream.svg"
                shortcutHint: "Ctrl + S"
                onClicked: { root.close(); DialogsProvider.openAndStreamingDialogs() }
            }

            MenuDivider {}

            MenuEntryRow {
                text: qsTr("Profile (%1)").arg(MainCtx.activeProfileName)
                iconPath: "qrc:///twotone/profile.svg"
                hasSubmenu: true
                onClicked: root.subMenuMode = "profile"
            }
            MenuEntryRow {
                text: qsTr("Keyboard Shortcuts")
                iconPath: "qrc:///twotone/shortcuts.svg"
                onClicked: { root.close(); Redesign.openKeyboardShortcuts() }
            }
            MenuEntryRow {
                text: qsTr("Customize Player")
                iconPath: "qrc:///twotone/customize.svg"
                onClicked: { root.close(); Redesign.openCustomizePlayer() }
            }
            MenuEntryRow {
                text: qsTr("Plugins & Extensions")
                iconPath: "qrc:///twotone/plugins.svg"
                hasSubmenu: true
                onClicked: root.subMenuMode = "plugins"
            }

            MenuDivider {}

            MenuEntryRow {
                text: qsTr("Settings")
                iconPath: "qrc:///twotone/settings.svg"
                shortcutHint: "Ctrl + P"
                onClicked: { root.close(); Redesign.openSettings(0) }
            }
            MenuEntryRow {
                text: qsTr("About VLC")
                iconPath: "qrc:///twotone/about.svg"
                shortcutHint: "Shift + F1"
                onClicked: { root.close(); DialogsProvider.aboutDialog() }
            }
        }

        // Open Recent submenu
        ColumnLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(2, VLCStyle.scale)
            visible: root.subMenuMode === "recent"

            MenuEntryRow {
                text: qsTr("Back to Menu")
                showBackArrow: true
                onClicked: root.subMenuMode = ""
            }
            MenuDivider {}
            Repeater {
                model: recentModelLoader.item ? recentModelLoader.item.model : null
                delegate: MenuEntryRow {
                    required property var model
                    text: model.title || qsTr("Recent item")
                    onClicked: {
                        root.close()
                        if (recentModelLoader.item && model.id)
                            recentModelLoader.item.playId(model.id)
                    }
                }
            }
            T.Label {
                visible: !recentModelLoader.item || recentModelLoader.item.count === 0
                Layout.fillWidth: true
                Layout.margins: VLCStyle.dp(8, VLCStyle.scale)
                text: qsTr("No recent items")
                color: theme.fg.secondary
                font.pixelSize: VLCStyle.fontSize_small
            }
        }

        // Profile submenu
        ColumnLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(2, VLCStyle.scale)
            visible: root.subMenuMode === "profile"

            MenuEntryRow {
                text: qsTr("Back to Menu")
                showBackArrow: true
                onClicked: root.subMenuMode = ""
            }
            MenuDivider {}
            Repeater {
                model: Redesign.playerProfiles()
                delegate: MenuEntryRow {
                    required property var modelData
                    text: (modelData.name === MainCtx.activeProfileName ? "✓  " : "    ") + modelData.name
                    onClicked: {
                        Redesign.applyPlayerProfile(modelData.name)
                        root.close()
                    }
                }
            }
            MenuDivider {}
            MenuEntryRow {
                text: qsTr("+ Create New Profile")
                onClicked: { root.close(); Redesign.openCustomizePlayer() }
            }
        }

        // Plugins & Extensions submenu
        ColumnLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(2, VLCStyle.scale)
            visible: root.subMenuMode === "plugins"

            MenuEntryRow {
                text: qsTr("Back to Menu")
                showBackArrow: true
                onClicked: root.subMenuMode = ""
            }
            MenuDivider {}
            Repeater {
                model: Redesign.extensionEntries()
                delegate: MenuEntryRow {
                    required property var modelData
                    text: modelData.name
                    onClicked: { root.close(); Redesign.openVlcExtensionDialog() }
                }
            }
            MenuEntryRow {
                text: qsTr("Open Extensions & Addons...")
                iconPath: "qrc:///twotone/plugins.svg"
                onClicked: { root.close(); Redesign.openSettings(12) }
            }
        }
    }
}
