import QtQuick
import QtQuick.Controls
import QtCore
import QtQuick.Dialogs
import QtQuick.Layouts

ApplicationWindow {
    id: window

    width: Math.max(minimumWidth, windowSettings.windowWidth)
    height: Math.max(minimumHeight, windowSettings.windowHeight)
    minimumWidth: 780
    minimumHeight: 520
    visible: true
    title: "Duck Player"
    color: "#101316"
    readonly property bool embeddedVideoActive: player.backendName.indexOf("mpv") >= 0 && player.source.length > 0
    readonly property bool canShowPlaylistPanel: width >= 900 && visibility !== Window.FullScreen
    property bool windowSettingsReady: false
    property bool playlistPanelExpanded: false
    property bool dropActive: false

    function applyWindowSettings() {
        if (windowSettings.windowX >= 0) {
            x = windowSettings.windowX
        }
        if (windowSettings.windowY >= 0) {
            y = windowSettings.windowY
        }

        playlistPanelExpanded = windowSettings.playlistPanelExpanded
        windowSettingsReady = true
    }

    function saveWindowSettings() {
        if (!windowSettingsReady || visibility !== Window.Windowed) {
            return
        }

        windowSettings.windowX = x
        windowSettings.windowY = y
        windowSettings.windowWidth = Math.max(minimumWidth, width)
        windowSettings.windowHeight = Math.max(minimumHeight, height)
    }

    function playbackRateIndex(rate) {
        const values = [0.5, 0.75, 1, 1.25, 1.5, 2]
        for (let i = 0; i < values.length; i++) {
            if (Math.abs(values[i] - rate) < 0.01) {
                return i
            }
        }

        return 2
    }

    function trackIndex(tracks, trackId) {
        for (let i = 0; i < tracks.length; i++) {
            if (tracks[i].id === trackId) {
                return i
            }
        }

        return tracks.length > 0 ? 0 : -1
    }

    function openUrlFromDialog() {
        const source = urlField.text.trim()
        if (source.length === 0) {
            return
        }

        playlist.addSource(source, true)
        urlField.text = ""
    }

    function openDroppedUrls(urls) {
        const sources = []
        for (let i = 0; i < urls.length; i++) {
            sources.push(urls[i].toString())
        }

        if (sources.length > 0) {
            playlist.addSources(sources, true)
        }
    }

    onXChanged: saveWindowSettings()
    onYChanged: saveWindowSettings()
    onWidthChanged: saveWindowSettings()
    onHeightChanged: saveWindowSettings()
    onVisibilityChanged: {
        if (visibility === Window.Windowed) {
            Qt.callLater(saveWindowSettings)
        }
    }
    onPlaylistPanelExpandedChanged: {
        if (windowSettingsReady) {
            windowSettings.playlistPanelExpanded = playlistPanelExpanded
        }
    }

    Component.onCompleted: applyWindowSettings()

    Settings {
        id: windowSettings
        category: "window"
        property int windowX: -1
        property int windowY: -1
        property int windowWidth: 1180
        property int windowHeight: 720
        property bool playlistPanelExpanded: false
    }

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
        sequence: "P"
        onActivated: {
            if (window.canShowPlaylistPanel) {
                window.playlistPanelExpanded = !window.playlistPanelExpanded
            }
        }
    }

    Shortcut {
        sequence: StandardKey.Open
        onActivated: fileDialog.open()
    }

    Shortcut {
        sequence: "Ctrl+L"
        onActivated: urlDialog.open()
    }

    FileDialog {
        id: fileDialog
        title: "Open media"
        fileMode: FileDialog.OpenFiles
        nameFilters: [
            "Media files (*.mp4 *.mkv *.mov *.avi *.webm *.mp3 *.flac *.wav *.aac *.ogg)",
            "All files (*)"
        ]
        onAccepted: playlist.addSources(selectedFiles, true)
    }

    FileDialog {
        id: subtitleDialog
        title: "Load subtitle"
        fileMode: FileDialog.OpenFile
        nameFilters: [
            "Subtitle files (*.srt *.ass *.ssa *.vtt *.sub)",
            "All files (*)"
        ]
        onAccepted: player.loadSubtitle(selectedFile)
    }

    Dialog {
        id: urlDialog
        title: "Open URL"
        modal: true
        width: Math.min(window.width - 64, 560)
        x: Math.round((window.width - width) / 2)
        y: Math.round((window.height - height) / 2)
        standardButtons: Dialog.Open | Dialog.Cancel
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        onAccepted: window.openUrlFromDialog()
        onOpened: {
            urlField.forceActiveFocus()
            urlField.selectAll()
        }

        contentItem: ColumnLayout {
            spacing: 10

            TextField {
                id: urlField
                Layout.fillWidth: true
                placeholderText: "https://example.com/video.mp4"
                selectByMouse: true
                onAccepted: urlDialog.accept()
            }
        }
    }

    Item {
        anchors.fill: parent

        DropArea {
            anchors.fill: parent
            z: 20

            onEntered: function(drag) {
                if (drag.hasUrls) {
                    drag.accepted = true
                    window.dropActive = true
                }
            }
            onExited: window.dropActive = false
            onDropped: function(drop) {
                window.dropActive = false
                if (drop.hasUrls) {
                    window.openDroppedUrls(drop.urls)
                    drop.acceptProposedAction()
                }
            }
        }

        Rectangle {
            id: stage
            focus: true
            activeFocusOnTab: true
            anchors {
                top: parent.top
                left: parent.left
                right: playlistPanel.visible ? playlistPanel.left : parent.right
                bottom: controls.top
            }
            color: "#080a0c"

            VideoSurfaceItem {
                id: videoSurface
                anchors.fill: parent
                visible: window.embeddedVideoActive
                onWindowIdChanged: player.setVideoWindowId(windowId)

                Component.onCompleted: player.setVideoWindowId(windowId)
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                visible: window.embeddedVideoActive
                onPressed: stage.forceActiveFocus(Qt.MouseFocusReason)
                onDoubleClicked: window.visibility = window.visibility === Window.FullScreen ? Window.Windowed : Window.FullScreen
            }

            Column {
                anchors.centerIn: parent
                spacing: 16
                visible: !videoSurface.visible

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
                    text: player.status + " - " + player.backendName
                    color: "#7de2c8"
                    font.pixelSize: 14
                }
            }
        }

        Rectangle {
            anchors.fill: stage
            visible: window.dropActive
            z: 19
            color: "#334c5c66"
            border.color: "#7de2c8"
            border.width: 2
        }

        Rectangle {
            id: controls
            height: 200
            anchors {
                left: parent.left
                right: playlistPanel.visible ? playlistPanel.left : parent.right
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
                        text: "URL"
                        onClicked: urlDialog.open()
                    }

                    Button {
                        text: "Prev"
                        enabled: playlist.hasPrevious
                        onClicked: playlist.previous()
                    }

                    Button {
                        text: player.status === "Playing" ? "Pause" : "Play"
                        onClicked: player.playPause()
                    }

                    Button {
                        text: "Next"
                        enabled: playlist.hasNext
                        onClicked: playlist.next()
                    }

                    Button {
                        text: playlist.repeatMode === "none" ? "Repeat Off" : playlist.repeatMode === "all" ? "Repeat All" : "Repeat One"
                        onClicked: playlist.cycleRepeatMode()
                    }

                    Button {
                        text: playlist.shuffleEnabled ? "Shuffle On" : "Shuffle Off"
                        onClicked: playlist.toggleShuffle()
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
                        currentIndex: window.playbackRateIndex(player.playbackRate)
                        onActivated: player.setPlaybackRate(parseFloat(model[index]))
                        delegate: ItemDelegate {
                            required property string modelData
                            width: speedBox.width
                            text: modelData
                        }
                        Layout.preferredWidth: 92
                    }

                    Button {
                        visible: window.width >= 900
                        text: playlistPanel.visible ? "Hide List" : "Playlist"
                        enabled: window.visibility !== Window.FullScreen
                        onClicked: window.playlistPanelExpanded = !window.playlistPanelExpanded
                    }

                    Button {
                        text: window.visibility === Window.FullScreen ? "Exit Fullscreen" : "Fullscreen"
                        onClicked: window.visibility = window.visibility === Window.FullScreen ? Window.Windowed : Window.FullScreen
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Label {
                        text: "Audio"
                        color: "#d7dee8"
                    }

                    ComboBox {
                        id: audioTrackBox
                        model: player.audioTracks
                        textRole: "label"
                        valueRole: "id"
                        enabled: count > 0
                        currentIndex: window.trackIndex(player.audioTracks, player.currentAudioTrackId)
                        onActivated: player.selectAudioTrack(currentValue)
                        Layout.preferredWidth: 190
                    }

                    Label {
                        text: "Subtitles"
                        color: "#d7dee8"
                    }

                    ComboBox {
                        id: subtitleTrackBox
                        model: player.subtitleTracks
                        textRole: "label"
                        valueRole: "id"
                        enabled: count > 0
                        currentIndex: window.trackIndex(player.subtitleTracks, player.currentSubtitleTrackId)
                        onActivated: player.selectSubtitleTrack(currentValue)
                        Layout.preferredWidth: 210
                    }

                    Button {
                        text: "Load Subtitle"
                        onClicked: subtitleDialog.open()
                    }

                    Item {
                        Layout.fillWidth: true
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

        Rectangle {
            id: playlistPanel
            width: window.canShowPlaylistPanel && window.playlistPanelExpanded ? 300 : 0
            visible: width > 0
            anchors {
                top: parent.top
                right: parent.right
                bottom: parent.bottom
            }
            color: "#11161b"

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Label {
                        text: "Playlist"
                        color: "#f4f7fb"
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                        Layout.fillWidth: true
                    }

                    Label {
                        text: playlist.count
                        color: "#8f9aa7"
                        horizontalAlignment: Text.AlignRight
                    }

                    Button {
                        text: "Hide"
                        onClicked: window.playlistPanelExpanded = false
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Button {
                        text: "Add"
                        Layout.fillWidth: true
                        onClicked: fileDialog.open()
                    }

                    Button {
                        text: "Clear"
                        enabled: playlist.count > 0
                        Layout.fillWidth: true
                        onClicked: playlist.clear()
                    }
                }

                ListView {
                    id: playlistView
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 4
                    model: playlist
                    currentIndex: playlist.currentIndex
                    interactive: !playlistDragging
                    property bool playlistDragging: false

                    function dropIndexFor(item) {
                        if (count <= 0) {
                            return -1
                        }

                        const centerY = item.y + item.height / 2
                        const hitIndex = indexAt(item.width / 2, centerY)
                        if (hitIndex >= 0) {
                            return hitIndex
                        }
                        if (centerY < contentY) {
                            return 0
                        }
                        if (centerY > contentY + height) {
                            return count - 1
                        }
                        return item.index
                    }

                    displaced: Transition {
                        NumberAnimation {
                            properties: "x,y"
                            duration: 110
                            easing.type: Easing.OutCubic
                        }
                    }

                    delegate: Item {
                        id: playlistItem
                        required property int index
                        required property string title
                        required property string source
                        required property bool active
                        property bool dragged: false
                        property real dragStartY: 0

                        width: playlistView.width
                        height: 54
                        z: dragArea.drag.active ? 10 : 0

                        ItemDelegate {
                            anchors.fill: parent
                            highlighted: playlistItem.active

                            contentItem: Column {
                                spacing: 4

                                Label {
                                    width: playlistItem.width - 72
                                    text: playlistItem.title
                                    color: playlistItem.active ? "#7de2c8" : "#d7dee8"
                                    elide: Text.ElideRight
                                    font.pixelSize: 14
                                    font.weight: playlistItem.active ? Font.DemiBold : Font.Normal
                                }

                                Label {
                                    width: playlistItem.width - 72
                                    text: playlistItem.source
                                    color: "#7c8794"
                                    elide: Text.ElideMiddle
                                    font.pixelSize: 11
                                }
                            }
                        }

                        MouseArea {
                            id: dragArea
                            anchors.fill: parent
                            cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            drag.axis: Drag.YAxis
                            drag.target: playlistItem
                            drag.threshold: 8

                            onPressed: {
                                playlistItem.dragStartY = playlistItem.y
                                playlistItem.dragged = false
                                playlistView.playlistDragging = true
                            }
                            onPositionChanged: {
                                if (drag.active) {
                                    playlistItem.dragged = true
                                }
                            }
                            onReleased: {
                                const targetIndex = playlistView.dropIndexFor(playlistItem)
                                const shouldMove = playlistItem.dragged && targetIndex >= 0
                                playlistItem.x = 0
                                playlistItem.y = playlistItem.dragStartY
                                playlistView.playlistDragging = false
                                if (shouldMove) {
                                    playlist.moveIndex(playlistItem.index, targetIndex)
                                }
                            }
                            onCanceled: {
                                playlistItem.x = 0
                                playlistItem.y = playlistItem.dragStartY
                                playlistView.playlistDragging = false
                            }
                            onClicked: {
                                if (!playlistItem.dragged) {
                                    playlist.playIndex(playlistItem.index)
                                }
                            }
                        }

                        Button {
                            width: 34
                            height: 30
                            anchors.right: parent.right
                            anchors.rightMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            text: "X"
                            enabled: !dragArea.drag.active
                            z: 2
                            ToolTip.visible: hovered
                            ToolTip.text: "Remove from playlist"
                            onClicked: playlist.removeIndex(playlistItem.index)
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    visible: history.count > 0
                    spacing: 8

                    Label {
                        text: "Recent"
                        color: "#f4f7fb"
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                        Layout.fillWidth: true
                    }

                    Label {
                        text: history.count
                        color: "#8f9aa7"
                        horizontalAlignment: Text.AlignRight
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    visible: history.count > 0
                    spacing: 8

                    Button {
                        text: "Clear Recent"
                        Layout.fillWidth: true
                        onClicked: history.clear()
                    }
                }

                ListView {
                    id: historyView
                    visible: history.count > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(180, Math.max(72, contentHeight))
                    clip: true
                    spacing: 4
                    model: history

                    delegate: Item {
                        id: historyItem
                        required property int index
                        required property string title
                        required property string source

                        width: historyView.width
                        height: 46

                        ItemDelegate {
                            anchors.fill: parent
                            onClicked: history.openIndex(historyItem.index)

                            contentItem: Column {
                                spacing: 3

                                Label {
                                    width: historyItem.width - 72
                                    text: historyItem.title
                                    color: "#d7dee8"
                                    elide: Text.ElideRight
                                    font.pixelSize: 13
                                }

                                Label {
                                    width: historyItem.width - 72
                                    text: historyItem.source
                                    color: "#7c8794"
                                    elide: Text.ElideMiddle
                                    font.pixelSize: 10
                                }
                            }
                        }

                        Button {
                            width: 34
                            height: 28
                            anchors.right: parent.right
                            anchors.rightMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            text: "X"
                            z: 2
                            ToolTip.visible: hovered
                            ToolTip.text: "Remove from recent"
                            onClicked: history.removeIndex(historyItem.index)
                        }
                    }
                }
            }
        }
    }
}
