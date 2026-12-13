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
import QtQml.Models


import VLC.MainInterface
import VLC.Style
import VLC.Widgets as Widgets
import VLC.Player
import VLC.PlayerControls
import VLC.Util

T.Pane {
    id: root

    enum TimeTextPosition {
        Hide,
        AboveSlider,
        LeftRightSlider
    }

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding)

    topInset: root._singleRowMode ? 0 : sliderY

    bottomPadding: VLCStyle.margin_xsmall

    readonly property real sliderY: mapFromItem(contentItem, 0, contentItem.sliderY).y
    property int textPosition: ControlBar.TimeTextPosition.AboveSlider
    property int identifier: -1
    property real sliderHeight: (identifier === PlayerControlbarModel.Miniplayer)
                                ? VLCStyle.heightBar_xxsmall
                                : VLCStyle.seekbar_height
    property real bookmarksHeight: VLCStyle.controlBarBookmarksHeight
    property bool showRemainingTime: true

    readonly property bool _singleRowMode: (identifier !== PlayerControlbarModel.Miniplayer)
                                           && !(contentItem.playerControlLayout?.model?.center?.count > 0)

    property var menu: undefined

    signal requestLockUnlockAutoHide(bool lock)

    ///incomming signal to request all menu and popup to close
    signal forceUnlock()

    enabled: visible

    Keys.priority: Keys.AfterItem
    Keys.onPressed: (event) => root.Navigation.defaultKeyAction(event)
    Navigation.cancelAction: function() { History.previous(Qt.BacktabFocusReason) }

    Accessible.name: qsTr("Player controls")
    AccessibleCompat.id: "playerControlBar"

    function showChapterMarks() {
        if (contentItem.trackPositionSlider)
            contentItem.trackPositionSlider.showChapterMarks()
    }

    function applyMenu(menu) {
        if (root.menu === menu)
            return

        // NOTE: When applying a new menu we hide the previous one.
        if (menu)
            dismiss()

        root.menu = menu
    }

    function dismiss() {
        if ((typeof menu === undefined) || !menu)
            return
        if (menu.hasOwnProperty("dismiss"))
            menu.dismiss()
        else if (menu.hasOwnProperty("close"))
            menu.close()
    }

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Window
    }

    TextMetrics {
        id: timeTextMetrics
        font.pixelSize: (textPosition === ControlBar.TimeTextPosition.LeftRightSlider) ? VLCStyle.fontSize_small
                                                                                       : VLCStyle.fontSize_normal
        text: {
            // This text metrics is used for both the time and length, as we want them to have the same width.
            // Length might not be reported in some cases, for that reason we should check both and use the bigger one.

            // Some extra space to compensate non-monospaced fonts ("-" takes more space than ":", double "-" for guarantee)
            return (Player.time.isSubHour() && Player.length.isSubHour()) ? "00--00" : "00--00--00"
        }
    }

    background: Rectangle {
        color: theme.bg.primary
    }

    contentItem: ColumnLayout {
        spacing: root._singleRowMode ? 0 : VLCStyle.margin_xsmall

        readonly property real sliderY: root._singleRowMode ? singleRowContainer.y : row2.y

        property alias trackPositionSlider: trackPositionSlider

        property alias mediaRemainingTime: mediaRemainingTime

        property alias playerControlLayout: playerControlLayout

        readonly property list<Item> strayItems: [
            T.Label {
                id: mediaTime

                Layout.preferredWidth: (root._singleRowMode || textPosition === ControlBar.TimeTextPosition.LeftRightSlider)
                                       ? timeTextMetrics.width : -1
                Layout.alignment: Qt.AlignVCenter

                text: {
                    const length = Player.length
                    return Player.time.formatHMS(length.isSubSecond() ? VLCTick.SubSecondFormattedAsMS : 0)
                }
                color: theme.fg.primary
                font: timeTextMetrics.font
                horizontalAlignment: Text.AlignHCenter

                // TODO: Do not use `Binding` when minimum Qt is 6.12:
                Binding {
                    target: mediaTime
                    property: "mutabilityGroup"
                    when: (mediaTime.mutabilityGroup !== undefined)
                    value: (Player.playingState === Player.PLAYING_STATE_PLAYING) ? Item.ModerateMutabilityGroup
                                                                                  : Item.StaticMutabilityGroup
                }

                anchors.left: (parent === pseudoRow) ? parent.left : undefined
                anchors.verticalCenter: (parent === pseudoRow) ? parent.verticalCenter : undefined
            },
            RowLayout {
                id: mediaRemainingTimeRow

                Layout.alignment: Qt.AlignVCenter
                spacing: VLCStyle.dp(2, VLCStyle.scale)
                visible: root._singleRowMode || root.showRemainingTime

                anchors.right: (parent === pseudoRow) ? parent.right : undefined
                anchors.verticalCenter: (parent === pseudoRow) ? parent.verticalCenter : undefined

                T.Label {
                    id: mediaRemainingTime

                    Layout.preferredWidth: (root._singleRowMode || textPosition === ControlBar.TimeTextPosition.LeftRightSlider)
                                           ? timeTextMetrics.width : -1

                    readonly property bool showRemainingTime: (MainCtx.showRemainingTime && Player.remainingTime.valid())

                    text: showRemainingTime
                          ? "-" + Player.remainingTime.formatHMS()
                          : Player.length.formatHMS()
                    color: mediaTime.color
                    font: timeTextMetrics.font
                    horizontalAlignment: Text.AlignHCenter

                    // TODO: Do not use `Binding` when minimum Qt is 6.12:
                    Binding {
                        target: mediaRemainingTime
                        property: "mutabilityGroup"
                        when: (mediaRemainingTime.mutabilityGroup !== undefined)
                        value: ((Player.playingState === Player.PLAYING_STATE_PLAYING) &&
                                mediaRemainingTime.showRemainingTime) ? Item.ModerateMutabilityGroup
                                                                      : Item.StaticMutabilityGroup
                    }

                    TapHandler {
                        onTapped: (eventPoint, button) => {
                            MainCtx.showRemainingTime = !MainCtx.showRemainingTime
                        }
                    }

                    HoverHandler {
                        id: mediaRemainingTimeHover
                    }

                    Widgets.ToolTipExt {
                        visible: mediaRemainingTimeHover.hovered && MainCtx.showRemainingTime && Player.rate !== 1
                        delay: VLCStyle.delayToolTipAppear
                        text: {
                            if (!visible)
                                return ""

                            const playbackSpeed = Math.abs(Player.rate)
                            const adjustedRemainingTime = Player.remainingTime.scale(1 / playbackSpeed)
                                ? Player.remainingTime.scale(1 / playbackSpeed)
                                : Player.remainingTime

                            return qsTr("%1 (%2x)")
                                .arg(adjustedRemainingTime.formatHMS())
                                .arg(+Player.rate.toFixed(2))
                        }

                        x: (parent.width - width) / 2
                    }
                }

                // Asterisk indicator shown beside duration when subtitle sync was manually nudged (matching 09_subtitle_timeline_nudge.png)
                T.Label {
                    visible: Redesign.subTimingModified
                    text: "*"
                    color: theme.accent
                    font.pixelSize: VLCStyle.fontSize_normal
                    font.weight: Font.Bold
                    TapHandler {
                        onTapped: {
                            Player.subtitleDelayMS = 0
                            Redesign.markSubtitleTimingModified(false)
                        }
                    }
                    T.ToolTip.visible: subModHover.hovered
                    T.ToolTip.delay: VLCStyle.delayToolTipAppear
                    T.ToolTip.text: qsTr("Subtitle timing modified (%1 ms). Click to reset.").arg(Player.subtitleDelayMS)
                    HoverHandler { id: subModHover }
                }
            },
            RowLayout {
                id: seekCluster

                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: VLCStyle.dp(4, VLCStyle.scale)

                readonly property bool showNudgeButtons: root._singleRowMode
                                                         && trackPositionSlider.hasSubtitlesSelected
                                                         && (nudgeHover.hovered || Redesign.subTimingModified)

                HoverHandler { id: nudgeHover }

                component NudgeMicroButton : T.Button {
                    property string labelText: ""
                    property string tipText: ""
                    visible: seekCluster.showNudgeButtons
                    implicitWidth: visible ? VLCStyle.dp(20, VLCStyle.scale) : 0
                    implicitHeight: VLCStyle.dp(22, VLCStyle.scale)
                    padding: 0
                    hoverEnabled: true
                    T.ToolTip.visible: hovered && tipText !== ""
                    T.ToolTip.delay: VLCStyle.delayToolTipAppear
                    T.ToolTip.text: tipText

                    contentItem: T.Label {
                        text: parent.labelText
                        color: parent.hovered ? theme.fg.primary : theme.fg.secondary
                        font.pixelSize: VLCStyle.fontSize_small
                        font.weight: Font.Bold
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }

                    background: Rectangle {
                        radius: VLCStyle.dp(4, VLCStyle.scale)
                        color: parent.hovered
                               ? (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.1))
                               : (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.05))
                    }
                }

                NudgeMicroButton {
                    labelText: "<"
                    tipText: qsTr("Previous subtitle cue")
                    visible: seekCluster.showNudgeButtons && trackPositionSlider.subtitleCues.length > 0
                    onClicked: trackPositionSlider.jumpToPrevSubtitle()
                }

                NudgeMicroButton {
                    labelText: "-"
                    tipText: qsTr("Delay subtitles -50 ms")
                    onClicked: {
                        Player.subtitleDelayMS = Player.subtitleDelayMS - 50
                        Redesign.markSubtitleTimingModified(Player.subtitleDelayMS !== 0)
                    }
                }

                SliderBar {
                    id: trackPositionSlider

                    barHeight: root.sliderHeight

                    Accessible.role: Accessible.Slider
                    Accessible.name: qsTr("Progress")
                    AccessibleCompat.id: "progressSlider"

                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    enabled: Player.playingState === Player.PLAYING_STATE_PLAYING || Player.playingState === Player.PLAYING_STATE_PAUSED

                    Navigation.parentItem: root
                    Navigation.downItem: playerControlLayout

                    activeFocusOnTab: true

                    focus: true

                    Keys.onPressed: (event) => {
                        Navigation.defaultKeyAction(event)
                    }
                }

                NudgeMicroButton {
                    labelText: "+"
                    tipText: qsTr("Advance subtitles +50 ms")
                    onClicked: {
                        Player.subtitleDelayMS = Player.subtitleDelayMS + 50
                        Redesign.markSubtitleTimingModified(Player.subtitleDelayMS !== 0)
                    }
                }

                NudgeMicroButton {
                    labelText: ">"
                    tipText: qsTr("Next subtitle cue")
                    visible: seekCluster.showNudgeButtons && trackPositionSlider.subtitleCues.length > 0
                    onClicked: trackPositionSlider.jumpToNextSubtitle()
                }
            },
            Loader {
                id: bookmarksLoader

                parent: root
                active: MainCtx.mediaLibraryAvailable
                source: "qrc:///qt/qml/VLC/MediaLibrary/Bookmarks.qml"

                x: trackPositionSlider.mapToItem(root, 0, 0).x
                y: trackPositionSlider.mapToItem(root, 0, trackPositionSlider.height).y + VLCStyle.margin_xxsmall
                width: trackPositionSlider.width

                onLoaded: {
                   item.barHeight = Qt.binding(function() { return bookmarksHeight })
                   item.controlBarHovered = Qt.binding(function() { return root.hovered })
                   item.yShift = Qt.binding(function() { return trackPositionSlider.height + VLCStyle.margin_xxsmall })
                }
            }
        ]

        // Unified single-row redesigned layout (matching 03_video_player_overview.png & 07_bottom_bar_seekbar.png)
        RowLayout {
            id: singleRowContainer

            visible: root._singleRowMode
            Layout.fillWidth: true
            Layout.leftMargin: VLCStyle.dp(14, VLCStyle.scale)
            Layout.rightMargin: VLCStyle.dp(14, VLCStyle.scale)
            Layout.topMargin: VLCStyle.dp(6, VLCStyle.scale)
            Layout.bottomMargin: VLCStyle.dp(2, VLCStyle.scale)
            implicitHeight: Math.max(VLCStyle.dp(46, VLCStyle.scale), singleLeftRow.implicitHeight, singleRightRow.implicitHeight)
            spacing: VLCStyle.dp(10, VLCStyle.scale)

            RowLayout {
                id: singleLeftRow
                spacing: VLCStyle.dp(6, VLCStyle.scale)
                Layout.alignment: Qt.AlignVCenter
                Layout.fillHeight: true

                ControlRepeater {
                    id: singleLeftRepeater
                    model: ControlListFilter {
                        sourceModel: playerControlLayout.model ? playerControlLayout.model.left : null
                        player: Player
                        ctx: MainCtx
                    }

                    availableHeight: singleRowContainer.height
                    Navigation.parentItem: root
                    Component.onCompleted: {
                        requestLockUnlockAutoHide.connect(root.requestLockUnlockAutoHide)
                        menuOpened.connect(root.applyMenu)
                        root.forceUnlock.connect(singleLeftRepeater.forceUnlock)
                    }
                }
            }

            RowLayout {
                id: singleMiddleSlot
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: VLCStyle.dp(10, VLCStyle.scale)

                children: root._singleRowMode ? [mediaTime, seekCluster, mediaRemainingTimeRow] : []
            }

            RowLayout {
                id: singleRightRow
                spacing: VLCStyle.dp(4, VLCStyle.scale)
                Layout.alignment: Qt.AlignVCenter
                Layout.fillHeight: true

                ControlRepeater {
                    id: singleRightRepeater
                    model: ControlListFilter {
                        sourceModel: playerControlLayout.model ? playerControlLayout.model.right : null
                        player: Player
                        ctx: MainCtx
                    }

                    availableHeight: singleRowContainer.height
                    Navigation.parentItem: root
                    Component.onCompleted: {
                        requestLockUnlockAutoHide.connect(root.requestLockUnlockAutoHide)
                        menuOpened.connect(root.applyMenu)
                        root.forceUnlock.connect(singleRightRepeater.forceUnlock)
                    }
                }
            }
        }

        Item {
            // BUG: RowLayout can not be used here
            // because of a Qt bug. (Height is
            // incorrectly determined. Could be
            // about nested layouting).

            id: pseudoRow
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.leftMargin: VLCStyle.margin_normal
            Layout.rightMargin: VLCStyle.margin_normal

            implicitHeight: visible ? Math.max(mediaTime.implicitHeight, mediaRemainingTimeRow.implicitHeight) : 0

            visible: !root._singleRowMode && children.length > 0

            children: {
                if (root._singleRowMode)
                    return []
                switch (textPosition) {
                case ControlBar.TimeTextPosition.AboveSlider:
                    return [mediaTime, mediaRemainingTimeRow]
                case ControlBar.TimeTextPosition.Hide:
                case ControlBar.TimeTextPosition.LeftRightSlider:
                default:
                    return []
                }
            }
        }

        RowLayout {
            id: row2

            children: {
                if (root._singleRowMode)
                    return []
                switch (textPosition) {
                case ControlBar.TimeTextPosition.Hide:
                case ControlBar.TimeTextPosition.AboveSlider:
                    return [seekCluster]
                case ControlBar.TimeTextPosition.LeftRightSlider:
                    return [mediaTime, seekCluster, mediaRemainingTimeRow]
                default:
                    return []
                }
            }

            visible: !root._singleRowMode && children.length > 0

            spacing: VLCStyle.margin_xsmall

            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.leftMargin: (textPosition === ControlBar.TimeTextPosition.LeftRightSlider) ? VLCStyle.margin_xsmall
                                                                                              : 0

            Layout.rightMargin: Layout.leftMargin
        }

        PlayerControlLayout {
            id: playerControlLayout

            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: VLCStyle.margin_large
            Layout.rightMargin: VLCStyle.margin_large

            identifier: root.identifier

            implicitHeight: MainCtx.pinVideoControls ? VLCStyle.controlLayoutHeightPinned
                                                     : VLCStyle.controlLayoutHeight

            visible: !root._singleRowMode && (!model?.empty ?? false)

            Navigation.upItem: trackPositionSlider.enabled ? trackPositionSlider : root.Navigation.upItem

            onRequestLockUnlockAutoHide: (lock) => root.requestLockUnlockAutoHide(lock)

            onMenuOpened: (menu) => root.applyMenu(menu)

            Component.onCompleted: {
                root.forceUnlock.connect(playerControlLayout.forceUnlock)
            }
        }
    }
}
