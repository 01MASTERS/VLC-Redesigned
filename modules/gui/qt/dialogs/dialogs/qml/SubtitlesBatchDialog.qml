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
import VLC.Util

T.Popup {
    id: root

    modal: true
    dim: true
    focus: true
    closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutside

    width: Math.min(parent ? parent.width * 0.86 : 900, VLCStyle.dp(880, VLCStyle.scale))
    height: Math.min(parent ? parent.height * 0.86 : 620, VLCStyle.dp(600, VLCStyle.scale))
    anchors.centerIn: parent
    padding: 0

    property int targetScope: 0 // 0=This File, 1=This Folder, 2=This Playlist
    property int sourceMode: 0  // 0=From Computer, 1=OpenSubtitles, 2=From Link...
    property string folderPath: ""
    property var batchPairs: []
    property var onlineResults: []
    property string onlineStatus: ""
    property bool onlineBusy: false
    property string customSubLink: ""

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Window
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut
        enabled: root.visible
        onActivated: root.close()
    }

    function openWithScope(scopeIdx) {
        targetScope = scopeIdx
        const currentMrl = Player.url ? Player.url.toString() : ""
        folderPath = Redesign.parentFolderPath(currentMrl)
        if (folderPath === "")
            folderPath = Redesign.defaultVideosFolder()
        refreshBatchPairs()
        const guess = Player.title || Redesign.folderDisplayName(currentMrl) || ""
        searchField.text = guess
        open()
    }

    function refreshBatchPairs() {
        if (targetScope === 0 && Player.isStarted) {
            const mrl = Player.url ? Player.url.toString() : ""
            const sub = Redesign.pairedSubtitleForMedia(mrl)
            batchPairs = [{
                videoName: Player.title || mrl.split("/").pop(),
                videoMrl: mrl,
                subName: sub ? sub.split("/").pop().split("\\").pop() : "",
                subPath: sub,
                matched: sub !== ""
            }]
        } else {
            batchPairs = Redesign.listFolderVideosAndSubtitles(folderPath)
        }
    }

    Connections {
        target: Redesign
        function onOpenSubtitlesResults(results, error) {
            root.onlineBusy = false
            root.onlineResults = results || []
            if (error && error !== "")
                root.onlineStatus = error
            else if (root.onlineResults.length === 0)
                root.onlineStatus = qsTr("No matching subtitles found.")
            else
                root.onlineStatus = qsTr("Found %1 subtitle candidates.").arg(root.onlineResults.length)
        }
    }

    T.Overlay.modal: Rectangle {
        color: Qt.rgba(0, 0, 0, 0.65)
    }

    background: Rectangle {
        radius: VLCStyle.dialog_radius
        color: theme.palette.isDark ? "#141416" : "#F7F7F9"
        border.width: 1
        border.color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.14)
    }

    contentItem: ColumnLayout {
        anchors.fill: parent
        anchors.margins: VLCStyle.dp(20, VLCStyle.scale)
        spacing: VLCStyle.dp(14, VLCStyle.scale)

        // Title Header
        RowLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(10, VLCStyle.scale)

            Image {
                Layout.preferredWidth: VLCStyle.dp(20, VLCStyle.scale)
                Layout.preferredHeight: VLCStyle.dp(20, VLCStyle.scale)
                sourceSize: Qt.size(VLCStyle.dp(40, VLCStyle.scale), VLCStyle.dp(40, VLCStyle.scale))
                source: SVGColorImage.colorize("qrc:///twotone/subtitles_cc.svg")
                            .color1(theme.fg.primary)
                            .accent(theme.accent)
                            .uri()
            }

            T.Label {
                Layout.fillWidth: true
                text: qsTr("Add Subtitles")
                color: theme.fg.primary
                font.pixelSize: VLCStyle.fontSize_large
                font.weight: Font.DemiBold
            }

            T.Button {
                implicitWidth: VLCStyle.dp(28, VLCStyle.scale)
                implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                padding: 0
                hoverEnabled: true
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
                onClicked: root.close()
            }
        }

        // Dual Selector Bar: Target Scope + Source Mode
        RowLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(12, VLCStyle.scale)

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
                radius: VLCStyle.button_radius
                color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.05)

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 3
                    Repeater {
                        model: [
                            { label: qsTr("To This File"), idx: 0 },
                            { label: qsTr("To This Folder"), idx: 1 },
                            { label: qsTr("To This Playlist"), idx: 2 }
                        ]
                        T.Button {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            padding: 0
                            readonly property bool sel: root.targetScope === modelData.idx
                            background: Rectangle {
                                radius: VLCStyle.dp(4, VLCStyle.scale)
                                color: parent.sel ? theme.accent : "transparent"
                            }
                            contentItem: T.Label {
                                text: parent.modelData.label
                                color: parent.sel ? "#FFFFFF" : theme.fg.primary
                                font.pixelSize: VLCStyle.fontSize_small
                                font.weight: parent.sel ? Font.DemiBold : Font.Normal
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            onClicked: {
                                root.targetScope = modelData.idx
                                root.refreshBatchPairs()
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
                radius: VLCStyle.button_radius
                color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.05)

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 3
                    Repeater {
                        model: [
                            { label: qsTr("From Computer"), idx: 0 },
                            { label: qsTr("OpenSubtitles"), idx: 1 },
                            { label: qsTr("From Link..."), idx: 2 }
                        ]
                        T.Button {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            padding: 0
                            readonly property bool sel: root.sourceMode === modelData.idx
                            background: Rectangle {
                                radius: VLCStyle.dp(4, VLCStyle.scale)
                                color: parent.sel ? theme.accent : "transparent"
                            }
                            contentItem: T.Label {
                                text: parent.modelData.label
                                color: parent.sel ? "#FFFFFF" : theme.fg.primary
                                font.pixelSize: VLCStyle.fontSize_small
                                font.weight: parent.sel ? Font.DemiBold : Font.Normal
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            onClicked: root.sourceMode = modelData.idx
                        }
                    }
                }
            }
        }

        // Body Stack
        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: root.sourceMode

            // MODE 0: FROM COMPUTER (Two-column video <-> subtitle pairing table)
            ColumnLayout {
                spacing: VLCStyle.dp(10, VLCStyle.scale)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: VLCStyle.dp(8, VLCStyle.scale)

                    T.Label {
                        Layout.fillWidth: true
                        text: root.targetScope === 0
                              ? qsTr("Pair subtitle file directly with the active video")
                              : qsTr("Folder: %1").arg(root.folderPath)
                        color: theme.fg.secondary
                        font.pixelSize: VLCStyle.fontSize_small
                        elide: Text.ElideMiddle
                    }

                    Widgets.ButtonExt {
                        visible: root.targetScope !== 0
                        text: qsTr("Choose Folder...")
                        onClicked: {
                            const chosen = Redesign.browseDirectory(qsTr("Select Media Folder"), root.folderPath)
                            if (chosen !== "") {
                                root.folderPath = chosen
                                root.refreshBatchPairs()
                            }
                        }
                    }

                    Widgets.ButtonExt {
                        text: qsTr("Auto-Match")
                        onClicked: root.refreshBatchPairs()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: VLCStyle.card_radius
                    color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.03) : Qt.rgba(0, 0, 0, 0.02)
                    border.width: 1
                    border.color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: VLCStyle.dp(10, VLCStyle.scale)
                        spacing: VLCStyle.dp(6, VLCStyle.scale)

                        RowLayout {
                            Layout.fillWidth: true
                            T.Label { Layout.fillWidth: true; text: qsTr("Media File"); color: theme.fg.secondary; font.pixelSize: VLCStyle.fontSize_small; font.weight: Font.DemiBold }
                            T.Label { Layout.fillWidth: true; text: qsTr("Paired Subtitle File"); color: theme.fg.secondary; font.pixelSize: VLCStyle.fontSize_small; font.weight: Font.DemiBold }
                        }

                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: VLCStyle.dp(4, VLCStyle.scale)
                            model: root.batchPairs

                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                width: parent ? parent.width : 0
                                height: VLCStyle.dp(40, VLCStyle.scale)
                                radius: VLCStyle.button_radius
                                color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.04) : Qt.rgba(0, 0, 0, 0.03)

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: VLCStyle.dp(10, VLCStyle.scale)
                                    anchors.rightMargin: VLCStyle.dp(6, VLCStyle.scale)
                                    spacing: VLCStyle.dp(8, VLCStyle.scale)

                                    T.Label {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        text: modelData.videoName || ""
                                        color: theme.fg.primary
                                        font.pixelSize: VLCStyle.fontSize_small
                                        elide: Text.ElideRight
                                    }

                                    T.Label {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        text: modelData.subName && modelData.subName !== "" ? modelData.subName : qsTr("Unpaired")
                                        color: modelData.matched ? theme.accent : theme.fg.secondary
                                        font.pixelSize: VLCStyle.fontSize_small
                                        elide: Text.ElideRight
                                    }

                                    Widgets.ButtonExt {
                                        implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                                        text: qsTr("Browse...")
                                        onClicked: {
                                            const picked = Redesign.browseFiles(qsTr("Select Subtitle"), "Subtitles (*.srt *.ass *.ssa *.vtt *.sub)", root.folderPath)
                                            if (picked && picked.length > 0) {
                                                const copy = root.batchPairs.slice()
                                                const row = Object.assign({}, copy[index])
                                                row.subPath = picked[0]
                                                row.subName = picked[0].split("/").pop().split("\\").pop()
                                                row.matched = true
                                                copy[index] = row
                                                root.batchPairs = copy
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // MODE 1: OPENSUBTITLES SEARCH
            ColumnLayout {
                spacing: VLCStyle.dp(10, VLCStyle.scale)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: VLCStyle.dp(8, VLCStyle.scale)

                    Widgets.TextFieldExt {
                        id: searchField
                        Layout.fillWidth: true
                        implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
                        radius: VLCStyle.button_radius
                        placeholderText: qsTr("Search movie, show, or episode title...")
                        onAccepted: searchBtn.clicked()
                    }

                    Widgets.ComboBoxExt {
                        id: langBox
                        implicitWidth: VLCStyle.dp(120, VLCStyle.scale)
                        model: ["eng", "spa", "fre", "ger", "jpn", "por", "ita", "hin", "kor", "ara"]
                    }

                    T.Button {
                        id: searchBtn
                        padding: 0
                        leftPadding: VLCStyle.dp(14, VLCStyle.scale)
                        rightPadding: VLCStyle.dp(14, VLCStyle.scale)
                        implicitWidth: Math.max(VLCStyle.dp(74, VLCStyle.scale), implicitContentWidth + leftPadding + rightPadding)
                        implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
                        background: Rectangle { radius: VLCStyle.button_radius; color: theme.accent }
                        contentItem: T.Label { text: qsTr("Search"); color: "#FFFFFF"; font.weight: Font.DemiBold; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                        onClicked: {
                            root.onlineBusy = true
                            root.onlineStatus = qsTr("Searching OpenSubtitles...")
                            Redesign.searchOpenSubtitles(searchField.text, langBox.currentText)
                        }
                    }
                }

                T.Label {
                    visible: root.onlineStatus !== ""
                    text: root.onlineStatus
                    color: theme.fg.secondary
                    font.pixelSize: VLCStyle.fontSize_small
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: VLCStyle.dp(4, VLCStyle.scale)
                    model: root.onlineResults

                    delegate: Rectangle {
                        required property var modelData
                        width: parent ? parent.width : 0
                        height: VLCStyle.dp(44, VLCStyle.scale)
                        radius: VLCStyle.button_radius
                        color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.04) : Qt.rgba(0, 0, 0, 0.03)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: VLCStyle.dp(10, VLCStyle.scale)
                            anchors.rightMargin: VLCStyle.dp(8, VLCStyle.scale)
                            spacing: VLCStyle.dp(10, VLCStyle.scale)

                            T.Label {
                                Layout.fillWidth: true
                                text: modelData.fileName || ""
                                color: theme.fg.primary
                                font.pixelSize: VLCStyle.fontSize_small
                                elide: Text.ElideRight
                            }

                            T.Label {
                                text: (modelData.language || "") + (modelData.downloads ? (" · " + modelData.downloads + " dl") : "")
                                color: theme.fg.secondary
                                font.pixelSize: VLCStyle.fontSize_small
                            }

                            T.Button {
                                padding: 0
                                leftPadding: VLCStyle.dp(10, VLCStyle.scale)
                                rightPadding: VLCStyle.dp(10, VLCStyle.scale)
                                implicitWidth: implicitContentWidth + leftPadding + rightPadding
                                implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                                background: Rectangle { radius: VLCStyle.button_radius; color: theme.accent }
                                contentItem: T.Label {
                                    text: qsTr("Download & Attach")
                                    color: "#FFFFFF"
                                    font.pixelSize: VLCStyle.fontSize_small
                                    font.weight: Font.DemiBold
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                                onClicked: {
                                    const targetUrl = Player.url ? Player.url.toString() : ""
                                    Redesign.attachSubtitleToMedia(targetUrl, modelData.downloadUrl)
                                    root.onlineStatus = qsTr("Attached %1").arg(modelData.fileName)
                                }
                            }
                        }
                    }
                }
            }

            // MODE 2: FROM LINK
            ColumnLayout {
                spacing: VLCStyle.dp(12, VLCStyle.scale)

                T.Label {
                    text: qsTr("Paste a direct link to an .srt, .vtt, .ass, or .gz subtitle file:")
                    color: theme.fg.secondary
                    font.pixelSize: VLCStyle.fontSize_small
                }

                Widgets.TextFieldExt {
                    id: linkField
                    Layout.fillWidth: true
                    implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
                    radius: VLCStyle.button_radius
                    placeholderText: "https://example.com/subtitles.srt"
                    text: root.customSubLink
                    onTextChanged: root.customSubLink = text
                }

                Item { Layout.fillHeight: true }
            }
        }

        // Modal Footer Actions
        RowLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(10, VLCStyle.scale)

            Item { Layout.fillWidth: true }

            Widgets.ButtonExt {
                implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
                text: qsTr("Cancel")
                onClicked: root.close()
            }

            T.Button {
                padding: 0
                leftPadding: VLCStyle.dp(18, VLCStyle.scale)
                rightPadding: VLCStyle.dp(18, VLCStyle.scale)
                implicitWidth: Math.max(VLCStyle.dp(116, VLCStyle.scale), implicitContentWidth + leftPadding + rightPadding)
                implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
                background: Rectangle { radius: VLCStyle.button_radius; color: theme.accent }
                contentItem: T.Label {
                    text: root.sourceMode === 2 ? qsTr("Attach Subtitle") : qsTr("Apply Subtitles")
                    color: "#FFFFFF"
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                onClicked: {
                    if (root.sourceMode === 0) {
                        Redesign.saveBatchSubtitlePairs(root.batchPairs)
                    } else if (root.sourceMode === 2 && root.customSubLink.trim() !== "") {
                        const targetUrl = Player.url ? Player.url.toString() : ""
                        Redesign.attachSubtitleToMedia(targetUrl, root.customSubLink.trim())
                    }
                    root.close()
                }
            }
        }
    }
}
