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
import QtQuick.Controls.Basic as Controls
import QtQuick.Templates as T
import QtQuick.Layouts

import VLC.MainInterface
import VLC.Style
import VLC.Widgets as Widgets
import VLC.Player
import VLC.Playlist

FocusScope {
    id: root

    implicitWidth: VLCStyle.dp(320, VLCStyle.scale)

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Window
    }

    property string currentFolder: ""
    property var backHistory: []
    property var forwardHistory: []
    property var rawItems: []
    property int sortMode: 0 // 0=Name A-Z, 1=Unwatched First, 2=Watched First
    property bool gridMode: false
    property string searchQuery: ""

    readonly property var breadcrumbs: Redesign.folderBreadcrumbs(currentFolder)
    readonly property var filteredItems: {
        const q = searchQuery.trim().toLowerCase()
        let out = []
        for (let i = 0; i < rawItems.length; ++i) {
            const it = rawItems[i]
            if (q !== "" && String(it.title).toLowerCase().indexOf(q) === -1)
                continue
            out.push(it)
        }
        out.sort(function(a, b) {
            if (a.isFolder !== b.isFolder)
                return a.isFolder ? -1 : 1
            if (!a.isFolder && !b.isFolder) {
                if (root.sortMode === 1 && a.watched !== b.watched)
                    return a.watched ? 1 : -1
                if (root.sortMode === 2 && a.watched !== b.watched)
                    return a.watched ? -1 : 1
            }
            return String(a.title).localeCompare(String(b.title))
        })
        return out
    }

    function openFolder(path, pushHistory) {
        if (!path || path === "")
            path = Redesign.defaultVideosFolder()
        if (pushHistory && currentFolder !== "" && currentFolder !== path) {
            const b = backHistory.slice()
            b.push(currentFolder)
            backHistory = b
            forwardHistory = []
        }
        currentFolder = path
        Redesign.recordFolderVisit(path)
        rawItems = Redesign.listLocalFolderItems(currentFolder, false, false)
    }

    function goBack() {
        if (backHistory.length === 0)
            return
        const b = backHistory.slice()
        const prev = b.pop()
        const f = forwardHistory.slice()
        f.push(currentFolder)
        backHistory = b
        forwardHistory = f
        openFolder(prev, false)
    }

    function goForward() {
        if (forwardHistory.length === 0)
            return
        const f = forwardHistory.slice()
        const next = f.pop()
        const b = backHistory.slice()
        b.push(currentFolder)
        forwardHistory = f
        backHistory = b
        openFolder(next, false)
    }

    function goUp() {
        if (breadcrumbs.length >= 2) {
            openFolder(breadcrumbs[breadcrumbs.length - 2].path, true)
        }
    }

    Component.onCompleted: {
        const mrl = Player.url ? Player.url.toString() : ""
        const folder = Redesign.parentFolderPath(mrl)
        openFolder(folder !== "" ? folder : Redesign.defaultVideosFolder(), false)
    }

    Connections {
        target: MainCtx
        function onCompactLibraryOpenChanged() {
            if (MainCtx.compactLibraryOpen) {
                const mrl = Player.url ? Player.url.toString() : ""
                const folder = Redesign.parentFolderPath(mrl)
                if (folder !== "" && root.currentFolder === "")
                    root.openFolder(folder, false)
                else
                    root.rawItems = Redesign.listLocalFolderItems(root.currentFolder, false, false)
            }
        }
    }

    Connections {
        target: Redesign
        function onWatchedStateChanged() {
            root.rawItems = Redesign.listLocalFolderItems(root.currentFolder, false, false)
        }
    }

    Rectangle {
        anchors.fill: parent
        color: theme.palette.isDark ? Qt.rgba(0.08, 0.08, 0.09, 0.94) : Qt.rgba(0.96, 0.96, 0.97, 0.96)
        border.width: 1
        border.color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.1)

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: VLCStyle.dp(10, VLCStyle.scale)
            spacing: VLCStyle.dp(8, VLCStyle.scale)

            // Header: Back / Forward / Up + Expand to Full Library + Close
            RowLayout {
                Layout.fillWidth: true
                spacing: VLCStyle.dp(4, VLCStyle.scale)

                Widgets.ButtonExt {
                    enabled: root.backHistory.length > 0
                    implicitWidth: VLCStyle.dp(28, VLCStyle.scale)
                    implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                    text: "\u2190"
                    onClicked: root.goBack()
                }
                Widgets.ButtonExt {
                    enabled: root.forwardHistory.length > 0
                    implicitWidth: VLCStyle.dp(28, VLCStyle.scale)
                    implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                    text: "\u2192"
                    onClicked: root.goForward()
                }
                Widgets.ButtonExt {
                    enabled: root.breadcrumbs.length >= 2
                    implicitWidth: VLCStyle.dp(28, VLCStyle.scale)
                    implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                    text: "\u2191"
                    onClicked: root.goUp()
                }

                T.Label {
                    Layout.fillWidth: true
                    text: qsTr("Library")
                    color: theme.fg.primary
                    font.pixelSize: VLCStyle.fontSize_normal
                    font.weight: Font.DemiBold
                }

                T.Button {
                    padding: 0
                    leftPadding: VLCStyle.dp(8, VLCStyle.scale)
                    rightPadding: VLCStyle.dp(8, VLCStyle.scale)
                    implicitWidth: Math.max(VLCStyle.dp(26, VLCStyle.scale), implicitContentWidth + leftPadding + rightPadding)
                    implicitHeight: VLCStyle.dp(26, VLCStyle.scale)
                    T.ToolTip.visible: hovered
                    T.ToolTip.text: qsTr("Open Full Media Library")
                    background: Rectangle {
                        radius: VLCStyle.button_radius
                        color: parent.hovered ? (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.08)) : "transparent"
                    }
                    contentItem: T.Label {
                        text: "\u2197"
                        color: theme.fg.primary
                        font.pixelSize: VLCStyle.fontSize_normal
                        font.weight: Font.Bold
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: {
                        MainCtx.compactLibraryOpen = false
                        MainCtx.playerView = false
                    }
                }

                T.Button {
                    implicitWidth: VLCStyle.dp(26, VLCStyle.scale)
                    implicitHeight: VLCStyle.dp(26, VLCStyle.scale)
                    padding: 0
                    background: Rectangle {
                        radius: VLCStyle.button_radius
                        color: parent.hovered ? (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.08)) : "transparent"
                    }
                    contentItem: Widgets.IconLabel {
                        text: VLCIcons.close
                        color: theme.fg.secondary
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: MainCtx.compactLibraryOpen = false
                }
            }

            // Clickable Folder Breadcrumbs Row
            Flickable {
                Layout.fillWidth: true
                implicitHeight: VLCStyle.dp(26, VLCStyle.scale)
                contentWidth: crumbRow.implicitWidth
                clip: true

                Row {
                    id: crumbRow
                    spacing: VLCStyle.dp(4, VLCStyle.scale)

                    Repeater {
                        model: root.breadcrumbs
                        Row {
                            required property var modelData
                            required property int index
                            spacing: VLCStyle.dp(4, VLCStyle.scale)

                            T.Label {
                                visible: index > 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: ">"
                                color: theme.fg.secondary
                                font.pixelSize: VLCStyle.fontSize_small
                            }

                            T.Button {
                                padding: 0
                                leftPadding: VLCStyle.dp(6, VLCStyle.scale)
                                rightPadding: VLCStyle.dp(6, VLCStyle.scale)
                                implicitWidth: implicitContentWidth + leftPadding + rightPadding
                                implicitHeight: VLCStyle.dp(24, VLCStyle.scale)
                                hoverEnabled: true
                                background: Rectangle {
                                    radius: VLCStyle.dp(4, VLCStyle.scale)
                                    color: parent.hovered ? (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.08)) : "transparent"
                                }
                                contentItem: T.Label {
                                    text: modelData.name
                                    color: (index === root.breadcrumbs.length - 1) ? theme.fg.primary : theme.fg.secondary
                                    font.pixelSize: VLCStyle.fontSize_small
                                    font.weight: (index === root.breadcrumbs.length - 1) ? Font.DemiBold : Font.Normal
                                }
                                onClicked: root.openFolder(modelData.path, true)
                            }
                        }
                    }
                }
            }

            // Search + Sort + Grid/List Controls
            RowLayout {
                Layout.fillWidth: true
                spacing: VLCStyle.dp(4, VLCStyle.scale)

                Widgets.TextFieldExt {
                    Layout.fillWidth: true
                    implicitHeight: VLCStyle.dp(30, VLCStyle.scale)
                    radius: VLCStyle.button_radius
                    placeholderText: qsTr("Search folder...")
                    onTextChanged: root.searchQuery = text
                }

                Widgets.IconToolButton {
                    text: root.gridMode ? VLCIcons.list : VLCIcons.grid
                    description: root.gridMode ? qsTr("Switch to List") : qsTr("Switch to Grid")
                    onClicked: root.gridMode = !root.gridMode
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: VLCStyle.dp(6, VLCStyle.scale)

                T.Label {
                    Layout.fillWidth: true
                    text: qsTr("%1 items").arg(root.filteredItems.length)
                    color: theme.fg.secondary
                    font.pixelSize: VLCStyle.fontSize_small
                }

                Widgets.ComboBoxExt {
                    implicitWidth: VLCStyle.dp(138, VLCStyle.scale)
                    model: [qsTr("Name (A-Z)"), qsTr("Unwatched First"), qsTr("Watched First")]
                    currentIndex: root.sortMode
                    onActivated: (idx) => root.sortMode = idx
                }
            }

            // Scrollable Folder & Media List (supports Play, + Queue, Drag-to-Queue, Right-Click Menu)
            ListView {
                id: itemsList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: VLCStyle.dp(4, VLCStyle.scale)
                model: root.filteredItems

                delegate: Rectangle {
                    id: itemRow
                    required property var modelData
                    required property int index

                    readonly property bool isPlaying: !modelData.isFolder && Player.isStarted
                                                      && (Player.url && Player.url.toString() === modelData.mrl)

                    width: itemsList.width
                    height: root.gridMode ? VLCStyle.dp(62, VLCStyle.scale) : VLCStyle.dp(42, VLCStyle.scale)
                    radius: VLCStyle.button_radius
                    color: isPlaying
                           ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.18)
                           : (rowMouse.containsMouse
                              ? (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(0, 0, 0, 0.06))
                              : (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.03) : Qt.rgba(0, 0, 0, 0.02)))
                    border.width: isPlaying ? 1 : 0
                    border.color: isPlaying ? theme.accent : "transparent"

                    Drag.active: !modelData.isFolder && rowMouse.drag.active
                    Drag.dragType: Drag.Automatic
                    Drag.mimeData: modelData.isFolder ? ({}) : ({ "text/uri-list": modelData.mrl })

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        drag.target: modelData.isFolder ? null : dragProxy
                        onDoubleClicked: {
                            if (modelData.isFolder) {
                                root.openFolder(modelData.path, true)
                            } else {
                                MainPlaylistController.append([modelData.mrl], true)
                            }
                        }
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) {
                                itemMenu.targetItem = modelData
                                itemMenu.popup()
                            } else if (modelData.isFolder) {
                                root.openFolder(modelData.path, true)
                            }
                        }
                    }

                    Item {
                        id: dragProxy
                        width: 1; height: 1
                        Connections {
                            target: rowMouse.drag
                            function onActiveChanged() {
                                if (!rowMouse.drag.active) {
                                    dragProxy.x = 0
                                    dragProxy.y = 0
                                }
                            }
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: VLCStyle.dp(10, VLCStyle.scale)
                        anchors.rightMargin: VLCStyle.dp(6, VLCStyle.scale)
                        spacing: VLCStyle.dp(8, VLCStyle.scale)

                        T.Label {
                            text: modelData.isFolder ? "\uD83D\uDCC1" : (itemRow.isPlaying ? "\u25B6" : (modelData.watched ? "\u2713" : "\u25CB"))
                            color: itemRow.isPlaying ? theme.accent : (modelData.watched ? theme.fg.secondary : theme.accent)
                            font.pixelSize: VLCStyle.fontSize_normal
                        }

                        T.Label {
                            Layout.fillWidth: true
                            text: modelData.title || ""
                            color: theme.fg.primary
                            font.pixelSize: VLCStyle.fontSize_small
                            font.weight: itemRow.isPlaying ? Font.DemiBold : Font.Normal
                            elide: Text.ElideRight
                        }

                        T.Button {
                            visible: !modelData.isFolder && (rowMouse.containsMouse || hovered)
                            padding: 0
                            leftPadding: VLCStyle.dp(6, VLCStyle.scale)
                            rightPadding: VLCStyle.dp(6, VLCStyle.scale)
                            implicitWidth: implicitContentWidth + leftPadding + rightPadding
                            implicitHeight: VLCStyle.dp(24, VLCStyle.scale)
                            T.ToolTip.visible: hovered
                            T.ToolTip.text: qsTr("Add to Queue")
                            background: Rectangle {
                                radius: VLCStyle.dp(4, VLCStyle.scale)
                                color: parent.hovered ? theme.accent : (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.08))
                            }
                            contentItem: T.Label {
                                text: "+Q"
                                color: parent.hovered ? "#FFFFFF" : theme.fg.primary
                                font.pixelSize: VLCStyle.dp(10, VLCStyle.scale)
                                font.weight: Font.DemiBold
                            }
                            onClicked: MainPlaylistController.append([modelData.mrl], false)
                        }
                    }
                }
            }
        }
    }

    Controls.Menu {
        id: itemMenu
        property var targetItem: ({})

        Controls.MenuItem {
            text: itemMenu.targetItem.isFolder ? qsTr("Open Folder") : qsTr("Play")
            onTriggered: {
                if (itemMenu.targetItem.isFolder)
                    root.openFolder(itemMenu.targetItem.path, true)
                else
                    MainPlaylistController.append([itemMenu.targetItem.mrl], true)
            }
        }
        Controls.MenuItem {
            enabled: !itemMenu.targetItem.isFolder
            text: qsTr("Add to Queue")
            onTriggered: MainPlaylistController.append([itemMenu.targetItem.mrl], false)
        }
        Controls.MenuItem {
            enabled: !itemMenu.targetItem.isFolder
            text: itemMenu.targetItem.watched ? qsTr("Mark as Unwatched") : qsTr("Mark as Watched")
            onTriggered: Redesign.setUrlWatched(itemMenu.targetItem.mrl, !itemMenu.targetItem.watched)
        }
        Controls.MenuItem {
            text: qsTr("Pin to Sidebar")
            onTriggered: Redesign.addPinnedSidebarItem(itemMenu.targetItem.title, itemMenu.targetItem.path, itemMenu.targetItem.isFolder ? "folder" : "media")
        }
        Controls.MenuItem {
            enabled: !itemMenu.targetItem.isFolder
            text: qsTr("Manage Subtitles...")
            onTriggered: Redesign.openSubtitlesBatchDialog(1)
        }
        Controls.MenuItem {
            text: qsTr("Show in File Explorer")
            onTriggered: Redesign.revealInExplorer(itemMenu.targetItem.mrl || itemMenu.targetItem.path)
        }
    }
}
