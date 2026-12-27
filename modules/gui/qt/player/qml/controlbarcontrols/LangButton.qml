/*****************************************************************************
 * Copyright (C) 2021-2026 VLC authors and VideoLAN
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

import VLC.Widgets as Widgets
import VLC.Style
import VLC.Player
import VLC.Util

T.ToolButton {
    id: root

    property bool paintOnly: false

    readonly property var _parentItem: {
        if ((typeof rootPlayer !== 'undefined') && (rootPlayer !== null))
            return rootPlayer
        else
            return g_mainDisplay
    }

    signal requestLockUnlockAutoHide(bool lock)
    signal menuOpened(var menu)

    Accessible.name: qsTr("Subtitles & Tracks")
    Accessible.role: Accessible.Button
    AccessibleCompat.id: "langButton"

    enabled: !paintOnly && menuLoader.status === Loader.Ready
    flat: true
    padding: 0
    implicitWidth: VLCStyle.dp(28, VLCStyle.scale)
    implicitHeight: VLCStyle.dp(28, VLCStyle.scale)

    T.ToolTip.visible: hovered || visualFocus
    T.ToolTip.delay: VLCStyle.delayToolTipAppear
    T.ToolTip.text: qsTr("Subtitles & Tracks")

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.ToolButton
        enabled: root.enabled || root.paintOnly
        hovered: root.hovered
        focused: root.visualFocus
        pressed: root.down
    }

    onClicked: {
        if (menuLoader.item.visible) {
            menuLoader.item.close()
        } else {
            menuLoader.item.initialTab = "subtitles"
            menuLoader.item.open()
        }
    }

    background: Widgets.AnimatedBackground {
        radius: VLCStyle.button_radius
        border.color: root.visualFocus ? theme.visualFocus : "transparent"
        color: root.checked || (menuLoader.item?.visible ?? false) || root.hovered
               ? Qt.alpha(theme.fg.primary, 0.1) : "transparent"
    }

    contentItem: Item {
        Image {
            anchors.centerIn: parent
            opacity: (menuLoader.item?.visible ?? false) ? 1.0 : theme.fg.primary.a // SVG colors have no alpha
            width: VLCStyle.dp(18, VLCStyle.scale)
            height: VLCStyle.dp(18, VLCStyle.scale)
            sourceSize: Qt.size(width * 2, height * 2)
            source: SVGColorImage.colorize("qrc:///twotone/subtitles_cc.svg")
                        .color1((menuLoader.item?.visible ?? false) ? theme.accent : theme.fg.primary)
                        .uri()
        }
    }

    Loader {
        id: menuLoader
        active: !root.paintOnly // the toolbar editor only draws the button
        sourceComponent: TracksMenu {
            id: menu
            parent: root
            initialTab: "subtitles"

            readonly property rect _viewRect: visible
                ? root.mapFromItem(root._parentItem,
                    Qt.rect(0, 0, root._parentItem.width, root._parentItem.positionSliderY))
                : Qt.rect(0, 0, 0, 0)

            width: Math.min(preferredWidth ?? root._parentItem.width, root._parentItem.width)
            x: _viewRect.x
            y: _viewRect.y + _viewRect.height - height
            z: 10

            focus: true
            closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutsideParent

            onOpened: {
                root.requestLockUnlockAutoHide(true)
                root.menuOpened(menu)
            }
            onClosed: {
                root.requestLockUnlockAutoHide(false)
                root.forceActiveFocus()
                root.menuOpened(null)
            }
        }
    }

    function forceUnlock() {
        if (menuLoader && menuLoader.item)
            menuLoader.item.close()
    }
}
