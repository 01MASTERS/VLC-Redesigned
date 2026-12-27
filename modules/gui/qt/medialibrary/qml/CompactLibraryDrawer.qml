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
import VLC.Player
import VLC.Playlist
import VLC.Dialogs
import VLC.Util

FocusScope {
    id: root

    implicitWidth: VLCStyle.dp(364, VLCStyle.scale)

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Window
    }

    readonly property int sectionVideos: 0
    readonly property int sectionMusic: 1
    readonly property int sectionNetwork: 2
    readonly property int sectionPlaylists: 3
    readonly property int sectionRecent: 4

    property int section: sectionVideos
    readonly property bool folderSection: section === sectionVideos || section === sectionMusic
    readonly property string title: [qsTr("Videos"), qsTr("Music"), qsTr("Network"), qsTr("Playlists"), qsTr("Recent")][section]

    property string currentFolder: ""
    property var backHistory: []
    property var forwardHistory: []
    property var rawItems: []
    property var pinnedItems: Redesign.pinnedSidebarItems()
    property int sortMode: Number(Redesign.getUiSetting("drawerSort", 4))
    property bool gridMode: Redesign.getUiSetting("drawerGrid", false).toString() === "true"
    property string searchQuery: ""

    // order matches the sort menu
    readonly property var sortLabels: [qsTr("Unwatched First"), qsTr("Watched First"), qsTr("Newest First"),
                                       qsTr("Oldest First"), qsTr("Title A-Z"), qsTr("Title Z-A")]

    readonly property var breadcrumbs: folderSection ? Redesign.folderBreadcrumbs(currentFolder) : []

    readonly property var items: {
        const q = searchQuery.trim().toLowerCase()
        const out = rawItems.filter((it) => q === "" || String(it.title).toLowerCase().includes(q))
        const byTitle = (a, b) => String(a.title).localeCompare(String(b.title), undefined, { numeric: true })
        const compare = [
            (a, b) => (a.watched - b.watched) || byTitle(a, b),
            (a, b) => (b.watched - a.watched) || byTitle(a, b),
            (a, b) => b.modified - a.modified,
            (a, b) => a.modified - b.modified,
            byTitle,
            (a, b) => byTitle(b, a)
        ][sortMode] ?? byTitle
        if (folderSection)
            out.sort((a, b) => (b.isFolder - a.isFolder) || compare(a, b))
        return out
    }

    function refresh() {
        if (folderSection) {
            rawItems = Redesign.listLocalFolderItems(currentFolder, section === sectionVideos, section === sectionMusic)
            Redesign.requestFolderDetails(currentFolder, rawItems.filter((it) => !it.isFolder).map((it) => it.mrl))
        } else if (section === sectionNetwork) {
            rawItems = Redesign.savedStreamPlaylists().map((p, i) => ({ title: p.name, urls: p.urls, streamIndex: i }))
        } else {
            rawItems = []
        }
    }

    function openFolder(path, pushHistory) {
        if (!path)
            path = section === sectionMusic ? Redesign.defaultMusicFolder() : Redesign.defaultVideosFolder()
        if (pushHistory && currentFolder !== "" && currentFolder !== path) {
            backHistory = backHistory.concat(currentFolder)
            forwardHistory = []
        }
        currentFolder = path
        Redesign.recordFolderVisit(path)
        refresh()
    }

    function openSection(newSection, path) {
        if (section === newSection && !path)
            return
        section = newSection
        backHistory = []
        forwardHistory = []
        searchField.clear()
        if (folderSection)
            openFolder(path ?? "", false)
        else
            refresh()
    }

    function goBack() {
        forwardHistory = forwardHistory.concat(currentFolder)
        const previous = backHistory[backHistory.length - 1]
        backHistory = backHistory.slice(0, -1)
        openFolder(previous, false)
    }

    function goForward() {
        backHistory = backHistory.concat(currentFolder)
        const next = forwardHistory[forwardHistory.length - 1]
        forwardHistory = forwardHistory.slice(0, -1)
        openFolder(next, false)
    }

    function activate(item) {
        if (item.isFolder)
            openFolder(item.path, true)
        else if (item.urls)
            MainPlaylistController.append(item.urls, true)
        else
            MainPlaylistController.append([item.mrl], true)
    }

    function addToSection() {
        if (section === sectionNetwork) {
            Redesign.openNetworkStreamDialog()
        } else if (section === sectionPlaylists) {
            Redesign.openNewPlaylistDialog()
        } else {
            const folder = Redesign.browseDirectory(qsTr("Add a folder to the library"), currentFolder)
            if (folder !== "") {
                Redesign.addMediaLibraryFolder(folder)
                openFolder(folder, true)
            }
        }
    }

    Component.onCompleted: {
        section = Player.isStarted && !Player.hasVideoOutput ? sectionMusic : sectionVideos
        openFolder(Redesign.parentFolderPath(Player.url ? Player.url.toString() : ""), false)
    }

    Connections {
        target: Redesign
        function onWatchedStateChanged() { root.refresh() }
        function onStreamPlaylistsChanged() { root.refresh() }
        function onPinnedItemsChanged() { root.pinnedItems = Redesign.pinnedSidebarItems() }
        function onFolderDetailsReady(folder, details) {
            if (!root.folderSection || folder !== root.currentFolder)
                return
            root.rawItems = root.rawItems.map((it) => details[it.mrl] ? Object.assign({}, it, details[it.mrl]) : it)
        }
    }

    component SvgIcon : Image {
        property string name
        property color tint: theme.fg.secondary
        readonly property color opaque: Qt.tint(theme.bg.primary, tint) // SVG colors have no alpha
        width: VLCStyle.dp(18, VLCStyle.scale)
        height: width
        sourceSize: Qt.size(width * 2, height * 2)
        source: name === "" ? "" : SVGColorImage.colorize("qrc:///twotone/" + name + ".svg").color1(opaque).accent(opaque).uri()
    }

    component RailButton : T.AbstractButton {
        id: railButton
        property string iconName
        property string description

        Layout.alignment: Qt.AlignHCenter
        implicitWidth: VLCStyle.dp(34, VLCStyle.scale)
        implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
        hoverEnabled: true
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: description
        T.ToolTip.visible: hovered || visualFocus
        T.ToolTip.delay: VLCStyle.delayToolTipAppear
        T.ToolTip.text: description

        background: Rectangle {
            radius: VLCStyle.button_radius
            color: Qt.alpha(theme.fg.primary, railButton.hovered ? 0.08 : 0.0)
            border.width: railButton.visualFocus ? 1 : 0
            border.color: theme.visualFocus
        }
        contentItem: Item {
            SvgIcon {
                anchors.centerIn: parent
                name: railButton.iconName
                tint: railButton.checked ? theme.accent : theme.fg.secondary
            }
        }
    }

    // One row (list) or tile (grid), for every section
    component EntryDelegate : T.ItemDelegate {
        id: entry

        property string iconName: "library_videos"
        property string thumbnail
        property real progress: 0.0
        property bool watched: false
        property bool playing: false
        property bool tile: false
        property var dragMrls: []
        property bool hasMenu: false

        signal menuRequested(point globalPos)

        readonly property color textColor: playing ? theme.accent
                                                   : (hovered || visualFocus) ? theme.fg.primary : theme.fg.secondary

        implicitHeight: tile ? VLCStyle.dp(112, VLCStyle.scale) : VLCStyle.dp(38, VLCStyle.scale)
        padding: VLCStyle.dp(5, VLCStyle.scale)
        hoverEnabled: true
        Accessible.name: text

        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.mimeData: ({ "text/uri-list": dragMrls.join("\r\n") })
        Drag.active: dragHandler.active

        DragHandler {
            id: dragHandler
            enabled: entry.dragMrls.length > 0
            target: null
        }

        TapHandler {
            enabled: entry.hasMenu
            acceptedButtons: Qt.RightButton
            onTapped: (point) => entry.menuRequested(point.globalPosition)
        }

        background: Rectangle {
            radius: VLCStyle.button_radius
            color: Qt.alpha(theme.fg.primary, entry.hovered || entry.visualFocus ? 0.07 : 0.0)
        }

        contentItem: GridLayout {
            flow: entry.tile ? GridLayout.TopToBottom : GridLayout.LeftToRight
            columnSpacing: VLCStyle.dp(10, VLCStyle.scale)
            rowSpacing: VLCStyle.dp(4, VLCStyle.scale)
            opacity: entry.watched && !entry.playing ? 0.55 : 1.0

            Rectangle {
                Layout.fillWidth: entry.tile
                Layout.fillHeight: entry.tile
                Layout.preferredWidth: VLCStyle.dp(28, VLCStyle.scale)
                Layout.preferredHeight: VLCStyle.dp(28, VLCStyle.scale)
                radius: VLCStyle.dp(3, VLCStyle.scale)
                color: cover.status === Image.Ready ? "black" : "transparent"
                clip: true

                Image {
                    id: cover
                    anchors.fill: parent
                    asynchronous: true
                    sourceSize: Qt.size(0, VLCStyle.dp(entry.tile ? 160 : 56, VLCStyle.scale))
                    fillMode: Image.PreserveAspectCrop
                    source: entry.thumbnail !== "" ? VLCAccessImage.uri(entry.thumbnail) : ""
                }

                T.Label {
                    anchors.centerIn: parent
                    visible: entry.iconName === ""
                    text: "+"
                    color: entry.textColor
                    font.pixelSize: VLCStyle.fontSize_xlarge
                }

                SvgIcon {
                    anchors.centerIn: parent
                    visible: cover.status !== Image.Ready
                    name: entry.iconName
                    tint: entry.textColor
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    height: VLCStyle.dp(2, VLCStyle.scale)
                    width: parent.width * (entry.watched ? 1.0 : entry.progress)
                    color: theme.accent
                }
            }

            RowLayout {
                spacing: VLCStyle.dp(4, VLCStyle.scale)

                T.Label {
                    Layout.fillWidth: true
                    text: entry.text
                    color: entry.textColor
                    font.pixelSize: VLCStyle.fontSize_normal
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }

                Widgets.IconToolButton {
                    id: menuButton
                    visible: entry.hasMenu && (entry.hovered || entry.visualFocus || activeFocus)
                    text: VLCIcons.ellipsis
                    description: qsTr("More options")
                    font.pixelSize: VLCStyle.icon_toolbar
                    onClicked: entry.menuRequested(mapToGlobal(0, height))
                }
            }
        }
    }

    component DrawerMenu : NativeMenu {
        onRequestData: (requestID, indexes) => setData(requestID, null)
    }

    DrawerMenu {
        id: itemMenu
        property var target: ({})
        readonly property bool media: !target.isFolder && !target.urls

        actions: [
            { "text": itemMenu.target.isFolder ? qsTr("Open") : qsTr("Play"), "action": () => root.activate(itemMenu.target) },
            { "text": itemMenu.target.watched ? qsTr("Mark as Unwatched") : qsTr("Mark as Watched"), "visible": itemMenu.media,
              "action": () => Redesign.setUrlWatched(itemMenu.target.mrl, !itemMenu.target.watched) },
            { "text": qsTr("Stream"), "visible": itemMenu.media,
              "action": () => DialogsProvider.streamingDialog([itemMenu.target.mrl], true) },
            { "text": qsTr("Convert"), "visible": itemMenu.media,
              "action": () => DialogsProvider.streamingDialog([itemMenu.target.mrl], false) },
            { "text": qsTr("Add to Queue"), "visible": !itemMenu.target.isFolder,
              "action": () => MainPlaylistController.append(itemMenu.target.urls ?? [itemMenu.target.mrl], false) },
            { "text": qsTr("Pin to Sidebar"), "visible": Boolean(itemMenu.target.isFolder),
              "action": () => Redesign.addPinnedSidebarItem(itemMenu.target.title, itemMenu.target.path, "folder") },
            { "text": qsTr("Add Subtitle Tracks"), "visible": itemMenu.media && root.section === root.sectionVideos,
              "action": () => Redesign.openSubtitlesBatchDialog(1) },
            { "text": qsTr("Show in File Explorer"), "visible": !itemMenu.target.urls,
              "action": () => Redesign.revealInExplorer(itemMenu.target.mrl) },
            { "text": qsTr("Remove"), "visible": Boolean(itemMenu.target.urls),
              "action": () => Redesign.removeStreamPlaylist(itemMenu.target.streamIndex) }
        ]
    }

    DrawerMenu {
        id: sortMenu
        actions: root.sortLabels.map((label, i) => ({
            "text": (i === root.sortMode ? "\u2713  " : "     ") + label,
            "action": () => { root.sortMode = i; Redesign.setUiSetting("drawerSort", i) }
        }))
    }

    DrawerMenu {
        id: pinMenu
        property int target: -1
        actions: [{ "text": qsTr("Unpin"), "action": () => Redesign.removePinnedSidebarItem(pinMenu.target) }]
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: VLCStyle.dp(44, VLCStyle.scale)
            color: theme.bg.secondary

            ColumnLayout {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.topMargin: VLCStyle.dp(6, VLCStyle.scale)
                spacing: VLCStyle.dp(6, VLCStyle.scale)

                RailButton {
                    iconName: "library_videos"; description: qsTr("Videos")
                    checked: root.section === root.sectionVideos
                    onClicked: root.openSection(root.sectionVideos)
                }
                RailButton {
                    iconName: "library_music"; description: qsTr("Music")
                    checked: root.section === root.sectionMusic
                    onClicked: root.openSection(root.sectionMusic)
                }
                RailButton {
                    iconName: "open_network"; description: qsTr("Network")
                    checked: root.section === root.sectionNetwork
                    onClicked: root.openSection(root.sectionNetwork)
                }
                RailButton {
                    iconName: "library_playlists"; description: qsTr("Playlists")
                    visible: MainCtx.mediaLibraryAvailable
                    checked: root.section === root.sectionPlaylists
                    onClicked: root.openSection(root.sectionPlaylists)
                }
                RailButton {
                    iconName: "open_recent"; description: qsTr("Recent")
                    visible: MainCtx.mediaLibraryAvailable
                    checked: root.section === root.sectionRecent
                    onClicked: root.openSection(root.sectionRecent)
                }

                Repeater {
                    model: root.pinnedItems
                    RailButton {
                        id: pin
                        required property var modelData
                        required property int index
                        iconName: "open_folder"; description: modelData.title
                        checked: root.folderSection && root.currentFolder === modelData.path
                        onClicked: root.openSection(root.sectionVideos, modelData.path)

                        TapHandler {
                            acceptedButtons: Qt.RightButton
                            onTapped: (point) => {
                                pinMenu.target = pin.index
                                pinMenu.popup([], point.globalPosition)
                            }
                        }
                    }
                }

                Widgets.IconToolButton {
                    Layout.alignment: Qt.AlignHCenter
                    text: VLCIcons.add
                    description: qsTr("Pin a folder")
                    onClicked: {
                        const folder = Redesign.browseDirectory(qsTr("Pin a folder"), root.currentFolder)
                        if (folder !== "")
                            Redesign.addPinnedSidebarItem(folder.split("/").pop(), folder, "folder")
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: theme.bg.primary

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: VLCStyle.dp(12, VLCStyle.scale)
                spacing: VLCStyle.dp(8, VLCStyle.scale)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: VLCStyle.dp(6, VLCStyle.scale)

                    Widgets.IconToolButton {
                        visible: root.folderSection
                        enabled: root.backHistory.length > 0
                        text: VLCIcons.ic_fluent_chevron_left_24
                        description: qsTr("Back")
                        onClicked: root.goBack()
                    }
                    Widgets.IconToolButton {
                        visible: root.folderSection
                        enabled: root.forwardHistory.length > 0
                        text: VLCIcons.ic_fluent_chevron_right_24
                        description: qsTr("Forward")
                        onClicked: root.goForward()
                    }

                    // Address line: "... > parent > current", each part is clickable
                    Repeater {
                        model: root.breadcrumbs.slice(-3)
                        T.AbstractButton {
                            id: crumb
                            required property var modelData
                            required property int index
                            readonly property bool last: index === Math.min(root.breadcrumbs.length, 3) - 1
                            readonly property bool collapsed: index === 0 && root.breadcrumbs.length > 2

                            Layout.fillWidth: last
                            Layout.maximumWidth: last ? Number.POSITIVE_INFINITY : VLCStyle.dp(80, VLCStyle.scale)
                            hoverEnabled: true
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData.name
                            implicitWidth: implicitContentWidth
                            implicitHeight: implicitContentHeight
                            onClicked: if (!last) root.openFolder(modelData.path, true)

                            contentItem: T.Label {
                                text: (crumb.collapsed ? "\u2026" : crumb.modelData.name) + (crumb.last ? "" : "  \u203A")
                                color: crumb.last || crumb.hovered ? theme.fg.primary : theme.fg.secondary
                                font.pixelSize: VLCStyle.fontSize_normal
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                            }
                        }
                    }

                    T.Label {
                        Layout.fillWidth: true
                        visible: !root.folderSection
                        text: root.title
                        color: theme.fg.primary
                        font.pixelSize: VLCStyle.fontSize_normal
                    }

                    T.AbstractButton {
                        implicitWidth: VLCStyle.dp(24, VLCStyle.scale)
                        implicitHeight: VLCStyle.dp(24, VLCStyle.scale)
                        hoverEnabled: true
                        activeFocusOnTab: true
                        Accessible.role: Accessible.Button
                        Accessible.name: T.ToolTip.text
                        T.ToolTip.visible: hovered || visualFocus
                        T.ToolTip.delay: VLCStyle.delayToolTipAppear
                        T.ToolTip.text: qsTr("Open full library")
                        contentItem: Item {
                            SvgIcon {
                                anchors.centerIn: parent
                                name: "open_full"
                                tint: parent.parent.hovered ? theme.fg.primary : theme.fg.secondary
                            }
                        }
                        onClicked: {
                            MainCtx.compactLibraryOpen = false
                            MainCtx.playerView = false
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: VLCStyle.dp(8, VLCStyle.scale)

                    T.Label {
                        Layout.fillWidth: true
                        readonly property int count: mlLoader.active ? (mlLoader.item?.count ?? 0) : root.items.length
                        text: (count === 1 ? qsTr("%1 item") : qsTr("%1 items")).arg(count)
                        color: theme.fg.secondary
                        font.pixelSize: VLCStyle.fontSize_normal
                    }
                    Widgets.IconToolButton {
                        visible: root.folderSection
                        text: VLCIcons.topbar_sort
                        description: qsTr("Sort")
                        onClicked: sortMenu.popup([], mapToGlobal(0, height))
                    }
                    Widgets.IconToolButton {
                        text: root.gridMode ? VLCIcons.list : VLCIcons.grid
                        description: root.gridMode ? qsTr("List view") : qsTr("Grid view")
                        onClicked: {
                            root.gridMode = !root.gridMode
                            Redesign.setUiSetting("drawerGrid", root.gridMode)
                        }
                    }
                    Widgets.IconToolButton {
                        visible: !mlLoader.active
                        text: VLCIcons.search
                        description: qsTr("Search")
                        checked: searchField.visible
                        onClicked: {
                            searchField.visible = !searchField.visible
                            if (searchField.visible)
                                searchField.forceActiveFocus()
                            else
                                searchField.clear()
                        }
                    }
                }

                Widgets.TextFieldExt {
                    id: searchField
                    visible: false
                    Layout.fillWidth: true
                    placeholderText: qsTr("Search")
                    onTextChanged: root.searchQuery = text
                    Keys.onEscapePressed: { clear(); visible = false }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: theme.border
                }

                EntryDelegate {
                    Layout.fillWidth: true
                    visible: root.section !== root.sectionRecent
                    iconName: ""
                    text: root.section === root.sectionNetwork ? qsTr("Add Network Stream")
                          : root.section === root.sectionPlaylists ? qsTr("Create playlist")
                          : qsTr("Add folder")
                    onClicked: root.addToSection()
                }

                GridView {
                    id: itemsView

                    readonly property int columns: root.gridMode ? Math.max(1, Math.floor(width / VLCStyle.dp(130, VLCStyle.scale))) : 1

                    visible: !mlLoader.active
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    cellWidth: Math.floor(width / columns)
                    cellHeight: root.gridMode ? VLCStyle.dp(116, VLCStyle.scale) : VLCStyle.dp(40, VLCStyle.scale)
                    model: root.items
                    T.ScrollBar.vertical: Widgets.ScrollBarExt { }

                    delegate: EntryDelegate {
                        required property var modelData
                        width: GridView.view.cellWidth
                        text: modelData.title
                        tile: root.gridMode
                        iconName: modelData.isFolder ? "open_folder" : modelData.urls ? "open_network"
                                  : playing ? "library_videos" : root.section === root.sectionMusic ? "library_music" : "library_videos"
                        thumbnail: modelData.thumbnail ?? ""
                        progress: modelData.progress ?? 0.0
                        watched: Boolean(modelData.watched)
                        playing: Player.isStarted && !!modelData.mrl && Player.url.toString() === modelData.mrl
                        dragMrls: modelData.urls ?? [modelData.mrl]
                        hasMenu: true
                        onClicked: root.activate(modelData)
                        onMenuRequested: (globalPos) => {
                            itemMenu.target = modelData
                            itemMenu.popup([], globalPos)
                        }
                    }

                    T.Label {
                        anchors.centerIn: parent
                        visible: root.items.length === 0
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        color: theme.fg.secondary
                        font.pixelSize: VLCStyle.fontSize_normal
                        text: root.searchQuery !== "" ? qsTr("No results")
                              : root.section === root.sectionNetwork ? qsTr("No saved streams yet")
                              : qsTr("No media in this folder")
                    }
                }

                // Playlists and history come from the media library
                Loader {
                    id: mlLoader
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    active: root.section === root.sectionPlaylists || root.section === root.sectionRecent
                    visible: active
                    sourceComponent: ListView {
                        id: mlView

                        clip: true
                        model: helper.item?.model ?? null
                        T.ScrollBar.vertical: Widgets.ScrollBarExt { }

                        Loader {
                            id: helper
                            source: root.section === root.sectionRecent ? "qrc:///qt/qml/VLC/MediaLibrary/MLRecentHelper.qml"
                                                                        : "qrc:///qt/qml/VLC/MediaLibrary/MLPlaylistHelper.qml"
                        }

                        delegate: EntryDelegate {
                            required property var model
                            width: ListView.view.width
                            text: (root.section === root.sectionRecent ? (model.title || model.fileName) : model.name) ?? ""
                            iconName: root.section === root.sectionRecent ? "library_videos" : "library_playlists"
                            thumbnail: (root.section === root.sectionRecent ? model.small_cover : model.thumbnail) ?? ""
                            progress: model.progress ?? 0.0
                            onClicked: helper.item.playId(model.id)
                        }

                        T.Label {
                            anchors.centerIn: parent
                            visible: mlView.count === 0
                            color: theme.fg.secondary
                            font.pixelSize: VLCStyle.fontSize_normal
                            text: root.section === root.sectionRecent ? qsTr("Nothing played yet") : qsTr("No playlists yet")
                        }
                    }
                }
            }
        }
    }
}
