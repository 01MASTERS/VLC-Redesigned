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

    width: Math.min(parent ? parent.width * 0.92 : 0, VLCStyle.dp(720, VLCStyle.scale))
    height: Math.min(parent ? parent.height * 0.92 : 0, VLCStyle.dp(500, VLCStyle.scale))
    anchors.centerIn: parent
    padding: VLCStyle.dp(24, VLCStyle.scale)

    property int step: 0
    property string mediaFolder: Redesign.defaultVideosFolder()
    property bool fetchMetadata: false

    onStepChanged: flickable.contentY = 0

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Window
    }

    function finish() {
        MainCtx.completeFirstrun()
        close()
    }

    function next() {
        if (step === 0) {
            Redesign.setConfigBool("metadata-network-access", fetchMetadata)
            if (mediaFolder !== "")
                Redesign.addMediaLibraryFolder(mediaFolder)
        }
        if (step < 2)
            step++
        else
            finish()
    }

    T.Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.7) }

    background: Rectangle {
        radius: VLCStyle.dialog_radius
        color: theme.bg.primary
        border.width: 1
        border.color: theme.border
    }

    component Body : T.Label {
        color: theme.fg.secondary
        font.pixelSize: VLCStyle.fontSize_normal
        wrapMode: Text.WordWrap
    }

    component Title : T.Label {
        Layout.alignment: Qt.AlignHCenter
        color: theme.fg.primary
        font.pixelSize: VLCStyle.fontSize_xlarge
    }

    contentItem: ColumnLayout {
        spacing: VLCStyle.dp(16, VLCStyle.scale)

        // the pages scroll in a small window, the buttons below stay visible
        Flickable {
            id: flickable
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: pages.height
            T.ScrollBar.vertical: Widgets.ScrollBarExt { }

            StackLayout {
                id: pages
                width: flickable.width - VLCStyle.dp(8, VLCStyle.scale)
                height: Math.max(flickable.height, itemAt(currentIndex)?.implicitHeight ?? 0)
                currentIndex: root.step

                Item {
                    implicitHeight: welcomePage.implicitHeight
                    ColumnLayout {
                        id: welcomePage
                        anchors.centerIn: parent
                        width: Math.min(parent.width, VLCStyle.dp(440, VLCStyle.scale))
                        spacing: VLCStyle.dp(14, VLCStyle.scale)

                        Image {
                            Layout.alignment: Qt.AlignHCenter
                            sourceSize: Qt.size(0, VLCStyle.dp(84, VLCStyle.scale))
                            source: SVGColorImage.colorize("qrc:///misc/cone.svg").accent(theme.accent).uri()
                        }
                        Title { text: qsTr("Welcome to VLC!") }
                        Body {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: qsTr("VLC is a free and open source multimedia player that plays most multimedia files as well as DVDs, Audio CDs, VCDs, and various streaming protocols.")
                        }
                        Body {
                            Layout.topMargin: VLCStyle.dp(10, VLCStyle.scale)
                            text: qsTr("Choose a media folder to get started with")
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Widgets.TextFieldExt {
                                Layout.fillWidth: true
                                readOnly: true
                                font.pixelSize: VLCStyle.fontSize_normal
                                text: root.mediaFolder
                                Accessible.name: qsTr("Media folder")
                            }
                            Widgets.PanelButton {
                                text: qsTr("Browse")
                                onClicked: {
                                    const folder = Redesign.browseDirectory(qsTr("Choose a media folder"), root.mediaFolder)
                                    if (folder !== "")
                                        root.mediaFolder = folder
                                }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Body {
                                id: metadataLabel
                                Layout.fillWidth: true
                                text: qsTr("Fetch titles and cover art from the internet")
                            }
                            Widgets.SwitchExt {
                                Accessible.name: metadataLabel.text
                                checked: root.fetchMetadata
                                onToggled: root.fetchMetadata = checked
                            }
                        }
                    }
                }

                Item {
                    implicitHeight: lookPage.implicitHeight
                    ColumnLayout {
                        id: lookPage
                        anchors.centerIn: parent
                        width: Math.min(parent.width, VLCStyle.dp(440, VLCStyle.scale))
                        spacing: VLCStyle.dp(20, VLCStyle.scale)

                        Title { text: qsTr("Choose your look.") }
                        Widgets.SegmentedControl {
                            Layout.fillWidth: true
                            implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
                            model: [{ text: qsTr("Dark"), value: 2 }, { text: qsTr("Light"), value: 1 }, { text: qsTr("System"), value: 0 }]
                            value: MainCtx.colorScheme.currentIndex
                            onActivated: (index) => MainCtx.colorScheme.currentIndex = index
                        }
                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: VLCStyle.dp(10, VLCStyle.scale)
                            Repeater {
                                model: MainCtx.accentColors
                                T.AbstractButton {
                                    required property var modelData
                                    required property int index
                                    implicitWidth: VLCStyle.dp(30, VLCStyle.scale)
                                    implicitHeight: implicitWidth
                                    activeFocusOnTab: true
                                    Accessible.role: Accessible.RadioButton
                                    Accessible.name: modelData.name
                                    background: Rectangle {
                                        radius: VLCStyle.button_radius
                                        color: modelData.hex
                                        border.width: MainCtx.accentColorIndex === index || visualFocus ? 2 : 0
                                        border.color: theme.fg.primary
                                    }
                                    onClicked: MainCtx.accentColorIndex = index
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    spacing: VLCStyle.dp(18, VLCStyle.scale)

                    Title { text: qsTr("Learn the basic keyboard shortcuts.") }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: VLCStyle.dp(40, VLCStyle.scale)
                        rowSpacing: VLCStyle.dp(12, VLCStyle.scale)

                        Repeater {
                            // `options` are VLC hotkey settings, so the actual bindings are shown
                            model: [
                                { text: qsTr("Play / Pause"), options: ["key-play-pause"] },
                                { text: qsTr("Toggle Fullscreen"), options: ["key-toggle-fullscreen"] },
                                { text: qsTr("Seek Backward / Forward"), options: ["key-jump-extrashort", "key-jump+extrashort"] },
                                { text: qsTr("Increase / Decrease Volume"), options: ["key-vol-up", "key-vol-down"] },
                                { text: qsTr("Previous / Next Item"), options: ["key-prev", "key-next"] },
                                { text: qsTr("Next Frame"), options: ["key-frame-next"] },
                                { text: qsTr("Cycle Subtitle Track"), options: ["key-subtitle-track"] },
                                { text: qsTr("Cycle Audio Track"), options: ["key-audio-track"] },
                                { text: qsTr("Take a Snapshot"), options: ["key-snapshot"] },
                                { text: qsTr("Record"), options: ["key-record"] },
                                { text: qsTr("Show / Hide Queue"), keys: ["Ctrl+L"] },
                                { text: qsTr("Quick Preferences"), keys: ["Ctrl+E"] }
                            ]

                            RowLayout {
                                id: shortcut
                                required property var modelData
                                // several bindings are tab separated: the first is enough here
                                readonly property var keys: modelData.keys
                                                            ?? modelData.options.map((o) => Redesign.getConfigString(o).split("\t")[0]).filter((k) => k !== "")
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1

                                Body { Layout.fillWidth: true; text: shortcut.modelData.text }
                                Repeater {
                                    model: shortcut.keys
                                    Rectangle {
                                        required property string modelData
                                        radius: VLCStyle.button_radius
                                        color: Qt.alpha(theme.fg.primary, 0.05)
                                        border.color: Qt.alpha(theme.fg.primary, 0.25)
                                        implicitWidth: Math.max(implicitHeight, key.implicitWidth + VLCStyle.dp(12, VLCStyle.scale))
                                        implicitHeight: VLCStyle.dp(24, VLCStyle.scale)
                                        T.Label {
                                            id: key
                                            anchors.centerIn: parent
                                            text: ({ "Left": "\u2190", "Right": "\u2192", "Up": "\u2191", "Down": "\u2193" })[parent.modelData]
                                                  ?? (parent.modelData.length === 1 ? parent.modelData.toUpperCase() : parent.modelData)
                                            color: theme.fg.primary
                                            font.pixelSize: VLCStyle.fontSize_small
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(8, VLCStyle.scale)

            Body {
                Layout.fillWidth: true
                text: root.step === 2 ? qsTr("Find the full list in the menu.") : ""
            }
            Widgets.PanelButton {
                text: root.step === 0 ? qsTr("Skip") : qsTr("Back")
                onClicked: if (root.step === 0) root.finish(); else root.step--
            }
            Widgets.ActionButtonPrimary {
                text: root.step < 2 ? qsTr("Next") : qsTr("Finish")
                onClicked: root.next()
            }
        }
    }
}
