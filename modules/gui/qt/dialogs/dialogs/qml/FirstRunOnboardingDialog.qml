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
import VLC.Util

T.Popup {
    id: root

    modal: true
    dim: true
    focus: true
    closePolicy: T.Popup.NoAutoClose

    width: Math.min(parent ? parent.width * 0.86 : 740, VLCStyle.dp(740, VLCStyle.scale))
    height: Math.min(parent ? parent.height * 0.88 : 560, VLCStyle.dp(560, VLCStyle.scale))
    anchors.centerIn: parent
    padding: 0

    property int step: 0 // 0=Media & Privacy, 1=Theme & Accent, 2=Shortcuts & Finish
    property string chosenVideoDir: Redesign.defaultVideosFolder()
    property bool metadataNetAccess: false

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Window
    }

    T.Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.78) }

    background: Rectangle {
        radius: VLCStyle.dialog_radius
        color: theme.palette.isDark ? "#121215" : "#F8F8FA"
        border.width: 1
        border.color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.14)
    }

    contentItem: ColumnLayout {
        anchors.fill: parent
        anchors.margins: VLCStyle.dp(24, VLCStyle.scale)
        spacing: VLCStyle.dp(16, VLCStyle.scale)

        // Header with Cone & Step Indicator
        RowLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(12, VLCStyle.scale)

            Widgets.BannerCone { color: theme.accent }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                T.Label {
                    text: qsTr("Welcome to VLC")
                    color: theme.fg.primary
                    font.pixelSize: VLCStyle.fontSize_xxlarge
                    font.weight: Font.Bold
                }
                T.Label {
                    text: qsTr("Step %1 of 3 \u2014 %2").arg(root.step + 1).arg(
                        root.step === 0 ? qsTr("Library & Privacy")
                                        : (root.step === 1 ? qsTr("Theme & Accent") : qsTr("Essential Shortcuts"))
                    )
                    color: theme.fg.secondary
                    font.pixelSize: VLCStyle.fontSize_small
                }
            }
        }

        // Progress Pills
        RowLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(8, VLCStyle.scale)
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    Layout.fillWidth: true
                    height: 4
                    radius: 2
                    color: index <= root.step ? theme.accent : (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.1))
                }
            }
        }

        // Step Stack
        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: root.step

            // STEP 0: FOLDER SELECTION & PRIVACY
            ColumnLayout {
                spacing: VLCStyle.dp(14, VLCStyle.scale)

                T.Label {
                    text: qsTr("Set up your default media folder")
                    color: theme.fg.primary
                    font.pixelSize: VLCStyle.fontSize_large
                    font.weight: Font.DemiBold
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: VLCStyle.dp(56, VLCStyle.scale)
                    radius: VLCStyle.card_radius
                    color: theme.palette.isDark ? "#19191D" : "#EFEFF3"
                    border.width: 1
                    border.color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: VLCStyle.dp(12, VLCStyle.scale)
                        spacing: VLCStyle.dp(10, VLCStyle.scale)
                        T.Label {
                            Layout.fillWidth: true
                            text: root.chosenVideoDir !== "" ? root.chosenVideoDir : qsTr("No folder selected")
                            color: theme.fg.primary
                            font.pixelSize: VLCStyle.fontSize_small
                            elide: Text.ElideMiddle
                        }
                        Widgets.ButtonExt {
                            text: qsTr("Choose Folder...")
                            onClicked: {
                                const d = Redesign.browseDirectory(qsTr("Select Videos Folder"), root.chosenVideoDir)
                                if (d !== "")
                                    root.chosenVideoDir = d
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: VLCStyle.dp(66, VLCStyle.scale)
                    radius: VLCStyle.card_radius
                    color: theme.palette.isDark ? "#19191D" : "#EFEFF3"
                    border.width: 1
                    border.color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: VLCStyle.dp(12, VLCStyle.scale)
                        spacing: VLCStyle.dp(12, VLCStyle.scale)

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            T.Label {
                                text: qsTr("Allow automatic album art & media metadata lookup")
                                color: theme.fg.primary
                                font.pixelSize: VLCStyle.fontSize_normal
                                font.weight: Font.Medium
                            }
                            T.Label {
                                text: qsTr("When off, VLC stays 100% offline with zero network queries for media tags.")
                                color: theme.fg.secondary
                                font.pixelSize: VLCStyle.fontSize_small
                            }
                        }

                        Widgets.SwitchExt {
                            checked: root.metadataNetAccess
                            onToggled: root.metadataNetAccess = checked
                        }
                    }
                }

                Item { Layout.fillHeight: true }
            }

            // STEP 1: THEME & ACCENT COLORS WITH LIVE PREVIEW
            ColumnLayout {
                spacing: VLCStyle.dp(14, VLCStyle.scale)

                T.Label {
                    text: qsTr("Choose your look & accent color")
                    color: theme.fg.primary
                    font.pixelSize: VLCStyle.fontSize_large
                    font.weight: Font.DemiBold
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: VLCStyle.dp(8, VLCStyle.scale)
                    Repeater {
                        model: [
                            { label: qsTr("Dark (Recommended)"), idx: 2 },
                            { label: qsTr("Light"), idx: 1 },
                            { label: qsTr("System"), idx: 0 }
                        ]
                        T.Button {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: VLCStyle.dp(38, VLCStyle.scale)
                            readonly property bool sel: MainCtx.colorScheme.currentIndex === modelData.idx
                            background: Rectangle {
                                radius: VLCStyle.button_radius
                                color: parent.sel ? theme.accent : (theme.palette.isDark ? "#1B1B20" : "#EAEAEF")
                            }
                            contentItem: T.Label {
                                text: modelData.label
                                color: parent.sel ? "#FFFFFF" : theme.fg.primary
                                font.weight: Font.DemiBold
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            onClicked: MainCtx.colorScheme.currentIndex = modelData.idx
                        }
                    }
                }

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: VLCStyle.dp(10, VLCStyle.scale)
                    Repeater {
                        model: MainCtx.accentColors
                        T.Button {
                            required property var modelData
                            required property int index
                            implicitWidth: VLCStyle.dp(34, VLCStyle.scale)
                            implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
                            padding: 0
                            T.ToolTip.visible: hovered
                            T.ToolTip.text: modelData.name
                            background: Rectangle {
                                radius: width / 2
                                color: modelData.hex
                                border.width: MainCtx.accentColorIndex === index ? 3 : 1
                                border.color: MainCtx.accentColorIndex === index ? "#FFFFFF" : Qt.rgba(0, 0, 0, 0.25)
                            }
                            onClicked: MainCtx.accentColorIndex = index
                        }
                    }
                }

                // Live Player Control Preview Pill
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: VLCStyle.dp(62, VLCStyle.scale)
                    radius: VLCStyle.card_radius
                    color: theme.palette.isDark ? "#0D0D0F" : "#FFFFFF"
                    border.width: 1
                    border.color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.12)

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: VLCStyle.dp(14, VLCStyle.scale)
                        spacing: VLCStyle.dp(12, VLCStyle.scale)

                        Rectangle {
                            width: VLCStyle.playButton_width
                            height: VLCStyle.playButton_height
                            radius: VLCStyle.playButton_radius
                            color: theme.accent
                            Widgets.IconLabel {
                                anchors.centerIn: parent
                                text: VLCIcons.play
                                color: "#FFFFFF"
                            }
                        }

                        T.Label { text: "04:18"; color: theme.fg.primary; font.pixelSize: VLCStyle.fontSize_small }

                        Rectangle {
                            Layout.fillWidth: true
                            height: VLCStyle.seekbar_height
                            radius: VLCStyle.seekbar_radius
                            color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.14)
                            Rectangle {
                                width: parent.width * 0.48
                                height: parent.height
                                radius: parent.radius
                                color: theme.accent
                            }
                        }

                        T.Label { text: "24:00"; color: theme.fg.primary; font.pixelSize: VLCStyle.fontSize_small }
                    }
                }

                Item { Layout.fillHeight: true }
            }

            // STEP 2: SHORTCUT CHEAT SHEET
            ColumnLayout {
                spacing: VLCStyle.dp(12, VLCStyle.scale)

                T.Label {
                    text: qsTr("Handy keyboard shortcuts to fly through playback")
                    color: theme.fg.primary
                    font.pixelSize: VLCStyle.fontSize_large
                    font.weight: Font.DemiBold
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: VLCStyle.dp(14, VLCStyle.scale)
                    rowSpacing: VLCStyle.dp(10, VLCStyle.scale)

                    Repeater {
                        model: [
                            { key: "Space", desc: qsTr("Play / Pause") },
                            { key: "F / F11", desc: qsTr("Toggle Fullscreen") },
                            { key: "Ctrl + E", desc: qsTr("Quick Preferences Drawer") },
                            { key: "Ctrl + L", desc: qsTr("Queue / Bookmarks / Chapters") },
                            { key: "Ctrl + B", desc: qsTr("Add Bookmark at Current Time") },
                            { key: "Ctrl + \\", desc: qsTr("Hide / Show Player UI") },
                            { key: "Ctrl + P", desc: qsTr("Open Settings") },
                            { key: "Ctrl + N", desc: qsTr("Open Network Stream") }
                        ]

                        Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: VLCStyle.dp(42, VLCStyle.scale)
                            radius: VLCStyle.button_radius
                            color: theme.palette.isDark ? "#19191D" : "#EFEFF3"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: VLCStyle.dp(10, VLCStyle.scale)
                                anchors.rightMargin: VLCStyle.dp(10, VLCStyle.scale)
                                spacing: VLCStyle.dp(8, VLCStyle.scale)

                                Rectangle {
                                    radius: VLCStyle.dp(4, VLCStyle.scale)
                                    color: Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.18)
                                    border.width: 1
                                    border.color: theme.accent
                                    implicitWidth: keyCapTxt.implicitWidth + VLCStyle.dp(12, VLCStyle.scale)
                                    implicitHeight: VLCStyle.dp(24, VLCStyle.scale)
                                    T.Label {
                                        id: keyCapTxt
                                        anchors.centerIn: parent
                                        text: modelData.key
                                        color: theme.accent
                                        font.pixelSize: VLCStyle.fontSize_small
                                        font.weight: Font.Bold
                                    }
                                }

                                T.Label {
                                    Layout.fillWidth: true
                                    text: modelData.desc
                                    color: theme.fg.primary
                                    font.pixelSize: VLCStyle.fontSize_small
                                }
                            }
                        }
                    }
                }

                Item { Layout.fillHeight: true }
            }
        }

        // Bottom Controls
        RowLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(10, VLCStyle.scale)

            Widgets.ButtonExt {
                visible: root.step > 0
                text: qsTr("Back")
                onClicked: root.step -= 1
            }

            Item { Layout.fillWidth: true }

            Widgets.ButtonExt {
                text: qsTr("Skip")
                onClicked: { MainCtx.completeFirstrun(); root.close() }
            }

            T.Button {
                padding: 0
                leftPadding: VLCStyle.dp(18, VLCStyle.scale)
                rightPadding: VLCStyle.dp(18, VLCStyle.scale)
                implicitWidth: Math.max(VLCStyle.dp(92, VLCStyle.scale), implicitContentWidth + leftPadding + rightPadding)
                implicitHeight: VLCStyle.dp(36, VLCStyle.scale)
                background: Rectangle { radius: VLCStyle.button_radius; color: theme.accent }
                contentItem: T.Label {
                    text: root.step < 2 ? qsTr("Next") : qsTr("Start Using VLC")
                    color: "#FFFFFF"
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                onClicked: {
                    if (root.step === 0) {
                        Redesign.setConfigBool("metadata-network-access", root.metadataNetAccess)
                        if (root.chosenVideoDir !== "")
                            Redesign.addMediaLibraryFolder(root.chosenVideoDir)
                        Redesign.recordFolderVisit(root.chosenVideoDir)
                    }
                    if (root.step < 2) {
                        root.step += 1
                    } else {
                        MainCtx.completeFirstrun()
                        root.close()
                    }
                }
            }
        }
    }
}
