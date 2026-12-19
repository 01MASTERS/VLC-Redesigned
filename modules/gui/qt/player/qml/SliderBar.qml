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

import VLC.Player
import VLC.Widgets as Widgets
import VLC.Style
import VLC.Util
import VLC.MainInterface

T.ProgressBar {
    id: control

    readonly property real _hoveredScalingFactor: 1.18
    property int barHeight: VLCStyle.seekbar_height
    readonly property real _scaledBarHeight: control.barHeight * _hoveredScalingFactor
    readonly property real _scaledY: (-control.barHeight / 2) * (control._hoveredScalingFactor - 1)

    property bool _isSeekPointsShown: true
    readonly property int _seekPointsDistance: VLCStyle.dp(2, VLCStyle.scale)
    readonly property int _seekPointsRadius: VLCStyle.seekbar_radius
    readonly property real _scaledSeekPointsRadius: VLCStyle.seekbar_radius

    property bool _currentChapterHovered: false
    property real _tooltipPosition: (hoverHandler.hovered
                                     ? Helpers.clamp(hoverHandler.point.position.x / Math.max(1, control.width), 0, 1)
                                     : (Widgets.PointingToolTipAttached.instance?.pos.x ?? 0.0) / Math.max(1, width))

    property color backgroundColor: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.16)
    property real touchHandlerMargin: VLCStyle.touchHandlerMargin

    property var subtitleCues: []
    property var waveformBars: []
    readonly property bool hasSubtitlesSelected: {
        const tracks = Player.subtitleTracks
        if (!tracks || tracks.count === 0)
            return false
        for (let i = 0; i < tracks.count; ++i) {
            const idx = tracks.index(i, 0)
            if (tracks.data(idx, Qt.CheckStateRole) === Qt.Checked)
                return true
        }
        return false
    }
    readonly property bool waveformMode: !Player.hasVideoOutput && Player.isStarted && Redesign.waveformEnabled && waveformBars.length > 0

    function refreshRedesignOverlays() {
        const mrl = Player.url ? Player.url.toString() : ""
        if (!Player.isStarted || mrl === "") {
            subtitleCues = []
            waveformBars = []
            return
        }
        if (Redesign.subTimelineEnabled && hasSubtitlesSelected && Player.length.valid()) {
            subtitleCues = Redesign.getSubtitleCuesForMedia(mrl, Player.length.toSeconds() * 1000.0)
        } else {
            subtitleCues = []
        }
        if (!Player.hasVideoOutput && Redesign.waveformEnabled) {
            waveformBars = Redesign.getWaveformBars(mrl, 96)
        } else {
            waveformBars = []
        }
    }

    function jumpToPrevSubtitle() {
        if (!subtitleCues || subtitleCues.length === 0)
            return
        const cur = Player.position
        for (let i = subtitleCues.length - 1; i >= 0; --i) {
            if (subtitleCues[i].start < cur - 0.002) {
                Player.position = subtitleCues[i].start
                return
            }
        }
    }

    function jumpToNextSubtitle() {
        if (!subtitleCues || subtitleCues.length === 0)
            return
        const cur = Player.position
        for (let i = 0; i < subtitleCues.length; ++i) {
            if (subtitleCues[i].start > cur + 0.002) {
                Player.position = subtitleCues[i].start
                return
            }
        }
    }

    Keys.onRightPressed: Player.jumpFwd()
    Keys.onLeftPressed: Player.jumpBwd()

    Accessible.onIncreaseAction: Player.jumpFwd()
    Accessible.onDecreaseAction: Player.jumpBwd()

    function showChapterMarks() {
        _isSeekPointsShown = true
        seekpointTimer.restart()
    }

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Slider

        enabled: control.enabled
        focused: control.visualFocus
        hovered: hoverHandler.hovered
    }

    Timer {
        id: seekpointTimer
        running: Player.hasChapters && !hoverHandler.hovered && _isSeekPointsShown
        interval: 3000
        onTriggered: control._isSeekPointsShown = false
    }

    Connections {
        target: Player
        function onInputChanged() { Qt.callLater(control.refreshRedesignOverlays) }
        function onLengthChanged() { Qt.callLater(control.refreshRedesignOverlays) }
        function onHasVideoOutputChanged() { Qt.callLater(control.refreshRedesignOverlays) }
    }

    Connections {
        target: Player.subtitleTracks
        function onDataChanged() { Qt.callLater(control.refreshRedesignOverlays) }
        function onRowsInserted() { Qt.callLater(control.refreshRedesignOverlays) }
        function onModelReset() { Qt.callLater(control.refreshRedesignOverlays) }
    }

    Connections {
        target: Redesign
        function onUiPrefsChanged() { Qt.callLater(control.refreshRedesignOverlays) }
        function onPresetsChanged() { Qt.callLater(control.refreshRedesignOverlays) }
        function onWaveformReady(mediaMrl, bars) {
            const curMrl = Player.url ? Player.url.toString() : ""
            if (!Player.hasVideoOutput && Redesign.waveformEnabled && mediaMrl === curMrl)
                control.waveformBars = bars
        }
    }

    Widgets.PointingToolTipAttached.visible: !previewCard.visible && (hoverHandler.hovered || control.visualFocus || dragHandler.active)

    Widgets.PointingToolTipAttached.text: {
        if (!Widgets.PointingToolTipAttached.instance?.visible)
            return ""

        let _text

        const length = Player.length
        if (hoverHandler.hovered)
            _text = length.scale(Widgets.PointingToolTipAttached.instance.pos.x / control.width)
        else
            _text = Player.time

        _text = _text.formatHMS(length.isSubSecond() ? VLCTick.SubSecondFormattedAsMS : 0)

        if (Player.hasChapters)
            _text += " - " + Player.chapters.getNameAtPosition(control._tooltipPosition)

        return _text
    }

    Widgets.PointingToolTipAttached.pos: Qt.point(hoverHandler.hovered ? Helpers.clamp(hoverHandler.point.position.x, 0, control.availableWidth)
                                                                       : (control.visualPosition * control.width), 0)

    FSM {
        id: fsm
        signal playerUpdatePosition(real position)
        signal pressControl(real position, bool forcePrecise)
        signal releaseControl(real position, bool forcePrecise)
        signal moveControl(real position, bool forcePrecise)
        signal inputChanged()

        //each signal is associated to a key, when a signal is received,
        //transitions of active state for the given key are evaluated
        signalMap: ({
            "playerUpdatePosition": fsm.playerUpdatePosition,
            "pressControl": fsm.pressControl,
            "releaseControl": fsm.releaseControl,
            "moveControl": fsm.moveControl,
            "inputChanged": fsm.inputChanged
        })

        initialState: fsmReleased

        function _setPositionFromValue(position) {
            control.value = position
        }

        function _seekToPosition(position, threshold, forcePrecise) {
            position = Helpers.clamp(position, 0., 1.)
            control.value = position
            if (!forcePrecise) {
                const chapter = Player.chapters.getClosestChapterFromPos(position, threshold)
                if (chapter !== -1) {
                    Player.chapters.selectChapter(chapter)
                    return
                }
            }
            Player.position = position
        }

        FSMState {
            id: fsmReleased

            transitions: ({
                "playerUpdatePosition": {
                    action: (position) => {
                        control.value = position
                    }
                },
                "pressControl": {
                    action: (position, forcePrecise) => {
                        control.forceActiveFocus()
                        fsm._seekToPosition(position, VLCStyle.dp(4, VLCStyle.scale) / control.width, forcePrecise)
                    },
                    target: fsmHeld
                }
            })
        }

        FSMState  {
            id: fsmHeld

            transitions: ({
                "moveControl": {
                    action: (position, forcePrecise) => {
                        fsm._seekToPosition(position, VLCStyle.dp(2, VLCStyle.scale) / control.width, forcePrecise)
                    }
                },
                "releaseControl": {
                    target: fsmReleased
                },
                "inputChanged": {
                    target: fsmHeldWrongInput
                }
            })
        }

        FSMState  {
            id: fsmHeldWrongInput

            function enter() {
                fsm._setPositionFromValue(Player.position)
            }

            transitions: ({
                "playerUpdatePosition": {
                    action: fsm._setPositionFromValue
                },
                "releaseControl": {
                    target: fsmReleased
                }
            })
        }
    }

    Connections {
        target: Player
        function onPositionChanged() {  fsm.playerUpdatePosition(Player.position) }
        function onInputChanged() {  fsm.inputChanged() }
    }

    Component.onCompleted: {
        value = Player.position
        Qt.callLater(refreshRedesignOverlays)
    }

    implicitHeight: control.barHeight
    height: implicitHeight

    padding: 0

    //we use our own HoverHandler
    hoverEnabled: false

    HoverHandler {
        id: hoverHandler

        onHoveredChanged: () => {
            if (hovered) {
                if (Player.hasChapters)
                    control._isSeekPointsShown = true
                if (Player.hasVideoOutput && Player.length.valid() && control.width > 0)
                    Redesign.requestSeekThumbnail(Helpers.clamp(point.position.x / control.width, 0, 1))
            } else {
                if (Player.hasChapters)
                    seekpointTimer.restart()
            }
        }

        onPointChanged: {
            if (hovered && Player.hasVideoOutput && Player.length.valid() && control.width > 0)
                Redesign.requestSeekThumbnail(Helpers.clamp(point.position.x / control.width, 0, 1))
        }
    }

    contentItem: Item {
        implicitHeight: control.implicitHeight
        implicitWidth: control.implicitWidth

        //placing the TapHandler directly in the Control doesn't work with 6.2
        TapHandler {
            acceptedButtons: Qt.LeftButton

            gesturePolicy: TapHandler.WithinBounds

            // Make it easier to tap with touch screen:
            margin: MainCtx.usingTouch ? control.touchHandlerMargin : 0.0

            onPressedChanged: {
                if (pressed) {
                    fsm.pressControl(point.position.x / control.width, point.modifiers === Qt.ShiftModifier)
                } else {
                    // NOTE: Point is still valid at this point.
                    fsm.releaseControl(point.position.x / control.width, point.modifiers === Qt.ShiftModifier)
                }
            }
        }

        DragHandler {
            id: dragHandler
            acceptedButtons: Qt.LeftButton

            // Make it easier to drag with touch screen:
            margin: MainCtx.usingTouch ? control.touchHandlerMargin : 0

            target: null
            dragThreshold: 0
            grabPermissions: PointerHandler.CanTakeOverFromAnything

            property bool filterEvents: false

            function moveControl() {
                fsm.moveControl(dragHandler.centroid.position.x / control.width,
                                dragHandler.centroid.modifiers === Qt.ShiftModifier)
            }

            onActiveChanged: {
                if (active) {
                    filterEvents = false
                    fsm.pressControl(centroid.position.x / control.width, centroid.modifiers === Qt.ShiftModifier)
                } else {
                    fsm.releaseControl( centroid.position.x / control.width, centroid.modifiers === Qt.ShiftModifier)
                }
            }

            xAxis.onActiveValueChanged: {
                if (filterEvents) {
                    Qt.callLater(dragHandler.moveControl)
                } else {
                    dragHandler.moveControl()
                    filterEvents = true
                }
            }
        }

        WheelHandler {
            orientation: Qt.Vertical | Qt.Horizontal

            acceptedDevices: PointerDevice.AllDevices

            onWheel: (wheel) => {
                wheelToVLC.qmlWheelEvent(wheel)
                wheel.accepted = true
            }
        }

        WheelToVLCConverter {
            id: wheelToVLC

            function handleVertical(steps: int) {
                if (steps > 0)
                    Player.jumpFwd()
                else
                    Player.jumpBwd()
            }

            function handleHorizontal(steps: int) {
                if (steps > 0)
                    Player.jumpBwd()
                else
                    Player.jumpFwd()
            }

            Component.onCompleted: {
                wheelUpDown.connect(wheelToVLC, wheelToVLC.handleVertical)
                wheelLeftRight.connect(wheelToVLC, wheelToVLC.handleHorizontal)
            }
        }
    }

    background: Item {
        width: control.availableWidth
        implicitHeight: control.implicitHeight
        height: implicitHeight

        Rectangle {
            id: sliderRect
            visible: !Player.hasChapters && !control.waveformMode
            color: control.backgroundColor
            anchors.fill: parent
            radius: Math.min(VLCStyle.seekbar_radius, height / 2)
        }

        // Interactive Audio Waveform Bars (matching 29_music_player_waveform.png)
        Item {
            id: waveformLayer
            visible: control.waveformMode
            anchors.fill: parent

            Row {
                anchors.fill: parent
                spacing: Math.max(1, (width - count * barW) / Math.max(1, count - 1))
                property int count: control.waveformBars.length
                property real barW: Math.max(2, Math.floor((width - Math.max(0, count - 1)) / Math.max(1, count)))

                Repeater {
                    model: control.waveformBars
                    Item {
                        required property var modelData
                        required property int index
                        width: parent.barW
                        height: waveformLayer.height

                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.max(2, parent.width - 1)
                            height: Math.max(VLCStyle.dp(3, VLCStyle.scale), Number(modelData) * waveformLayer.height * 1.45)
                            radius: width / 2
                            color: ((index + 0.5) / Math.max(1, control.waveformBars.length) <= control.visualPosition)
                                   ? theme.accent
                                   : control.backgroundColor
                        }
                    }
                }
            }
        }

        Repeater {
            id: seekpointsRptr

            anchors.left: parent.left
            anchors.right: parent.right
            height: control.barHeight
            visible: Player.hasChapters && !control.waveformMode

            model: Player.chapters
            Item {
                Rectangle {
                    id: seekpointsRect
                    readonly property real startPosition: model.startPosition ??  0.0
                    readonly property real endPosition: model.endPosition ?? 1.0

                    readonly property int _currentChapter: {
                        if (control.visualPosition < seekpointsRect.startPosition)
                            return 1
                        else if (control.visualPosition > seekpointsRect.endPosition)
                            return -1
                        return 0
                    }
                    on_CurrentChapterChanged: {
                        if(_hovered)
                            control._currentChapterHovered = _currentChapter === 0
                    }

                    readonly property bool _hovered: hoverHandler.hovered &&
                                            (hoverHandler.point.position.x > x && hoverHandler.point.position.x < x+width)

                    color: _currentChapter < 0 ? theme.accent : control.backgroundColor
                    width: sliderRect.width * seekpointsRect.endPosition - x - control._seekPointsDistance
                    x: sliderRect.width * seekpointsRect.startPosition

                    Rectangle {
                        id: progressRepRect
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        radius: parent.radius

                        width: sliderRect.width * control.visualPosition - parent.x - control._seekPointsDistance
                        visible: parent._currentChapter === 0
                        color: theme.accent

                        // We use dynamic mutability group because time interpolation
                        // may induce rapid change:
                        // TODO: Do not use `Binding` when minimum Qt is 6.12:
                        Binding {
                            target: progressRepRect
                            property: "mutabilityGroup"
                            when: (progressRepRect.mutabilityGroup !== undefined)
                            value: (Player.playingState === Player.PLAYING_STATE_PLAYING) ? Item.DynamicMutabilityGroup
                                                                                          : Item.StaticMutabilityGroup
                        }
                    }
                }

                transitions: [
                    Transition {
                        to: "*"
                        SequentialAnimation{
                            PropertyAction { targets: control; property: "_currentChapterHovered" }
                            NumberAnimation {
                                targets: [seekpointsRect, progressRepRect]; properties: "height, y, radius"
                                duration: VLCStyle.duration_short; easing.type: Easing.InSine
                            }
                        }
                    }
                ]

                states:[
                    State {
                        name: "visible"
                        PropertyChanges {
                            control._currentChapterHovered: seekpointsRect._currentChapter === 0 ? false : control._currentChapterHovered

                            seekpointsRect.height: control.barHeight
                            seekpointsRect.y: 0
                            seekpointsRect.radius: control._seekPointsRadius
                        }
                    },
                    State {
                        name: "visibleLarge"
                        PropertyChanges {
                            control._currentChapterHovered: seekpointsRect._currentChapter === 0 ? true : control._currentChapterHovered

                            seekpointsRect.height: control._scaledBarHeight
                            seekpointsRect.y: control._scaledY
                            seekpointsRect.radius: control._scaledSeekPointsRadius
                        }
                    }
                ]

                state: (seekpointsRect._hovered || (seekpointsRect._currentChapter === 0 && fsm._state === fsm.fsmHeld))
                       ? "visibleLarge"
                       : "visible"
            }
        }

        Rectangle {
            id: progressRect
            width: control.visualPosition * parent.width
            visible: !Player.hasChapters && !control.waveformMode
            color: theme.accent
            height: control.barHeight
            radius: Math.min(VLCStyle.seekbar_radius, height / 2)

            // We use dynamic mutability group because time interpolation
            // may induce rapid change:
            // TODO: Do not use `Binding` when minimum Qt is 6.12:
            Binding {
                target: progressRect
                property: "mutabilityGroup"
                when: (progressRect.mutabilityGroup !== undefined)
                value: (Player.playingState === Player.PLAYING_STATE_PLAYING) ? Item.DynamicMutabilityGroup
                                                                              : Item.StaticMutabilityGroup
            }
        }

        // Subtitle Cue Timeline Overlay Intervals (matching 09_subtitle_timeline_nudge.png)
        Item {
            id: subtitleTimelineLayer
            visible: !control.waveformMode && Redesign.subTimelineEnabled && control.subtitleCues.length > 0
            anchors.fill: parent
            z: 2

            Repeater {
                model: control.subtitleCues
                Rectangle {
                    required property var modelData
                    x: Number(modelData.start) * subtitleTimelineLayer.width
                    y: VLCStyle.dp(2, VLCStyle.scale)
                    width: Math.max(2, (Number(modelData.end) - Number(modelData.start)) * subtitleTimelineLayer.width)
                    height: Math.max(2, subtitleTimelineLayer.height - VLCStyle.dp(4, VLCStyle.scale))
                    radius: height / 2
                    color: (Number(modelData.start) <= control.visualPosition)
                           ? Qt.rgba(1, 1, 1, 0.55)
                           : Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.45)
                }
            }
        }

        Rectangle {
            id: bufferRect
            property int bufferAnimWidth: VLCStyle.dp(100, VLCStyle.scale)
            property int bufferAnimPosition: 0
            property int bufferFrames: 1000
            property alias animateLoading: loadingAnim.running
            property bool display: false
            property bool buffering: Player.buffering > 0 && Player.buffering < 1

            height: control.barHeight
            opacity: 0.4
            color: theme.fg.neutral //FIXME buffer color ?
            radius: control.barHeight

            // TODO: Do not use `Binding` when minimum Qt is 6.12:
            Binding {
                target: bufferRect
                property: "mutabilityGroup"
                when: bufferRect.mutabilityGroup !== undefined
                value: bufferRect.buffering ? Item.DynamicMutabilityGroup
                                            : Item.StaticMutabilityGroup
            }

            Timer {
                id: bufferingTimer
                interval: VLCStyle.duration_humanMoment
                repeat: false
                running: false
                onTriggered: {
                    bufferRect.display = true
                }
            }

            onBufferingChanged: {
                if(buffering)
                {
                    bufferingTimer.start()
                }
                else
                {
                    bufferingTimer.stop()
                    bufferRect.display = false
                }
            }

            states: [
                State {
                    name: "hidden"
                    when: !control.visible
                    PropertyChanges {
                        bufferRect.width: bufferRect.bufferAnimWidth
                        bufferRect.visible: false
                        bufferRect.x: 0
                        bufferRect.animateLoading: false
                    }
                },
                State {
                    name: "buffering not started"
                    when: control.visible && Player.buffering === 0 && Player.isStarted
                    PropertyChanges {
                        bufferRect.width: bufferRect.bufferAnimWidth
                        bufferRect.visible: true
                        bufferRect.x: (bufferRect.bufferAnimPosition / bufferRect.bufferFrames) * (bufferRect.parent.width - bufferRect.bufferAnimWidth)
                        bufferRect.animateLoading: true
                    }
                },
                State {
                    name: "time to start playing known"
                    when: control.visible && bufferRect.display
                    PropertyChanges {
                        bufferRect.width: Player.buffering * bufferRect.parent.width
                        bufferRect.visible: true
                        bufferRect.x: 0
                        bufferRect.animateLoading: false
                    }
                },
                State {
                    name: "playing from buffer"
                    when: control.visible && bufferRect.buffering && !bufferRect.display
                    PropertyChanges {
                        bufferRect.width: Player.buffering * bufferRect.parent.width
                        bufferRect.visible: false
                        bufferRect.x: 0
                        bufferRect.animateLoading: false
                    }
                }
            ]

            SequentialAnimation on bufferAnimPosition {
                id: loadingAnim
                running: bufferRect.animateLoading
                loops: Animation.Infinite
                PropertyAnimation {
                    from: 0.0
                    to: bufferRect.bufferFrames
                    duration: VLCStyle.durationSliderBouncing
                    easing.type: "OutBounce"
                }
                PauseAnimation {
                    duration: VLCStyle.duration_veryLong
                }
                PropertyAnimation {
                    from: bufferRect.bufferFrames
                    to: 0.0
                    duration: VLCStyle.durationSliderBouncing
                    easing.type: "OutBounce"
                }
                PauseAnimation {
                    duration: VLCStyle.duration_veryLong
                }
            }
        }
    }

    Rectangle {
        id: sliderHandle

        property int _width: VLCStyle.dp(4, VLCStyle.scale)
        property int _height: control.barHeight + VLCStyle.dp(8, VLCStyle.scale)

        x: Helpers.clamp((control.visualPosition * control.availableWidth) - width / 2, 0, Math.max(0, control.availableWidth - width))
        y: (control.barHeight - height) / 2

        implicitWidth: sliderHandle._width
        implicitHeight: sliderHandle._height
        radius: width / 2
        color: "#FFFFFF"
        border.width: 1
        border.color: Qt.rgba(0, 0, 0, 0.35)

        // We use dynamic mutability group because time interpolation
        // may induce rapid change:
        // TODO: Do not use `Binding` when minimum Qt is 6.12:
        Binding {
            target: sliderHandle
            property: "mutabilityGroup"
            when: (sliderHandle.mutabilityGroup !== undefined)
            value: (Player.playingState === Player.PLAYING_STATE_PLAYING) ? Item.DynamicMutabilityGroup
                                                                          : Item.StaticMutabilityGroup
        }

        transitions: [
            Transition {
                to: "hidden"
                SequentialAnimation {
                    NumberAnimation {
                        target: sliderHandle; properties: "implicitHeight"
                        to: control.barHeight * 0.75
                        duration: VLCStyle.duration_short; easing.type: Easing.OutSine
                    }
                    PropertyAction { target: sliderHandle; property: "visible"; value: false; }
                }
            },
            Transition {
                to: "visible"
                SequentialAnimation {
                    PropertyAction { target: sliderHandle; property: "visible"; value: true; }
                    NumberAnimation {
                        target: sliderHandle; properties: "implicitHeight"
                        to: sliderHandle._height
                        duration: VLCStyle.duration_short; easing.type: Easing.InSine
                    }
                }
            },
            Transition {
                to: "visibleLarge"
                SequentialAnimation {
                    PropertyAction { target: sliderHandle; property: "visible"; value: true; }
                    NumberAnimation {
                        target: sliderHandle; properties: "implicitHeight"
                        to: sliderHandle._height + VLCStyle.dp(4, VLCStyle.scale)
                        duration: VLCStyle.duration_short; easing.type: Easing.InSine
                    }
                }
            }
        ]

        state: (hoverHandler.hovered || control.visualFocus || dragHandler.active)
               ? ((control._currentChapterHovered || (Player.hasChapters && fsm._state === fsm.fsmHeld)) ? "visibleLarge" : "visible")
               : "hidden"
    }

    // Hover Frame Preview Card (matching 08_seek_preview_card.png)
    Rectangle {
        id: previewCard

        readonly property bool _showPreview: hoverHandler.hovered && Player.isStarted && Player.hasVideoOutput && Player.length.valid()
        visible: _showPreview
        z: 120

        width: VLCStyle.dp(176, VLCStyle.scale)
        height: VLCStyle.dp(124, VLCStyle.scale)
        x: Helpers.clamp(hoverHandler.point.position.x - width / 2,
                         0,
                         Math.max(0, control.availableWidth - width))
        y: -height - VLCStyle.dp(10, VLCStyle.scale)

        radius: VLCStyle.card_radius
        color: theme.palette.isDark ? "#121214" : "#F4F4F6"
        border.width: 1
        border.color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.14)

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: VLCStyle.dp(4, VLCStyle.scale)
            spacing: VLCStyle.dp(4, VLCStyle.scale)

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: VLCStyle.dp(5, VLCStyle.scale)
                color: "#09090B"
                clip: true

                Image {
                    id: thumbImg
                    anchors.fill: parent
                    source: Redesign.seekThumbnailUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    smooth: true
                }

                Widgets.IconLabel {
                    anchors.centerIn: parent
                    visible: thumbImg.status !== Image.Ready
                    text: VLCIcons.play
                    font.pixelSize: VLCStyle.dp(20, VLCStyle.scale)
                    color: Qt.rgba(1, 1, 1, 0.35)
                }
            }

            T.Label {
                Layout.fillWidth: true
                Layout.bottomMargin: VLCStyle.dp(2, VLCStyle.scale)
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                color: theme.fg.primary
                font.pixelSize: VLCStyle.fontSize_small
                font.weight: Font.DemiBold
                text: {
                    if (!previewCard.visible)
                        return ""
                    const len = Player.length
                    let ts = len.scale(control._tooltipPosition).formatHMS(len.isSubSecond() ? VLCTick.SubSecondFormattedAsMS : 0)
                    if (Player.hasChapters) {
                        const ch = Player.chapters.getNameAtPosition(control._tooltipPosition)
                        if (ch !== "")
                            ts += " · " + ch
                    }
                    return ts
                }
            }
        }
    }
}
