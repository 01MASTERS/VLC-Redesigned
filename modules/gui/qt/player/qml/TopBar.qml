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
import QtQuick.Templates as T
import QtQuick.Layouts
import QtQuick.Window


import VLC.MainInterface
import VLC.Style
import VLC.PlayerControls
import VLC.Playlist
import VLC.Widgets as Widgets
import VLC.Menus as Menus
import VLC.Util

FocusScope{
    id: root

    // Properties

    required property int textWidth

    // For now, used for d&d functionality
    // Not strictly necessary to set
    property Item plListView

    property int reservedHeight: 0

    property int topMargin: 0
    property int sideMargin: 0

    property string title

    property bool showCSD: false
    property bool showToolbar: false
    property bool pinControls: false

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Window
    }

    // Private

    property bool _showTopBar: (pinControls === false || showToolbar === false)

    property bool _showCenterText: (showToolbar === false)

    readonly property int _sideMargin: VLCStyle.margin_small + sideMargin
    property bool _inLayout: false

    // Aliases

    property bool resumeVisible: false

    property bool playlistVisible: false

    // Signals

    signal togglePlaylistVisibility()
    signal requestLockUnlockAutoHide(bool lock)
    signal backRequested()

    ///incomming signal to request all menu and popup to close
    signal forceUnlock()

    // Settings

    Accessible.role: Accessible.ToolBar
    Accessible.name: qsTr("Player topbar")
    AccessibleCompat.id: "playerTopBar"

    // Events

    Component.onCompleted: _layout()

    onShowCSDChanged: _layout()
    onPinControlsChanged: _layout()
    onShowToolbarChanged: _layout()
    onTopMarginChanged: _layout()
    onSideMarginChanged: _layout()

    on_ShowTopBarChanged: _layout()
    on_ShowCenterTextChanged: _layout()

    // Functions

    // FIXME: Imperative layouting in QML is stupid, this needs to be gone.
    function _layoutLine(c1, c2, offset)
    {
        let c1Height = c1?.implicitHeight ?? 0
        let c2Height = c2?.implicitHeight ?? 0

        if (c2 === csdDecorations) {
            //csdDecorations.implicitHeight gets overwritten when the height is set,
            //VLCStyle.icon_normal is its initial value
            c2Height = VLCStyle.icon_normal
        }

        const lineHeight = Math.max(c1Height, c2Height)

        if (c1) {
            c1.height = lineHeight
            c1.anchors.topMargin = offset
        }

        if (c2) {
            c2.height = lineHeight
            c2.anchors.topMargin = offset
        }
        return lineHeight
    }

    // FIXME: Imperative layouting in QML is stupid, this needs to be gone.
    //FIXME: if CSD will be weirdly placed if application safe-area are used,
    //nota that if you need a safe area (kiosk mode), you probably don't need CSD
    function _layout() {
        if (_inLayout)
            return
        _inLayout = true
        try {
            let offset = topMargin

            if (_showCenterText && !showToolbar) {
                // Single clean header row with Left tools, Centered Title, and CSD Window Buttons
                const lineHeight = Math.max(logoOrResume.implicitHeight, playlistGroup.implicitHeight, VLCStyle.dp(36, VLCStyle.scale))

                centerTitleText.y = 0
                centerTitleText.height = lineHeight

                csdDecorations.height = lineHeight

                logoOrResume.height = lineHeight
                logoOrResume.anchors.topMargin = 0

                playlistGroup.height = lineHeight
                playlistGroup.anchors.topMargin = 0

                offset += lineHeight
            } else {
                let left = undefined
                let right = undefined
                let logoPlaced = false

                if (showToolbar) {
                    left = menubar
                }

                if (showCSD) {
                    right = csdDecorations
                    if (!left) {
                        left = logoOrResume
                        logoPlaced = true
                    }
                }

                if (!!left || !!right) {
                    offset += _layoutLine(left, right, offset)

                    if (showCSD) {
                        tapNDrag.height = offset
                    }
                }

                if (!logoPlaced) {
                    left = logoOrResume
                } else {
                    left = undefined
                }

                if (_showTopBar)
                    right = playlistGroup
                else
                    right = undefined

                offset += _layoutLine(left, right, offset)
            }

            implicitHeight = offset
            reservedHeight = offset
        } finally {
            _inLayout = false
        }
    }

    // Children

    //drag and dbl click the titlebar in CSD mode
    Loader {
        id: tapNDrag

        anchors.fill: parent
        active: root.showCSD
        source: "qrc:///qt/qml/VLC/Widgets/CSDTitlebarTapNDrapHandler.qml"

        Connections {
            target: tapNDrag.item
            enabled: tapNDrag.status === Loader.Ready
            function onCsdMenuVisibleChanged() {
                root.requestLockUnlockAutoHide(tapNDrag.item.csdMenuVisible)
            }
        }
    }

    // Components -
    Menus.Menubar {
        id: menubar

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.leftMargin: root.sideMargin
        anchors.right: root.showCSD ? csdDecorations.left : parent.right


        visible: root.showToolbar
        enabled: root.showToolbar

        onHoveredChanged: menu => root.requestLockUnlockAutoHide(hovered)
        onMenuOpenedChanged: menu => root.requestLockUnlockAutoHide(menuOpened)
        onImplicitHeightChanged: root._layout()
    }

    Item {
        id: logoOrResume

        anchors.left: root.left
        anchors.top: root.top
        anchors.leftMargin: root._sideMargin

        implicitWidth: leftBarRow.implicitWidth
        implicitHeight: _showTopBar ? leftBarRow.implicitHeight : 0

        onImplicitHeightChanged: root._layout()

        RowLayout {
            id: leftBarRow

            anchors.verticalCenter: parent.verticalCenter
            visible: root._showTopBar
            spacing: VLCStyle.dp(4, VLCStyle.scale)

            implicitHeight: VLCStyle.dp(36, VLCStyle.scale)

            // VLC Cone Home Button
            T.Button {
                id: coneHomeBtn
                AccessibleCompat.id: "topBarBackButton"
                focus: true
                padding: 0
                implicitWidth: VLCStyle.dp(30, VLCStyle.scale)
                implicitHeight: VLCStyle.dp(30, VLCStyle.scale)
                hoverEnabled: true

                T.ToolTip.visible: hovered
                T.ToolTip.delay: VLCStyle.delayToolTipAppear
                T.ToolTip.text: qsTr("Back to Media Library")
                Accessible.name: T.ToolTip.text

                background: Rectangle {
                    radius: VLCStyle.button_radius
                    color: parent.hovered
                           ? (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.08))
                           : "transparent"
                }

                contentItem: Item {
                    Widgets.BannerCone {
                        id: logo
                        anchors.centerIn: parent
                        color: theme.accent
                    }
                }

                Navigation.parentItem: root
                Navigation.rightItem: consolidatedMenuBtn
                onClicked: root.backRequested()
                onHoveredChanged: root.requestLockUnlockAutoHide(hovered)
            }

            // Consolidated Top Menu ("...")
            T.Button {
                id: consolidatedMenuBtn
                AccessibleCompat.id: "topBarMenuButton"
                padding: 0
                implicitWidth: VLCStyle.dp(30, VLCStyle.scale)
                implicitHeight: VLCStyle.dp(30, VLCStyle.scale)
                hoverEnabled: true
                checked: topConsolidatedMenu.visible

                T.ToolTip.visible: hovered
                T.ToolTip.delay: VLCStyle.delayToolTipAppear
                T.ToolTip.text: qsTr("VLC Menu")
                Accessible.name: T.ToolTip.text

                background: Rectangle {
                    radius: VLCStyle.button_radius
                    color: (parent.checked || parent.hovered)
                           ? (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.09))
                           : "transparent"
                }

                contentItem: Widgets.IconLabel {
                    text: VLCIcons.ellipsis
                    color: theme.fg.primary
                    font.pixelSize: VLCStyle.dp(16, VLCStyle.scale)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }

                Navigation.parentItem: root
                Navigation.leftItem: coneHomeBtn
                Navigation.rightItem: compactLibBtn

                onClicked: {
                    if (topConsolidatedMenu.visible)
                        topConsolidatedMenu.close()
                    else
                        topConsolidatedMenu.popup(this, 0, height + VLCStyle.dp(4, VLCStyle.scale))
                }
                onHoveredChanged: root.requestLockUnlockAutoHide(hovered)

                Menus.ConsolidatedTopMenu {
                    id: topConsolidatedMenu
                    onAboutToShow: root.requestLockUnlockAutoHide(true)
                    onAboutToHide: root.requestLockUnlockAutoHide(false)
                }

                Connections {
                    target: root
                    function onForceUnlock() {
                        topConsolidatedMenu.close()
                    }
                }
            }

            // Subtle divider
            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: VLCStyle.dp(2, VLCStyle.scale)
                Layout.rightMargin: VLCStyle.dp(2, VLCStyle.scale)
                width: 1
                height: VLCStyle.dp(16, VLCStyle.scale)
                color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.14)
            }

            // Compact Library Drawer Toggle
            T.Button {
                id: compactLibBtn
                AccessibleCompat.id: "topBarCompactLibraryButton"
                padding: 0
                implicitWidth: VLCStyle.dp(30, VLCStyle.scale)
                implicitHeight: VLCStyle.dp(30, VLCStyle.scale)
                hoverEnabled: true
                checked: MainCtx.compactLibraryOpen

                T.ToolTip.visible: hovered
                T.ToolTip.delay: VLCStyle.delayToolTipAppear
                T.ToolTip.text: qsTr("Toggle Library Drawer")
                Accessible.name: T.ToolTip.text

                background: Rectangle {
                    radius: VLCStyle.button_radius
                    color: parent.hovered ? (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.08)) : "transparent"
                }

                contentItem: Item {
                    Image {
                        anchors.centerIn: parent
                        width: VLCStyle.dp(16, VLCStyle.scale)
                        height: VLCStyle.dp(16, VLCStyle.scale)
                        sourceSize: Qt.size(width * 2, height * 2)
                        source: SVGColorImage.colorize("qrc:///twotone/library_drawer.svg")
                                    .color1(compactLibBtn.checked ? theme.accent : theme.fg.primary)
                                    .accent(theme.accent)
                                    .uri()
                    }
                }

                Navigation.parentItem: root
                Navigation.leftItem: consolidatedMenuBtn
                Navigation.rightItem: folderChipBtn
                onClicked: MainCtx.compactLibraryOpen = !MainCtx.compactLibraryOpen
                onHoveredChanged: root.requestLockUnlockAutoHide(hovered)
            }

            // Clickable Folder Breadcrumb Pill (opens Compact Library Drawer)
            T.Button {
                id: folderChipBtn
                readonly property string folderName: Player.isStarted
                                                     ? Redesign.folderDisplayName(Player.url ? Player.url.toString() : "")
                                                     : ""
                visible: folderName !== ""
                Accessible.name: folderName
                padding: 0
                leftPadding: VLCStyle.dp(8, VLCStyle.scale)
                rightPadding: VLCStyle.dp(10, VLCStyle.scale)
                implicitWidth: implicitContentWidth + leftPadding + rightPadding
                implicitHeight: VLCStyle.dp(26, VLCStyle.scale)
                hoverEnabled: true

                background: Rectangle {
                    radius: VLCStyle.button_radius
                    color: parent.hovered
                           ? (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.08))
                           : "transparent"
                }

                contentItem: RowLayout {
                    spacing: VLCStyle.dp(6, VLCStyle.scale)
                    Image {
                        Layout.preferredWidth: VLCStyle.dp(16, VLCStyle.scale)
                        Layout.preferredHeight: VLCStyle.dp(16, VLCStyle.scale)
                        sourceSize: Qt.size(width * 2, height * 2)
                        source: SVGColorImage.colorize("qrc:///twotone/open_folder.svg")
                                    .color1(Qt.tint(theme.bg.primary, theme.fg.secondary))
                                    .accent(Qt.tint(theme.bg.primary, theme.fg.secondary))
                                    .uri()
                    }
                    T.Label {
                        text: folderChipBtn.folderName
                        color: theme.fg.primary
                        font.pixelSize: VLCStyle.fontSize_small
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                        Layout.maximumWidth: VLCStyle.dp(170, VLCStyle.scale)
                    }
                }

                Navigation.parentItem: root
                Navigation.leftItem: compactLibBtn
                onClicked: MainCtx.compactLibraryOpen = !MainCtx.compactLibraryOpen
                onHoveredChanged: root.requestLockUnlockAutoHide(hovered)
            }
        }
    }

    //FIXME use the the right class
    T.Label {
        id: centerTitleText

        readonly property int _leftLimit: logoOrResume.x + logoOrResume.width + VLCStyle.margin_small
        readonly property int _rightLimit: root.showCSD
                                           ? csdDecorations.x - VLCStyle.margin_small
                                           : (playlistGroup.visible ? playlistGroup.x - VLCStyle.margin_small : root.width - VLCStyle.margin_small)
        readonly property int _availableWidth: Math.max(0, _rightLimit - _leftLimit)
        readonly property int _centerX: ((root.width - centerTitleText.implicitWidth) / 2)
        readonly property bool _alignHCenter: _centerX > _leftLimit
                                              && _centerX + centerTitleText.implicitWidth < _rightLimit

        visible: _showCenterText && root.title !== ""

        enabled: visible

        x: _alignHCenter ? Math.round((root.width - width) / 2) : _leftLimit
        width: Math.min(centerTitleText._availableWidth, centerTitleText.implicitWidth)

        leftPadding: VLCStyle.margin_small
        rightPadding: VLCStyle.margin_small

        text: root.title
        color: theme.fg.secondary
        font.pixelSize: VLCStyle.dp(13, VLCStyle.scale)
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }

    //FIXME use the the right class
    T.Label {
        id: leftTitleText

        anchors.left: parent.left
        anchors.top: logoOrResume.bottom
        anchors.leftMargin: root._sideMargin

        width: root.textWidth - VLCStyle.margin_normal

        visible: false

        enabled: visible

        topPadding: VLCStyle.margin_large
        leftPadding: VLCStyle.margin_small

        text: root.title
        horizontalAlignment: Text.AlignLeft
        color: theme.fg.primary
        font.weight: Font.DemiBold
        font.pixelSize: VLCStyle.dp(18, VLCStyle.scale)
        elide: Text.ElideRight
    }

    Loader {
        id: csdDecorations

        anchors.top: parent.top
        anchors.right: parent.right

        focus: false
        height: VLCStyle.icon_normal
        active: root.showCSD
        enabled: root.showCSD
        visible: root.showCSD
        source:  VLCStyle.palette.hasCSDImage
            ? "qrc:///qt/qml/VLC/Widgets/CSDThemeButtonSet.qml"
            : "qrc:///qt/qml/VLC/Widgets/CSDWindowButtonSet.qml"

        Connections {
            target: csdDecorations.item
            enabled: csdDecorations.status === Loader.Ready
            function onButtonHoveredChanged() { root.requestLockUnlockAutoHide(csdDecorations.item.buttonHovered) }
        }
    }

    Row {
        id: playlistGroup

        property int extraRightMargin: (root._showCenterText && !root.showToolbar && root.showCSD)
                                       ? Math.max(0, root.width - csdDecorations.x)
                                       : 0

        focus: false
        spacing: VLCStyle.margin_xxsmall

        anchors.top: parent.top
        anchors.right: parent.right
        anchors.rightMargin: root._sideMargin + extraRightMargin

        visible: root._showTopBar && !root.showCSD

        Widgets.IconToolButton {
            id: fullscreenBtn

            readonly property bool fullscreen: MainCtx.intfMainWindow?.visibility === Window.FullScreen

            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: VLCStyle.icon_banner
            text: fullscreen ? VLCIcons.defullscreen : VLCIcons.fullscreen
            description: fullscreen ? qsTr("Exit Fullscreen") : qsTr("Fullscreen")
            width: VLCStyle.bannerButton_width
            height: VLCStyle.bannerButton_height
            onClicked: MainCtx.toggleInterfaceFullScreen()
            onHoveredChanged: root.requestLockUnlockAutoHide(hovered)
        }
    }
}
