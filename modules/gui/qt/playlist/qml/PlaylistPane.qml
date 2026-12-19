/*****************************************************************************
 * Copyright (C) 2019 VLC authors and VideoLAN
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
import QtQml.Models


import VLC.MainInterface
import VLC.Widgets as Widgets
import VLC.Util
import VLC.Playlist
import VLC.Player
import VLC.Style

T.Pane {
    id: root

    property var model: PlaylistListModel {
        playlist: MainPlaylistController.playlist
    }
    readonly property ListSelectionModel selectionModel: listView?.selectionModel ?? null

    property bool useAcrylic: true

    readonly property real minimumWidth: contentItem.Layout.minimumWidth +
                                         leftPadding +
                                         rightPadding +
                                         2 * (VLCStyle.margin_xsmall)

    readonly property ListView listView: contentItem.listView

    property alias contextMenu: contextMenu

    property alias dragItem: dragItem

    property alias isDropAcceptableFunc: listView.isDropAcceptableFunc
    property alias acceptDropFunc: listView.acceptDropFunc

    property alias view: listView

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding)

    verticalPadding: VLCStyle.margin_normal

    Accessible.role: Accessible.Pane
    Accessible.name: qsTr("Play Queue")
    AccessibleCompat.id: "playqueuePane"

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.View

        focused: root.activeFocus
        hovered: root.hovered
        enabled: root.enabled
    }

    Widgets.DragItem {
        id: dragItem

        parent: root // We don't want this to be part of the layout content item
        view: root.listView

        onRequestData: (indexes, resolve, reject) => {
            resolve(indexes.map((index) => {
                const item = root.model.itemAt(index)
                return {
                    "title": item.title,
                    "cover": (!!item.artwork && item.artwork.toString() !== "") ? item.artwork : VLCStyle.noArtAlbumCover,
                    "url": item.url
                }
            }))
        }

        onRequestInputItems: (indexes, data, resolve, reject) => {
            resolve(root.model.getItemsForIndexes((indexes?.length > 0) ? indexes : root.selectionModel.selectedIndexesFlat))
        }
    }

    PlaylistContextMenu {
        id: contextMenu
        model: root.model
        proxyModel: (root.contentItem?.listView?.model instanceof AbstractProxyModel) ? root.contentItem.listView.model
                                                                                        : null
        selectionModel: root.selectionModel
        controler: MainPlaylistController
        ctx: MainCtx

        onJumpToCurrentPlaying: listView.positionViewAtIndex( MainPlaylistController.currentIndex, ItemView.Center)
    }

    background: Widgets.AcrylicBackground {
        enabled: root.useAcrylic
        tintColor: theme.bg.primary
    }

    contentItem: ColumnLayout {
        spacing: VLCStyle.margin_xxsmall

        Layout.minimumWidth: Math.max(VLCStyle.dp(240, VLCStyle.scale),
                                       Math.min(Math.max(noContentInfoColumn.implicitWidth,
                                                         titleRowLayout.implicitWidth),
                                                /* Minimum width should not be too large, we rely on elision otherwise: */
                                                Window.width / 3) + (headerColumn.Layout.leftMargin + headerColumn.Layout.rightMargin))

        readonly property ListView listView: listView

        Column {
            id: headerColumn

            Layout.fillHeight: false
            Layout.fillWidth: true
            Layout.leftMargin: VLCStyle.margin_normal
            Layout.rightMargin: VLCStyle.margin_normal

            spacing: VLCStyle.margin_xxxsmall

            RowLayout {
                id: titleRowLayout

                anchors.left: parent.left
                anchors.right: parent.right

                spacing: VLCStyle.margin_normal

                Widgets.SubtitleLabel {
                    id: titleLabel

                    Layout.fillWidth: true

                    text: qsTr("Play Queue")
                    color: theme.fg.primary
                    font.weight: Font.Bold
                    font.pixelSize: VLCStyle.dp(24, VLCStyle.scale)
                }

                Widgets.SortControl {
                    id: sort

                    font.pixelSize: VLCStyle.icon_banner

                    description : qsTr("Sort")

                    AccessibleCompat.id: "playqueueSort"

                    enabled: MainPlaylistController.count > 1

                    checked: MainPlaylistController.sortKey !== PlaylistController.SORT_KEY_NONE

                    popupAbove: false

                    model: MainPlaylistController.sortKeyTitleList

                    onSortSelected: key => {
                        MainPlaylistController.sortKey = key
                    }

                    onSortOrderSelected: type => {
                        if (type === Qt.AscendingOrder)
                            MainPlaylistController.sortOrder = PlaylistController.SORT_ORDER_ASC
                        else if (type === Qt.DescendingOrder)
                            MainPlaylistController.sortOrder = PlaylistController.SORT_ORDER_DESC

                        MainPlaylistController.sort()
                    }

                    sortOrder: {
                        if (MainPlaylistController.sortOrder === PlaylistController.SORT_ORDER_ASC) {
                            Qt.AscendingOrder
                        }
                        else if (MainPlaylistController.sortOrder === PlaylistController.SORT_ORDER_DESC) {
                            Qt.DescendingOrder
                        }
                    }

                    sortKey: MainPlaylistController.sortKey

                    Navigation.parentItem: root
                    Navigation.rightItem: searchBox
                    Navigation.downItem: listView
                }

                Widgets.SearchBox {
                    id: searchBox

                    enabled: MainPlaylistController.count > 1

                    toggleButton.font.pixelSize: VLCStyle.icon_banner

                    popBelow: true

                    displayRegexToggleButton: true
                    displayCaseSensitiveToggleButton: true

                    popup.width: Math.max(popup.implicitWidth, root.contentItem?.width * 0.6)
                    popup.topPadding: VLCStyle.margin_xxsmall

                    Navigation.parentItem: root
                    Navigation.leftItem: sort
                    Navigation.downItem: listView

                    Connections {
                        target: contextMenu

                        function onDiscardedFilteredOutItems() {
                            searchBox.retract()
                        }
                    }
                }
            }

            Widgets.CaptionLabel {
                color: theme.fg.secondary
                visible: listView.count !== 0
                text: {
                    if (listView.count <= 0)
                        return "" // Not visible otherwise

                    let duration
                    const model = listView.model
                    if (model instanceof PlaylistListModel) {
                        duration = model.duration
                    } else {
                        // Proxy model, we need to use `QAbstractItemModel` api:

                        duration = []
                        for (let i = 0; i < listView.count; ++i) {
                            const itemDuration = model.data(model.index(i, 0), PlaylistListModel.DurationRole)
                            console.assert(itemDuration !== undefined && itemDuration !== null) // typeof `vlcDuration`
                            duration.push(itemDuration)
                        }
                        duration = duration[0].sum(duration)
                    }

                    return qsTr("%1 elements, %2").arg(listView.count).arg(duration.formatLong())
                }
            }
        }

        // 3-Tab Right Drawer Switcher (Queue / Bookmarks / Chapters) matching Area 3
        Rectangle {
            id: drawerTabBar

            Layout.fillWidth: true
            Layout.leftMargin: VLCStyle.margin_normal
            Layout.rightMargin: VLCStyle.margin_normal
            Layout.topMargin: VLCStyle.margin_xsmall
            Layout.bottomMargin: VLCStyle.margin_xsmall
            implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
            radius: VLCStyle.button_radius
            color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.05)

            Component.onCompleted: {
                titleRowLayout.visible = Qt.binding(function() { return MainCtx.rightDrawerTab === 0 })
            }

            RowLayout {
                anchors.fill: parent
                anchors.margins: VLCStyle.dp(3, VLCStyle.scale)
                spacing: VLCStyle.dp(3, VLCStyle.scale)

                Repeater {
                    model: [
                        { label: qsTr("Queue"), idx: 0 },
                        { label: qsTr("Bookmarks"), idx: 1 },
                        { label: qsTr("Chapters"), idx: 2 }
                    ]

                    T.Button {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        padding: 0
                        hoverEnabled: true

                        readonly property bool isSelected: MainCtx.rightDrawerTab === modelData.idx

                        background: Rectangle {
                            radius: VLCStyle.dp(4, VLCStyle.scale)
                            color: parent.isSelected
                                   ? theme.accent
                                   : (parent.hovered ? (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06)) : "transparent")
                        }

                        contentItem: T.Label {
                            text: parent.modelData.label
                            color: parent.isSelected ? "#FFFFFF" : theme.fg.primary
                            font.pixelSize: VLCStyle.fontSize_small
                            font.weight: parent.isSelected ? Font.DemiBold : Font.Medium
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                        }

                        onClicked: MainCtx.rightDrawerTab = modelData.idx
                    }
                }
            }
        }

        Loader {
            id: drawerBookmarkModelLoader
            active: MainCtx.mediaLibraryAvailable
            source: "qrc:///qt/qml/VLC/MediaLibrary/MLBookmarkHelper.qml"
        }

        Item {
            // Spacer

            visible: MainCtx.rightDrawerTab === 0
            implicitHeight: VLCStyle.margin_xxsmall
        }

        RowLayout {
            visible: MainCtx.rightDrawerTab === 0 && listView.count !== 0

            Layout.fillHeight: false
            Layout.leftMargin: VLCStyle.margin_normal
            Layout.rightMargin: Math.max(listView.T.ScrollBar.vertical.width, VLCStyle.margin_normal)

            spacing: VLCStyle.margin_large

            Widgets.IconLabel {
                // play queue cover column
                Layout.preferredWidth: VLCStyle.icon_playlistArt

                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: VLCIcons.album_cover
                font.pixelSize: VLCStyle.icon_playlistHeader

                color: theme.fg.secondary

                Accessible.role: Accessible.ColumnHeader
                Accessible.name: qsTr("Cover")
                Accessible.ignored: false
            }

            //Use Text here as we're redefining its Accessible.role
            Text {
                Layout.fillWidth: true

                elide: Text.ElideRight
                font.pixelSize: VLCStyle.fontSize_normal
                textFormat: Text.PlainText

                verticalAlignment: Text.AlignVCenter
                text: qsTr("Title")
                color: theme.fg.secondary

                Accessible.role: Accessible.ColumnHeader
                Accessible.name: text
            }

            Widgets.IconLabel {
                Layout.preferredWidth: durationMetric.width

                text: VLCIcons.time
                color: theme.fg.secondary
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: VLCStyle.icon_playlistHeader

                Accessible.role: Accessible.ColumnHeader
                Accessible.name: qsTr("Duration")
                Accessible.ignored: false

                TextMetrics {
                    id: durationMetric

                    font.weight: Font.DemiBold
                    font.pixelSize: VLCStyle.fontSize_normal
                    text: "00:00"
                }
            }
        }

        Widgets.ListViewExt {
            id: listView

            visible: MainCtx.rightDrawerTab === 0
            Layout.fillWidth: true
            Layout.fillHeight: MainCtx.rightDrawerTab === 0
            Layout.preferredHeight: MainCtx.rightDrawerTab === 0 ? -1 : 0

            selectionModel: ListSelectionModel {
                model: listView.model
            }

            focus: true

            clip: !fadingEdge.implicitClipping && (height < contentHeight)

            model: proxyModel ?? root.model

            onWidthChanged: {
                if (searchBox.expanded) {
                    if (width < searchBox.textField.width)
                        searchBox.retract()
                }
            }

            property QtSortFilterProxyModel proxyModel

            function adjustFiltering() {
                // Once text changes, we switch to the proxy model.
                // We do not switch back to the source model after that.
                if (!proxyModel) {
                    proxyModel = proxyModelComponent.createObject(listView)
                }

                if (searchBox.regexButtonToggled)
                    proxyModel.setFilterRegularExpression(searchBox.searchPattern)
                else
                    proxyModel.setFilterFixedString(searchBox.searchPattern)
            }

            Component {
                id: proxyModelComponent

                QtSortFilterProxyModel {
                    filterRole: PlaylistListModel.FilterRole

                    sourceModel: root.model

                    filterCaseSensitivity: searchBox.caseSensitiveButtonToggled ? Qt.CaseSensitive
                                                                                : Qt.CaseInsensitive
                }
            }

            fadingEdge.backgroundColor: (root.background && root.background.visible && (root.background.color.a >= 1.0 || fadingEdge.uniformBackdrop)) ? root.background.color
                                                                                                                                                       : Qt.alpha(root.background.color, 0.0)

            function mappedSelectedIndexes() : var {
                let mappedSelectedIndexes

                if (!listView.selectionModel)
                    return [] // unlikely

                const selectedIndexes = listView.selectionModel.selectedIndexesFlat
                if (listView.proxyModel && listView.model === listView.proxyModel) {
                    mappedSelectedIndexes = []
                    for (let i = 0; i < selectedIndexes.length; ++i) {
                        const mappedIndex = listView.model.mapToSource(listView.model.index(selectedIndexes[i], 0))
                        mappedSelectedIndexes.push(mappedIndex.row)
                    }
                } else {
                    mappedSelectedIndexes = selectedIndexes
                }

                return mappedSelectedIndexes
            }

            isDropAcceptableFunc: function(drop, index) {
                if (drop.source === dragItem)
                    return Helpers.itemsMovable(listView.mappedSelectedIndexes(), index)
                else if (Helpers.isValidInstanceOf(drop.source, Widgets.DragItem))
                    return true
                else if (drop.hasUrls)
                    return true
                else
                    return false
            }

            acceptDropFunc: function(index, drop) {
                const item = drop.source;

                // NOTE: Move implementation.
                if (dragItem === item) {
                    root.model.moveItemsPre(listView.mappedSelectedIndexes(), index);
                    listView.forceActiveFocus();
                // NOTE: Dropping medialibrary content into the queue.
                } else if (Helpers.isValidInstanceOf(item, Widgets.DragItem)) {
                    return item.getSelectedInputItem().then((inputItems) => {
                            if (!Helpers.isArray(inputItems) || inputItems.length === 0) {
                                console.warn("can't convert items to input items");
                                return
                            }
                            MainPlaylistController.insert(index, inputItems, false)
                        }).then(() => { listView.forceActiveFocus(); })
                // NOTE: Dropping an external item (i.e. filesystem) into the queue.
                } else if (drop.hasUrls) {
                    const urlList = [];

                    for (let i = 0; i < drop.urls.length; ++i)
                        urlList.push(drop.urls[i]);

                    MainPlaylistController.insert(index, urlList, false);

                    // NOTE This is required otherwise backend may handle the drop as well yielding double addition.
                    drop.accept(Qt.IgnoreAction);
                    listView.forceActiveFocus();
                }

                return Promise.resolve()
            }

            property int shiftIndex: -1

            onShowContextMenu: (globalPos) => {
                contextMenu.popup(-1, globalPos)
            }

            Behavior on contentY {
                id: contentYBehavior

                enabled: false

                // NOTE: Usage of `SmoothedAnimation` is intentional here.
                SmoothedAnimation {
                    duration: VLCStyle.duration_veryLong
                    easing.type: Easing.InOutSine
                }
            }

            Component.onCompleted: {
                // WARNING: Tracking the current item and not the current index is intentional here.
                MainPlaylistController.currentItemChanged.connect(listView, () => {
                    // FIXME: Qt does not provide the `contentY` with `positionViewAtIndex()` for us
                    //        to animate. For that reason, we capture the new `contentY`, adjust
                    //        `contentY` to it is old value then enable the animation and set `contentY`
                    //        to its new value.
                    const oldContentY = listView.contentY
                    listView.positionViewAtIndex(MainPlaylistController.currentIndex, ListView.Contain)
                    const newContentY = listView.contentY
                    if (Math.abs(oldContentY - newContentY) >= Number.EPSILON) {
                        contentYBehavior.enabled = false
                        listView.contentY = oldContentY
                        contentYBehavior.enabled = true
                        listView.contentY = newContentY
                        contentYBehavior.enabled = false
                    }
                })

                searchBox.searchPatternChanged.connect(listView, listView.adjustFiltering)
                searchBox.regexButtonToggledChanged.connect(listView, listView.adjustFiltering)
            }

            Connections {
                target: listView.model

                function onRowsInserted() {
                    if (listView.currentIndex === -1)
                        listView.currentIndex = 0
                }

                function onModelReset() {
                    if (listView.currentIndex === -1 && listView.count > 0)
                        listView.currentIndex = 0
                }
            }

            delegate: PlaylistDelegate {
                id: delegate

                width: listView.contentWidth
                rightPadding: Math.max(listView.T.ScrollBar.vertical.width, VLCStyle.margin_normal)

                contextMenu: root.contextMenu

                dragItem: root.dragItem

                isDropAcceptable: listView.isDropAcceptableFunc
                acceptDrop: listView.acceptDropFunc

                onContainsDragChanged: listView.updateItemContainsDrag(this, containsDrag)

                onIsCurrentChanged: {
                    if (isCurrent)
                        listView.fadingEdge.excludeItem = delegate
                    else if (listView.fadingEdge.excludeItem === delegate)
                        listView.fadingEdge.excludeItem = null
                }

                Component.onCompleted: {
                    listView.delegateInstantiated(delegate)
                }
            }

            Keys.onDeletePressed: {
                let items

                const selectedIndexes = selectionModel.selectedIndexesFlat
                if (listView.proxyModel && listView.model === listView.proxyModel) {
                    items = []
                    for (let i = 0; i < selectedIndexes.length; ++i) {
                        const mappedIndex = listView.proxyModel.mapToSource(listView.proxyModel.index(selectedIndexes[i], 0))
                        items.push(mappedIndex.row)
                    }
                } else {
                    items = selectedIndexes
                }

                if (items.length > 0)
                    root.model.removeItems(items)
            }

            Navigation.parentItem: root
            Navigation.upItem: sort

            onActionAtIndex: (index) => {
                if (index < 0)
                    return

                MainPlaylistController.goTo(index, true)
            }

            Column {
                id: noContentInfoColumn

                anchors.centerIn: parent

                visible: false
                enabled: visible

                opacity: (listView.activeFocus) ? 1.0 : 0.4

                Binding on visible {
                    delayed: true
                    value: (listView.count === 0 && !listView.footerItem.firstItemIndicatorVisible)
                }

                Widgets.IconLabel {
                    id: label

                    anchors.horizontalCenter: parent.horizontalCenter

                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter

                    text: VLCIcons.playlist

                    color: theme.fg.primary

                    font.pixelSize: VLCStyle.dp(48, VLCStyle.scale)
                }

                T.Label {
                    anchors.topMargin: VLCStyle.margin_xlarge

                    anchors.horizontalCenter: parent.horizontalCenter

                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter

                    text: (listView.proxyModel &&
                           listView.model === listView.proxyModel &&
                           listView.count !== root.model.count) ? qsTr("No results")
                                                                : qsTr("No content yet")

                    color: label.color

                    font.pixelSize: VLCStyle.fontSize_xxlarge
                }

                T.Label {
                    anchors.topMargin: VLCStyle.margin_normal

                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter

                    text: qsTr("Drag & Drop some content here!")
                    visible: (listView.proxyModel && listView.model === listView.proxyModel) ? (listView.count === root.model.count)
                                                                                             : true

                    color: label.color

                    font.pixelSize: VLCStyle.fontSize_large
                }
            }
        }

        // Bookmarks Tab View (Area 3)
        ColumnLayout {
            id: bookmarksTabView
            visible: MainCtx.rightDrawerTab === 1
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: VLCStyle.margin_normal
            Layout.rightMargin: VLCStyle.margin_normal
            spacing: VLCStyle.dp(8, VLCStyle.scale)

            property int editingIndex: -1

            RowLayout {
                Layout.fillWidth: true
                spacing: VLCStyle.dp(6, VLCStyle.scale)

                T.Label {
                    Layout.fillWidth: true
                    text: drawerBookmarkModelLoader.item
                          ? qsTr("%1 bookmarks").arg(bookmarksListView.count)
                          : qsTr("Media Library required")
                    color: theme.fg.secondary
                    font.pixelSize: VLCStyle.fontSize_small
                }

                T.Button {
                    enabled: !!drawerBookmarkModelLoader.item && Player.isStarted
                    padding: 0
                    leftPadding: VLCStyle.dp(10, VLCStyle.scale)
                    rightPadding: VLCStyle.dp(10, VLCStyle.scale)
                    implicitWidth: implicitContentWidth + leftPadding + rightPadding
                    implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                    hoverEnabled: true

                    background: Rectangle {
                        radius: VLCStyle.button_radius
                        color: parent.hovered ? Qt.lighter(theme.accent, 1.1) : theme.accent
                        opacity: parent.enabled ? 1.0 : 0.45
                    }

                    contentItem: T.Label {
                        text: qsTr("+ Add (Ctrl+B)")
                        color: "#FFFFFF"
                        font.pixelSize: VLCStyle.fontSize_small
                        font.weight: Font.DemiBold
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }

                    onClicked: {
                        if (drawerBookmarkModelLoader.item)
                            drawerBookmarkModelLoader.item.add()
                    }
                }
            }

            ListView {
                id: bookmarksListView
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: VLCStyle.dp(4, VLCStyle.scale)
                model: drawerBookmarkModelLoader.item ? drawerBookmarkModelLoader.item.model : null

                delegate: Rectangle {
                    id: bmRow
                    required property int index
                    required property string name
                    required property var time

                    width: bookmarksListView.width
                    height: VLCStyle.dp(44, VLCStyle.scale)
                    radius: VLCStyle.button_radius
                    color: bmMouse.containsMouse
                           ? (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05))
                           : (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.03) : Qt.rgba(0, 0, 0, 0.02))

                    MouseArea {
                        id: bmMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            if (drawerBookmarkModelLoader.item)
                                drawerBookmarkModelLoader.item.selectRow(bmRow.index)
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: VLCStyle.dp(10, VLCStyle.scale)
                        anchors.rightMargin: VLCStyle.dp(6, VLCStyle.scale)
                        spacing: VLCStyle.dp(6, VLCStyle.scale)

                        Rectangle {
                            radius: VLCStyle.dp(4, VLCStyle.scale)
                            color: Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.16)
                            implicitWidth: bmTimeLbl.implicitWidth + VLCStyle.dp(10, VLCStyle.scale)
                            implicitHeight: VLCStyle.dp(22, VLCStyle.scale)

                            T.Label {
                                id: bmTimeLbl
                                anchors.centerIn: parent
                                text: bmRow.time && bmRow.time.formatHMS ? bmRow.time.formatHMS() : "00:00"
                                color: theme.accent
                                font.pixelSize: VLCStyle.fontSize_small
                                font.weight: Font.DemiBold
                            }
                        }

                        T.Label {
                            visible: bookmarksTabView.editingIndex !== bmRow.index
                            Layout.fillWidth: true
                            text: bmRow.name !== "" ? bmRow.name : qsTr("Bookmark %1").arg(bmRow.index + 1)
                            color: theme.fg.primary
                            font.pixelSize: VLCStyle.fontSize_small
                            elide: Text.ElideRight
                        }

                        Widgets.TextFieldExt {
                            id: bmEditField
                            visible: bookmarksTabView.editingIndex === bmRow.index
                            Layout.fillWidth: true
                            implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                            radius: VLCStyle.dp(4, VLCStyle.scale)
                            text: bmRow.name
                            font.pixelSize: VLCStyle.fontSize_small
                            onAccepted: {
                                if (drawerBookmarkModelLoader.item)
                                    drawerBookmarkModelLoader.item.renameAt(bmRow.index, text)
                                bookmarksTabView.editingIndex = -1
                            }
                        }

                        T.Button {
                            implicitWidth: VLCStyle.dp(24, VLCStyle.scale)
                            implicitHeight: VLCStyle.dp(24, VLCStyle.scale)
                            padding: 0
                            hoverEnabled: true
                            background: Rectangle {
                                radius: VLCStyle.dp(4, VLCStyle.scale)
                                color: parent.hovered ? Qt.rgba(1, 1, 1, 0.1) : "transparent"
                            }
                            contentItem: T.Label {
                                text: "\u270E"
                                color: theme.fg.secondary
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            onClicked: {
                                if (bookmarksTabView.editingIndex === bmRow.index) {
                                    if (drawerBookmarkModelLoader.item)
                                        drawerBookmarkModelLoader.item.renameAt(bmRow.index, bmEditField.text)
                                    bookmarksTabView.editingIndex = -1
                                } else {
                                    bookmarksTabView.editingIndex = bmRow.index
                                    bmEditField.text = bmRow.name
                                    bmEditField.forceActiveFocus()
                                }
                            }
                        }

                        T.Button {
                            implicitWidth: VLCStyle.dp(24, VLCStyle.scale)
                            implicitHeight: VLCStyle.dp(24, VLCStyle.scale)
                            padding: 0
                            hoverEnabled: true
                            background: Rectangle {
                                radius: VLCStyle.dp(4, VLCStyle.scale)
                                color: parent.hovered ? Qt.rgba(0.9, 0.25, 0.25, 0.25) : "transparent"
                            }
                            contentItem: T.Label {
                                text: "\u00D7"
                                color: theme.fg.secondary
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            onClicked: {
                                if (drawerBookmarkModelLoader.item)
                                    drawerBookmarkModelLoader.item.removeAt(bmRow.index)
                            }
                        }
                    }
                }

                T.Label {
                    anchors.centerIn: parent
                    visible: bookmarksListView.count === 0
                    width: parent.width - VLCStyle.dp(24, VLCStyle.scale)
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    color: theme.fg.secondary
                    font.pixelSize: VLCStyle.fontSize_normal
                    text: drawerBookmarkModelLoader.item
                          ? qsTr("No bookmarks saved for this media yet.\nClick + Add or press Ctrl+B.")
                          : qsTr("Enable Media Library to store persistent bookmarks.")
                }
            }
        }

        // Chapters Tab View (Area 3)
        ColumnLayout {
            id: chaptersTabView
            visible: MainCtx.rightDrawerTab === 2
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: VLCStyle.margin_normal
            Layout.rightMargin: VLCStyle.margin_normal
            spacing: VLCStyle.dp(8, VLCStyle.scale)

            T.Label {
                Layout.fillWidth: true
                text: Player.hasChapters
                      ? qsTr("%1 chapters").arg(chaptersListView.count)
                      : qsTr("No chapters in this media")
                color: theme.fg.secondary
                font.pixelSize: VLCStyle.fontSize_small
            }

            ListView {
                id: chaptersListView
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: VLCStyle.dp(4, VLCStyle.scale)
                model: Player.chapters

                delegate: Rectangle {
                    id: chapRow
                    required property int index
                    required property string display
                    required property bool checked
                    required property var time

                    width: chaptersListView.width
                    height: VLCStyle.dp(44, VLCStyle.scale)
                    radius: VLCStyle.button_radius
                    color: checked
                           ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.14)
                           : (chapMouse.containsMouse
                              ? (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05))
                              : (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.03) : Qt.rgba(0, 0, 0, 0.02)))
                    border.width: checked ? 1 : 0
                    border.color: checked ? theme.accent : "transparent"

                    MouseArea {
                        id: chapMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: Player.chapters.selectChapter(chapRow.index)
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: VLCStyle.dp(10, VLCStyle.scale)
                        anchors.rightMargin: VLCStyle.dp(10, VLCStyle.scale)
                        spacing: VLCStyle.dp(10, VLCStyle.scale)

                        T.Label {
                            text: (chapRow.index + 1 < 10 ? "0" : "") + (chapRow.index + 1)
                            color: chapRow.checked ? theme.accent : theme.fg.secondary
                            font.pixelSize: VLCStyle.fontSize_small
                            font.weight: Font.Bold
                        }

                        T.Label {
                            Layout.fillWidth: true
                            text: chapRow.display !== "" ? chapRow.display : qsTr("Chapter %1").arg(chapRow.index + 1)
                            color: theme.fg.primary
                            font.pixelSize: VLCStyle.fontSize_small
                            font.weight: chapRow.checked ? Font.DemiBold : Font.Normal
                            elide: Text.ElideRight
                        }

                        T.Label {
                            text: chapRow.time && chapRow.time.formatHMS ? chapRow.time.formatHMS() : ""
                            color: theme.fg.secondary
                            font.pixelSize: VLCStyle.fontSize_small
                        }
                    }
                }
            }
        }

        // Drawer Footer Controls (Queue: Add / Remove / Repeat / Shuffle / Clear; Bookmarks: Clear All)
        Rectangle {
            id: drawerFooterBar
            visible: MainCtx.rightDrawerTab !== 2
            clip: true
            Layout.fillWidth: true
            Layout.leftMargin: VLCStyle.margin_small
            Layout.rightMargin: VLCStyle.margin_small
            Layout.bottomMargin: VLCStyle.margin_small
            implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
            radius: VLCStyle.button_radius
            color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.04)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: VLCStyle.dp(4, VLCStyle.scale)
                anchors.rightMargin: VLCStyle.dp(4, VLCStyle.scale)
                spacing: VLCStyle.dp(2, VLCStyle.scale)

                T.Button {
                    visible: MainCtx.rightDrawerTab === 0
                    implicitWidth: VLCStyle.dp(24, VLCStyle.scale)
                    implicitHeight: VLCStyle.dp(26, VLCStyle.scale)
                    padding: 0
                    hoverEnabled: true
                    T.ToolTip.visible: hovered
                    T.ToolTip.text: qsTr("Add media to queue")
                    background: Rectangle {
                        radius: VLCStyle.dp(4, VLCStyle.scale)
                        color: parent.hovered ? Qt.rgba(1, 1, 1, 0.1) : "transparent"
                    }
                    contentItem: T.Label {
                        text: "+"
                        color: theme.fg.primary
                        font.pixelSize: VLCStyle.fontSize_normal
                        font.weight: Font.Bold
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: DialogsProvider.PLAppendDialog()
                }

                T.Button {
                    visible: MainCtx.rightDrawerTab === 0
                    enabled: listView.selectionModel && listView.selectionModel.hasSelection
                    implicitWidth: VLCStyle.dp(24, VLCStyle.scale)
                    implicitHeight: VLCStyle.dp(26, VLCStyle.scale)
                    padding: 0
                    hoverEnabled: true
                    T.ToolTip.visible: hovered
                    T.ToolTip.text: qsTr("Remove selected")
                    background: Rectangle {
                        radius: VLCStyle.dp(4, VLCStyle.scale)
                        color: parent.hovered ? Qt.rgba(1, 1, 1, 0.1) : "transparent"
                    }
                    contentItem: T.Label {
                        text: "-"
                        color: parent.enabled ? theme.fg.primary : theme.fg.secondary
                        font.pixelSize: VLCStyle.fontSize_normal
                        font.weight: Font.Bold
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: {
                        const sel = listView.mappedSelectedIndexes()
                        if (sel.length > 0)
                            root.model.removeItems(sel)
                    }
                }

                Item { Layout.fillWidth: true }

                T.Button {
                    visible: MainCtx.rightDrawerTab === 0
                    implicitWidth: VLCStyle.dp(26, VLCStyle.scale)
                    implicitHeight: VLCStyle.dp(26, VLCStyle.scale)
                    padding: 0
                    hoverEnabled: true
                    checked: MainPlaylistController.random
                    T.ToolTip.visible: hovered
                    T.ToolTip.text: qsTr("Shuffle")
                    background: Rectangle {
                        radius: VLCStyle.dp(4, VLCStyle.scale)
                        color: parent.checked
                               ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.22)
                               : (parent.hovered ? Qt.rgba(1, 1, 1, 0.1) : "transparent")
                    }
                    contentItem: Widgets.IconLabel {
                        text: VLCIcons.shuffle
                        color: parent.checked ? theme.accent : theme.fg.primary
                        font.pixelSize: VLCStyle.dp(14, VLCStyle.scale)
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: MainPlaylistController.toggleRandom()
                }

                T.Button {
                    visible: MainCtx.rightDrawerTab === 0
                    implicitWidth: VLCStyle.dp(26, VLCStyle.scale)
                    implicitHeight: VLCStyle.dp(26, VLCStyle.scale)
                    padding: 0
                    hoverEnabled: true
                    checked: MainPlaylistController.repeatMode !== PlaylistController.REPEAT_NONE
                    T.ToolTip.visible: hovered
                    T.ToolTip.text: qsTr("Repeat")
                    background: Rectangle {
                        radius: VLCStyle.dp(4, VLCStyle.scale)
                        color: parent.checked
                               ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.22)
                               : (parent.hovered ? Qt.rgba(1, 1, 1, 0.1) : "transparent")
                    }
                    contentItem: Widgets.IconLabel {
                        text: MainPlaylistController.repeatMode === PlaylistController.REPEAT_ONE
                              ? VLCIcons.repeat_one : VLCIcons.repeat_all
                        color: parent.checked ? theme.accent : theme.fg.primary
                        font.pixelSize: VLCStyle.dp(14, VLCStyle.scale)
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: MainPlaylistController.toggleRepeatMode()
                }

                T.Button {
                    topPadding: 0
                    bottomPadding: 0
                    leftPadding: VLCStyle.dp(8, VLCStyle.scale)
                    rightPadding: VLCStyle.dp(8, VLCStyle.scale)
                    implicitWidth: Math.max(VLCStyle.dp(44, VLCStyle.scale), implicitContentWidth + leftPadding + rightPadding)
                    implicitHeight: VLCStyle.dp(26, VLCStyle.scale)
                    Layout.minimumWidth: implicitWidth
                    hoverEnabled: true
                    background: Rectangle {
                        radius: VLCStyle.dp(4, VLCStyle.scale)
                        color: parent.hovered ? Qt.rgba(0.9, 0.25, 0.25, 0.2) : "transparent"
                    }
                    contentItem: T.Label {
                        text: qsTr("Clear")
                        color: theme.fg.secondary
                        font.pixelSize: VLCStyle.fontSize_small
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: {
                        if (MainCtx.rightDrawerTab === 0)
                            MainPlaylistController.clear()
                        else if (MainCtx.rightDrawerTab === 1 && drawerBookmarkModelLoader.item)
                            drawerBookmarkModelLoader.item.clear()
                    }
                }
            }
        }
    }

    Keys.priority: Keys.AfterItem
    Keys.forwardTo: listView
    Keys.onPressed: (event) => root.Navigation.defaultKeyAction(event)

    component PlaylistToggleButton : Widgets.IconToolButton {
        id: playlistBtn

        focus: true

        font.pixelSize: VLCStyle.icon_banner
        text: VLCIcons.playlist
        description: qsTr("Play queue")

        AccessibleCompat.id: "playqueueToggle"

        width: VLCStyle.bannerButton_width
        height: VLCStyle.bannerButton_height
        //highlighted: MainCtx.playlistVisible

        property Item plListView

        DropArea {
            anchors.fill: parent

            onContainsDragChanged: {
                if (containsDrag) {
                    _timer.restart()

                    if (playlistBtn.plListView)
                        MainCtx.setCursor(Qt.DragCopyCursor)
                } else {
                    _timer.stop()

                    if (playlistBtn.plListView)
                        MainCtx.restoreCursor()
                }
            }

            onEntered: (drag) => {
                const plListView = playlistBtn.plListView
                if (plListView) {
                    console.assert(plListView.isDropAcceptableFunc)
                    console.assert(plListView.model)
                    if (plListView.isDropAcceptableFunc(drag, plListView.model.count)) {
                        drag.accept()
                    } else {
                        drag.accepted = false
                    }
                } else {
                    drag.accepted = false
                }
            }

            onDropped: (drop) => {
                const plListView = playlistBtn.plListView
                if (plListView) {
                    console.assert(plListView.acceptDropFunc)
                    plListView.acceptDropFunc(plListView.model.count, drop)
                }
            }

            Timer {
                id: _timer
                interval: VLCStyle.duration_humanMoment

                onTriggered: {
                    MainCtx.playqueuePanel.visible = true
                }
            }
        }
    }
}
