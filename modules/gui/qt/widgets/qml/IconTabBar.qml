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

import VLC.Style
import VLC.Util

// Side panel tabs with an accent underline: model is [{ text, icon, value }]
RowLayout {
    id: root

    property var model: []
    property var value

    signal activated(var value)

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Window
    }

    spacing: 0

    Repeater {
        model: root.model
        T.AbstractButton {
            id: tab
            required property var modelData

            Layout.fillWidth: true
            implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
            implicitWidth: implicitContentWidth
            hoverEnabled: true
            activeFocusOnTab: true
            checked: root.value === modelData.value
            Accessible.role: Accessible.PageTab
            Accessible.name: modelData.text
            Accessible.selected: checked
            onClicked: root.activated(modelData.value)

            background: Item {
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: tab.checked ? VLCStyle.dp(2, VLCStyle.scale) : 1
                    color: tab.checked ? theme.accent : theme.border
                }
                Rectangle {
                    anchors.fill: parent
                    visible: tab.visualFocus
                    color: "transparent"
                    border.color: theme.visualFocus
                }
            }

            contentItem: Item {
                implicitWidth: content.implicitWidth + VLCStyle.dp(8, VLCStyle.scale)
                Row {
                    id: content
                    anchors.centerIn: parent
                    spacing: VLCStyle.dp(6, VLCStyle.scale)

                    Image {
                        anchors.verticalCenter: parent.verticalCenter
                        width: VLCStyle.dp(15, VLCStyle.scale)
                        height: width
                        sourceSize: Qt.size(width * 2, height * 2)
                        source: SVGColorImage.colorize("qrc:///twotone/" + tab.modelData.icon + ".svg")
                                    .color1(tab.checked ? theme.accent : Qt.tint(theme.bg.primary, theme.fg.secondary))
                                    .accent(tab.checked ? theme.accent : Qt.tint(theme.bg.primary, theme.fg.secondary))
                                    .uri()
                    }
                    T.Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: tab.modelData.text
                        color: tab.checked || tab.hovered ? theme.fg.primary : theme.fg.secondary
                        font.pixelSize: VLCStyle.fontSize_small
                    }
                }
            }
        }
    }
}
