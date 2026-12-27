/*****************************************************************************
 * Copyright (C) 2020-2026 VLC authors and VideoLAN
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

import VLC.MainInterface
import VLC.Style
import VLC.Util

Row {
    id: windowButtonGroup

    spacing: 0
    padding: 0
    width: implicitWidth

    property color color: theme.fg.primary
    property color hoverColor: theme.bg.primary.alpha(0.5)

    readonly property bool useWinIcons: ((MainCtx.osName === MainCtx.Windows) && (MainCtx.osVersion >= 10))
    readonly property bool showPipButton: MainCtx.playerView && (MainCtx.intfMainWindow.visibility !== Window.FullScreen)
    property bool showTopFullscreen: Redesign.getUiSetting("showTopFullscreen", true).toString() === "true"

    readonly property bool buttonHovered: {
        let h = false
        for (let i = 0; i < repeater.count; ++i) {
            const button = repeater.itemAt(i)
            if (button)
                h = h || button.hovered || button.showHovered
        }
        return h
    }

    Connections {
        target: Redesign
        function onUiPrefsChanged() {
            windowButtonGroup.showTopFullscreen = Redesign.getUiSetting("showTopFullscreen", true).toString() === "true"
        }
    }

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Window
    }

    Repeater {
        id: repeater
        model: MainCtx.csdButtonModel.windowCSDButtons

        delegate: Row {
            required property var modelData
            required property int index
            readonly property bool hovered: csdMainBtn.hovered || pipInlineSlot.hovered || fsInlineSlot.hovered
            readonly property bool showHovered: modelData.showHovered
            height: windowButtonGroup.height

            CSDWindowButton {
                id: csdMainBtn
                height: windowButtonGroup.height
                showHovered: modelData.showHovered
                externalPressed: modelData.externalPressed
                color: (modelData.type === CSDButton.Close && (hovered || modelData.showHovered))
                       ? "white"
                       : windowButtonGroup.color
                hoverColor: (modelData.type === CSDButton.Close) ? "#E81123" : windowButtonGroup.hoverColor
                isThemeDark: theme.palette.isDark
                Accessible.name: {
                    switch (modelData.type) {
                    case CSDButton.Minimize: return qsTr("Minimize")
                    case CSDButton.MaximizeRestore: return qsTr("Maximize")
                    case CSDButton.Close: return qsTr("Close")
                    }
                    return ""
                }

                iconTxt: {
                    switch (modelData.type) {
                    case CSDButton.Minimize:
                        return useWinIcons ? "\uE921" : VLCIcons.window_minimize
                    case CSDButton.MaximizeRestore:
                        if (useWinIcons)
                            return (MainCtx.intfMainWindow.visibility === Window.Maximized) ? "\uE923" : "\uE922"
                        return (MainCtx.intfMainWindow.visibility === Window.Maximized) ? VLCIcons.window_restore : VLCIcons.window_maximize
                    case CSDButton.Close:
                        return useWinIcons ? "\uE8BB" : VLCIcons.window_close
                    }
                    return ""
                }

                onClicked: modelData.click()
                onWidthChanged: Qt.callLater(csdMainBtn.updateRect)
                onHeightChanged: Qt.callLater(csdMainBtn.updateRect)

                Connections {
                    target: VLCStyle
                    function onAppWidthChanged() { Qt.callLater(csdMainBtn.updateRect) }
                    function onAppHeightChanged() { Qt.callLater(csdMainBtn.updateRect) }
                }

                function updateRect() {
                    const point = mapToItem(null, 0, 0)
                    modelData.rect = Qt.rect(point.x, point.y, width, height)
                }
            }

            // Picture-in-Picture / Dock button right after Minimize matching 08_window_controls.png
            T.Button {
                id: pipInlineSlot
                visible: modelData.type === CSDButton.Minimize && windowButtonGroup.showPipButton
                width: visible ? VLCStyle.dp(38, VLCStyle.scale) : 0
                height: windowButtonGroup.height
                padding: 0
                focusPolicy: Qt.NoFocus
                hoverEnabled: true
                T.ToolTip.visible: hovered
                T.ToolTip.delay: VLCStyle.delayToolTipAppear
                T.ToolTip.text: qsTr("Picture in Picture")
                Accessible.name: T.ToolTip.text

                onClicked: MainCtx.playerView = false

                background: Rectangle {
                    color: parent.down
                           ? (theme.palette.isDark ? Qt.lighter(windowButtonGroup.hoverColor, 1.2) : Qt.darker(windowButtonGroup.hoverColor, 1.2))
                           : (parent.hovered ? windowButtonGroup.hoverColor : "transparent")
                }

                contentItem: Item {
                    Image {
                        anchors.centerIn: parent
                        width: VLCStyle.dp(14, VLCStyle.scale)
                        height: VLCStyle.dp(14, VLCStyle.scale)
                        sourceSize: Qt.size(width * 2, height * 2)
                        source: SVGColorImage.colorize("qrc:///twotone/pip_btn.svg")
                                    .color1(windowButtonGroup.color)
                                    .accent(theme.accent)
                                    .uri()
                    }
                }
            }

            // Fullscreen button between Maximize and Close matching 08_window_controls.png
            CSDWindowButton {
                id: fsInlineSlot
                visible: modelData.type === CSDButton.MaximizeRestore && windowButtonGroup.showTopFullscreen
                width: visible ? VLCStyle.dp(38, VLCStyle.scale) : 0
                height: windowButtonGroup.height
                color: windowButtonGroup.color
                hoverColor: windowButtonGroup.hoverColor
                isThemeDark: theme.palette.isDark
                iconTxt: {
                    if (MainCtx.intfMainWindow.visibility === Window.FullScreen)
                        return useWinIcons ? "\uE73F" : VLCIcons.defullscreen
                    return useWinIcons ? "\uE740" : VLCIcons.fullscreen
                }
                T.ToolTip.visible: hovered
                T.ToolTip.delay: VLCStyle.delayToolTipAppear
                T.ToolTip.text: qsTr("Fullscreen")
                Accessible.name: T.ToolTip.text
                onClicked: MainCtx.toggleInterfaceFullScreen()
            }
        }
    }
}
