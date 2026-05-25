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
    property bool controlsVisible: true
    property bool shuttingDown: false
    property bool quickMenuOpen: false
    property real lastControlsPointerX: -1
    property real lastControlsPointerY: -1
    readonly property var playbackModeValues: ["single", "singleLoop", "sequential", "sequentialLoop", "shuffle"]
    readonly property var playbackModeLabels: ["单个播放", "单个循环", "顺序播放", "顺序循环", "随机播放"]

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
        const values = [0.5, 0.75, 1, 1.25, 1.5, 2, 3]
        for (let i = 0; i < values.length; i++) {
            if (Math.abs(values[i] - rate) < 0.01) {
                return i
            }
        }

        return 2
    }

    function playbackModeIndex(mode) {
        for (let i = 0; i < playbackModeValues.length; i++) {
            if (playbackModeValues[i] === mode) {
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

    function revealControls() {
        if (shuttingDown) {
            return
        }

        controlsVisible = true
        if (embeddedVideoActive) {
            controlsHideTimer.restart()
        } else {
            controlsHideTimer.stop()
        }
    }

    function revealControlsForPointer(x, y) {
        if (Math.abs(x - lastControlsPointerX) < 0.5
                && Math.abs(y - lastControlsPointerY) < 0.5) {
            return
        }

        lastControlsPointerX = x
        lastControlsPointerY = y
        revealControls()
    }

    component IconToolButton: ToolButton {
        id: iconButton

        property string toolTipText: ""
        property bool accent: false

        implicitWidth: 38
        implicitHeight: 36
        padding: 0
        font.pixelSize: 18
        display: AbstractButton.TextOnly
        ToolTip.visible: hovered && toolTipText.length > 0
        ToolTip.text: toolTipText

        contentItem: Text {
            text: iconButton.text
            color: iconButton.enabled ? (iconButton.accent ? "#101316" : "#d7dee8") : "#58616b"
            font: iconButton.font
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }

        background: Rectangle {
            radius: 7
            color: !iconButton.enabled
                ? "#14191e"
                : iconButton.down
                    ? (iconButton.accent ? "#53c7ad" : "#2a333b")
                    : iconButton.hovered
                        ? (iconButton.accent ? "#7de2c8" : "#242c34")
                        : (iconButton.accent ? "#69d8bd" : "#1a2026")
            border.color: iconButton.accent ? "#83f0d2" : "#2d3740"
            border.width: 1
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
    onClosing: {
        shuttingDown = true
        quickMenuOpen = false
        controlsHideTimer.stop()
        controlsVisible = false
        quickActions.close()
        controls.close()
        player.shutdown()
    }
    onEmbeddedVideoActiveChanged: {
        if (embeddedVideoActive) {
            revealControls()
        } else {
            controlsHideTimer.stop()
            controlsVisible = true
        }
    }
    onPlaylistPanelExpandedChanged: {
        if (windowSettingsReady) {
            windowSettings.playlistPanelExpanded = playlistPanelExpanded
        }
    }

    Component.onCompleted: {
        applyWindowSettings()
        revealControls()
    }

    Settings {
        id: windowSettings
        category: "window"
        property int windowX: -1
        property int windowY: -1
        property int windowWidth: 1180
        property int windowHeight: 720
        property bool playlistPanelExpanded: false
    }

    Timer {
        id: controlsHideTimer
        interval: 5000
        repeat: false
        onTriggered: {
            if (window.embeddedVideoActive && !window.quickMenuOpen) {
                window.controlsVisible = false
            }
        }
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
        title: "打开媒体"
        fileMode: FileDialog.OpenFiles
        nameFilters: [
            "媒体文件 (*.mp4 *.mkv *.mov *.avi *.webm *.mp3 *.flac *.wav *.aac *.ogg)",
            "所有文件 (*)"
        ]
        onAccepted: playlist.addSources(selectedFiles, true)
    }

    FileDialog {
        id: subtitleDialog
        title: "加载字幕"
        fileMode: FileDialog.OpenFile
        nameFilters: [
            "字幕文件 (*.srt *.ass *.ssa *.vtt *.sub)",
            "所有文件 (*)"
        ]
        onAccepted: player.loadSubtitle(selectedFile)
    }

    Dialog {
        id: urlDialog
        title: "打开 URL"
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
                bottom: parent.bottom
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
                hoverEnabled: true
                visible: window.embeddedVideoActive
                onEntered: window.revealControls()
                onPositionChanged: function(mouse) {
                    window.revealControlsForPointer(mouse.x, mouse.y)
                }
                onPressed: {
                    window.revealControls()
                    stage.forceActiveFocus(Qt.MouseFocusReason)
                }
                onDoubleClicked: {
                    window.revealControls()
                    window.visibility = window.visibility === Window.FullScreen ? Window.Windowed : Window.FullScreen
                }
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
                    text: player.source.length > 0 ? player.source : "打开媒体文件开始播放"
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

        Window {
            id: quickActions
            title: ""
            flags: Qt.FramelessWindowHint | Qt.Tool
            transientParent: window
            color: "transparent"
            x: {
                window.x
                window.y
                const pos = stage.mapToGlobal(Qt.point(0, 0))
                return pos.x
            }
            y: {
                window.x
                window.y
                const pos = stage.mapToGlobal(Qt.point(0, 0))
                return pos.y
            }
            width: stage.width
            height: window.quickMenuOpen ? 188 : 44
            visible: !window.shuttingDown
                && window.visibility !== Window.Minimized
            property bool expanded: window.controlsVisible
                || window.quickMenuOpen
                || !window.embeddedVideoActive

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.NoButton
                hoverEnabled: true
                onEntered: window.revealControls()
                onPositionChanged: function(mouse) {
                    window.revealControlsForPointer(mouse.x, mouse.y)
                }
            }

            Item {
                id: quickHeader
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: 44
                opacity: quickActions.expanded ? 1.0 : 0.0
                visible: quickActions.expanded || opacity > 0.01

                Behavior on opacity {
                    NumberAnimation {
                        duration: 160
                        easing.type: Easing.OutCubic
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: "#d7121518"
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 12
                    spacing: 8

                    Item {
                        id: quickMenuButton
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 30

                        Rectangle {
                            anchors.fill: parent
                            radius: 7
                            color: quickMenuMouse.pressed
                                ? "#2a333b"
                                : quickMenuMouse.containsMouse
                                    ? "#242c34"
                                    : "#1a2026"
                            border.color: "#2d3740"
                            border.width: 1
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "\u2630"
                            color: "#d7dee8"
                            font.pixelSize: 16
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }

                        MouseArea {
                            id: quickMenuMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: window.revealControls()
                            onPositionChanged: function(mouse) {
                                window.revealControlsForPointer(mouse.x, mouse.y)
                            }
                            onClicked: {
                                window.quickMenuOpen = !window.quickMenuOpen
                                window.revealControls()
                            }
                        }
                    }

                    Label {
                        text: playlist.currentTitle.length > 0 ? playlist.currentTitle : "Duck Player"
                        color: "#d7dee8"
                        elide: Text.ElideMiddle
                        font.pixelSize: 13
                        Layout.fillWidth: true
                    }
                }
            }

            Rectangle {
                id: quickDropdown
                x: 8
                y: 48
                width: 162
                height: 136
                radius: 8
                color: "#ee171b20"
                border.color: "#2e3943"
                border.width: 1
                visible: !window.shuttingDown
                    && window.visibility !== Window.Minimized
                    && window.quickMenuOpen

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6

                Button {
                    text: "打开文件"
                    Layout.fillWidth: true
                    onClicked: {
                        window.quickMenuOpen = false
                        fileDialog.open()
                    }
                }

                Button {
                    text: "打开 URL"
                    Layout.fillWidth: true
                    onClicked: {
                        window.quickMenuOpen = false
                        urlDialog.open()
                    }
                }

                Button {
                    text: playlistPanel.visible ? "隐藏播放列表" : "显示播放列表"
                    Layout.fillWidth: true
                    enabled: window.canShowPlaylistPanel
                    onClicked: {
                        window.quickMenuOpen = false
                        window.playlistPanelExpanded = !window.playlistPanelExpanded
                    }
                }
            }
        }
        }

        Window {
            id: controls
            title: ""
            flags: Qt.FramelessWindowHint | Qt.Tool
            transientParent: window
            color: "transparent"
            x: {
                window.x
                window.y
                const pos = stage.mapToGlobal(Qt.point(0, 0))
                return pos.x
            }
            y: {
                window.x
                window.y
                const pos = stage.mapToGlobal(Qt.point(0, stage.height - height))
                return pos.y
            }
            width: stage.width
            height: player.errorMessage.length > 0 ? 132 : 104
            property bool compact: width < 980
            opacity: !window.shuttingDown
                && window.visibility !== Window.Minimized
                && (window.controlsVisible || !window.embeddedVideoActive) ? 1.0 : 0.01
            visible: !window.shuttingDown
                && window.visibility !== Window.Minimized

            Behavior on opacity {
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutCubic
                }
            }

            Rectangle {
                anchors.fill: parent
                color: "#e6171b20"
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                anchors.topMargin: 10
                anchors.bottomMargin: 10
                spacing: 8

                HoverHandler {
                    onPointChanged: {
                        if (hovered) {
                            window.revealControlsForPointer(point.position.x, point.position.y)
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Label {
                        text: player.formatTime(player.position)
                        color: "#f4f7fb"
                        font.family: "Consolas"
                        font.bold: true
                        horizontalAlignment: Text.AlignLeft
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
                        color: "#f4f7fb"
                        font.family: "Consolas"
                        font.bold: true
                        horizontalAlignment: Text.AlignRight
                        Layout.preferredWidth: 68
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    spacing: 9

                    IconToolButton {
                        text: "\u23ee"
                        enabled: playlist.hasPrevious
                        toolTipText: "上一个"
                        onClicked: playlist.previous()
                    }

                    IconToolButton {
                        text: "-5"
                        font.pixelSize: 14
                        toolTipText: "后退 5 秒"
                        onClicked: player.seekRelative(-5)
                    }

                    IconToolButton {
                        implicitWidth: 46
                        implicitHeight: 42
                        accent: true
                        text: player.status === "Playing" ? "\u23f8" : "\u25b6"
                        font.pixelSize: 22
                        toolTipText: player.status === "Playing" ? "暂停" : "播放"
                        onClicked: player.playPause()
                    }

                    IconToolButton {
                        text: "+5"
                        font.pixelSize: 14
                        toolTipText: "前进 5 秒"
                        onClicked: player.seekRelative(5)
                    }

                    IconToolButton {
                        text: "\u23ed"
                        enabled: playlist.hasNext
                        toolTipText: "下一个"
                        onClicked: playlist.next()
                    }

                    IconToolButton {
                        text: "\u25a0"
                        implicitWidth: 34
                        font.pixelSize: 15
                        toolTipText: "停止"
                        onClicked: player.stop()
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    IconToolButton {
                        visible: window.width >= 900
                        text: playlistPanel.visible ? "\u2630" : "\u2637"
                        enabled: window.visibility !== Window.FullScreen
                        toolTipText: playlistPanel.visible ? "隐藏播放列表" : "显示播放列表"
                        onClicked: window.playlistPanelExpanded = !window.playlistPanelExpanded
                    }

                    ComboBox {
                        id: playbackModeBox
                        model: window.playbackModeLabels
                        currentIndex: window.playbackModeIndex(playlist.playbackMode)
                        onActivated: playlist.setPlaybackMode(window.playbackModeValues[index])
                        delegate: ItemDelegate {
                            required property string modelData
                            width: playbackModeBox.width
                            text: modelData
                        }
                        Layout.preferredWidth: controls.compact ? 110 : 128
                        Layout.preferredHeight: 32
                    }

                    ComboBox {
                        id: speedBox
                        model: ["0.5x", "0.75x", "1x", "1.25x", "1.5x", "2x", "3x"]
                        currentIndex: window.playbackRateIndex(player.playbackRate)
                        onActivated: player.setPlaybackRate(parseFloat(model[index]))
                        delegate: ItemDelegate {
                            required property string modelData
                            width: speedBox.width
                            text: modelData
                        }
                        Layout.preferredWidth: 82
                        Layout.preferredHeight: 32
                    }

                    ComboBox {
                        id: audioTrackBox
                        visible: !controls.compact
                        model: player.audioTracks
                        textRole: "label"
                        valueRole: "id"
                        enabled: count > 0
                        currentIndex: window.trackIndex(player.audioTracks, player.currentAudioTrackId)
                        onActivated: player.selectAudioTrack(currentValue)
                        Layout.preferredWidth: 148
                        Layout.preferredHeight: 32
                    }

                    Button {
                        visible: !controls.compact
                        text: "字幕"
                        Layout.preferredHeight: 32
                        onClicked: subtitleDialog.open()
                    }

                    IconToolButton {
                        text: player.muted ? "\u25cb" : "\u25cf"
                        font.pixelSize: 15
                        toolTipText: player.muted ? "取消静音" : "静音"
                        onClicked: player.toggleMuted()
                    }

                    Slider {
                        from: 0
                        to: 100
                        value: player.volume
                        Layout.preferredWidth: controls.compact ? 72 : 108
                        onMoved: player.setVolume(value)
                    }

                    IconToolButton {
                        text: "\u26f6"
                        toolTipText: window.visibility === Window.FullScreen ? "退出全屏" : "全屏"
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
                        text: "播放列表"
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
                        text: "隐藏"
                        onClicked: window.playlistPanelExpanded = false
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Button {
                        text: "添加"
                        Layout.fillWidth: true
                        onClicked: fileDialog.open()
                    }

                    Button {
                        text: "清空"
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
                            ToolTip.text: "从播放列表移除"
                            onClicked: playlist.removeIndex(playlistItem.index)
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    visible: history.count > 0
                    spacing: 8

                    Label {
                        text: "最近播放"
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
                        text: "清空最近"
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
                            ToolTip.text: "从最近播放移除"
                            onClicked: history.removeIndex(historyItem.index)
                        }
                    }
                }
            }
        }
    }
}
