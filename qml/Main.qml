import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts

ApplicationWindow {
    id: window

    width: 1120
    height: 700
    minimumWidth: 760
    minimumHeight: 520
    visible: true
    title: "Duck Player"
    color: "#101316"

    Shortcut {
        sequence: "Space"
        onActivated: player.playPause()
    }

    Shortcut {
        sequence: "Left"
        onActivated: player.seekRelative(-5)
    }

    Shortcut {
        sequence: "Right"
        onActivated: player.seekRelative(5)
    }

    Shortcut {
        sequence: "Up"
        onActivated: player.setVolume(Math.min(100, player.volume + 5))
    }

    Shortcut {
        sequence: "Down"
        onActivated: player.setVolume(Math.max(0, player.volume - 5))
    }

    Shortcut {
        sequence: "M"
        onActivated: player.toggleMuted()
    }

    Shortcut {
        sequence: "F"
        onActivated: window.visibility = window.visibility === Window.FullScreen ? Window.Windowed : Window.FullScreen
    }

    Shortcut {
        sequence: StandardKey.Open
        onActivated: fileDialog.open()
    }

    FileDialog {
        id: fileDialog
        title: "Open media"
        nameFilters: [
            "Media files (*.mp4 *.mkv *.mov *.avi *.webm *.mp3 *.flac *.wav *.aac *.ogg)",
            "All files (*)"
        ]
        onAccepted: {
            player.open(selectedFile)
            player.play()
        }
    }

    Item {
        anchors.fill: parent

        Rectangle {
            id: stage
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                bottom: controls.top
            }
            color: "#080a0c"

            Column {
                anchors.centerIn: parent
                spacing: 16

                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Duck Player"
                    color: "#f4f7fb"
                    font.pixelSize: 34
                    font.weight: Font.DemiBold
                }

                Label {
                    width: Math.min(stage.width - 80, 760)
                    anchors.horizontalCenter: parent.horizontalCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: player.source.length > 0 ? player.source : "Open a media file to start"
                    color: "#aab4c0"
                    elide: Text.ElideMiddle
                    font.pixelSize: 15
                }

                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: player.status + " · " + player.backendName
                    color: "#7de2c8"
                    font.pixelSize: 14
                }
            }
        }

        Rectangle {
            id: controls
            height: 154
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            color: "#171b20"

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Label {
                        text: player.formatTime(player.position)
                        color: "#d7dee8"
                        font.family: "Consolas"
                        Layout.preferredWidth: 62
                    }

                    Slider {
                        id: seekSlider
                        Layout.fillWidth: true
                        from: 0
                        to: Math.max(player.duration, 1)
                        value: player.position
                        onMoved: player.seek(value)
                    }

                    Label {
                        text: player.formatTime(player.duration)
                        color: "#d7dee8"
                        font.family: "Consolas"
                        horizontalAlignment: Text.AlignRight
                        Layout.preferredWidth: 62
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Button {
                        text: "Open"
                        onClicked: fileDialog.open()
                    }

                    Button {
                        text: player.status === "Playing" ? "Pause" : "Play"
                        onClicked: player.playPause()
                    }

                    Button {
                        text: "Stop"
                        onClicked: player.stop()
                    }

                    Button {
                        text: "-5s"
                        onClicked: player.seekRelative(-5)
                    }

                    Button {
                        text: "+5s"
                        onClicked: player.seekRelative(5)
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Button {
                        text: player.muted ? "Unmute" : "Mute"
                        onClicked: player.toggleMuted()
                    }

                    Slider {
                        from: 0
                        to: 100
                        value: player.volume
                        Layout.preferredWidth: 150
                        onMoved: player.setVolume(value)
                    }

                    ComboBox {
                        id: speedBox
                        model: ["0.5x", "0.75x", "1x", "1.25x", "1.5x", "2x"]
                        currentIndex: 2
                        onActivated: player.setPlaybackRate(parseFloat(model[index]))
                        delegate: ItemDelegate {
                            required property string modelData
                            width: speedBox.width
                            text: modelData
                        }
                        Layout.preferredWidth: 92
                    }

                    Button {
                        text: window.visibility === Window.FullScreen ? "Exit Fullscreen" : "Fullscreen"
                        onClicked: window.visibility = window.visibility === Window.FullScreen ? Window.Windowed : Window.FullScreen
                    }
                }

                Label {
                    visible: player.errorMessage.length > 0
                    text: player.errorMessage
                    color: "#ff9f9f"
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }
        }
    }
}
