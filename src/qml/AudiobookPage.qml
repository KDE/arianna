// SPDX-FileCopyrightText: none
// SPDX-License-Identifier: LGPL-2.1-only OR LGPL-3.0-only OR LicenseRef-KDE-Accepted-LGPL

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtMultimedia
import org.kde.arianna
import org.kde.ki18n
import org.kde.kirigami as Kirigami
import org.kde.kirigami.platform as Platform
import org.kde.kirigamiaddons.delegates as Delegates

Kirigami.ScrollablePage {
    id: root

    required property string filename
    required property var entry
    required property BookListModel library
    required property real initialPosition

    readonly property bool hideSidebar: true
    readonly property bool compact: width < Kirigami.Units.gridUnit * 36
    readonly property url coverSource: entry.thumbnail ? Navigation.bookUrl(entry.thumbnail) : ""
    readonly property string author: entry.author?.join(", ") ?? ""
    readonly property var chapters: Navigation.audiobookChapters(filename)
    readonly property bool playing: player.playbackState === MediaPlayer.PlayingState
    readonly property bool ready: player.duration > 0 && player.error === MediaPlayer.NoError
    readonly property int progress: ready ? Math.round(100 * player.position / player.duration) : 0
    readonly property int activeChapter: {
        for (let i = root.chapters.length - 1; i >= 0; --i) {
            if (player.position >= root.chapters[i].start) {
                return i;
            }
        }
        return -1;
    }

    property bool restored: false
    property bool positionChangedByUser: false
    property real savedPosition: initialPosition

    function updateMpris(): void {
        Mpris2.setPlayer(player, output, root.title, root.author, root.coverSource);
    }

    title: entry.title
    Kirigami.ColumnView.fillWidth: true
    Kirigami.ColumnView.reservedSpace: 0

    function formatTime(milliseconds): string {
        const seconds = Math.max(0, Math.floor(milliseconds / 1000));
        const minutes = Math.floor(seconds / 60);
        const hours = Math.floor(minutes / 60);
        const secondText = String(seconds % 60).padStart(2, "0");
        return hours > 0
            ? KI18n.i18nc("hours, minutes, seconds", "%1:%2:%3", hours, String(minutes % 60).padStart(2, "0"), secondText)
            : KI18n.i18nc("minutes, seconds", "%1:%2", minutes, secondText);
    }

    function restorePosition(): void {
        if (root.restored || player.mediaStatus !== MediaPlayer.LoadedMedia || !player.seekable) {
            return;
        }
        root.restored = true;
        if (root.initialPosition > 0 && root.initialPosition < player.duration) {
            player.position = root.initialPosition;
        }
    }

    function seek(position): void {
        if (root.ready && player.seekable) {
            root.positionChangedByUser = true;
            player.position = Math.max(0, Math.min(position, player.duration));
        }
    }

    function savePosition(): void {
        if (!root.ready || !root.positionChangedByUser || root.savedPosition === player.position) {
            return;
        }
        root.savedPosition = player.position;
        root.library.setBookData(root.filename, "currentLocation", String(root.savedPosition));
        root.library.setBookData(root.filename, "currentProgress", String(root.progress));
    }

    Component.onCompleted: root.updateMpris()
    Component.onDestruction: {
        root.savePosition();
        Mpris2.clearPlayer(player);
    }

    onTitleChanged: root.updateMpris()
    onAuthorChanged: root.updateMpris()
    onCoverSourceChanged: root.updateMpris()

    MediaPlayer {
        id: player

        source: Navigation.bookUrl(root.filename)
        audioOutput: AudioOutput {
            id: output
        }

        onMediaStatusChanged: Qt.callLater(root.restorePosition)
        onSeekableChanged: Qt.callLater(root.restorePosition)
        onPlaybackStateChanged: {
            if (root.playing) {
                root.positionChangedByUser = true;
            } else {
                root.savePosition();
            }
        }
    }

    Timer {
        interval: 5000
        repeat: true
        running: root.playing
        onTriggered: root.savePosition()
    }

    Kirigami.Action {
        id: playPause
        text: root.playing ? KI18n.i18nc("@action:button", "Pause") : KI18n.i18nc("@action:button", "Play")
        icon.name: root.playing ? "media-playback-pause" : "media-playback-start"
        enabled: root.ready
        onTriggered: {
            if (root.playing) {
                player.pause();
            } else {
                player.play();
            }
        }
    }

    onBackRequested: event => {
        event.accepted = true;
        root.savePosition();
        root.Kirigami.PageStack.pop();
    }

    GridLayout {
        width: root.availableWidth
        columns: root.compact ? 1 : 2
        columnSpacing: Kirigami.Units.gridUnit * 2
        rowSpacing: Kirigami.Units.largeSpacing * 2

        ColumnLayout {
            Layout.alignment: Qt.AlignTop | Qt.AlignHCenter
            Layout.fillWidth: false
            Layout.preferredWidth: Kirigami.Units.gridUnit * 13
            Layout.maximumWidth: Math.min(root.availableWidth, Kirigami.Units.gridUnit * 13)
            spacing: Kirigami.Units.largeSpacing

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: width

                Image {
                    id: cover

                    anchors.fill: parent
                    source: root.coverSource
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    sourceSize.width: width * Screen.devicePixelRatio
                    sourceSize.height: height * Screen.devicePixelRatio
                }

                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: parent.width / 2
                    height: width
                    source: "audio-mp4"
                    visible: cover.status !== Image.Ready
                }
            }

            Kirigami.Heading {
                Layout.fillWidth: true
                level: 1
                font.bold: true
                text: root.title
                wrapMode: Text.Wrap
            }

            QQC2.Label {
                Layout.fillWidth: true
                visible: text.length > 0
                text: root.author
                opacity: 0.75
                wrapMode: Text.Wrap
            }

            QQC2.ProgressBar {
                Layout.fillWidth: true
                from: 0
                to: 100
                value: root.progress
                Accessible.name: KI18n.i18n("Listening progress")
            }

            QQC2.Label {
                Layout.fillWidth: true
                visible: root.ready
                text: KI18n.i18nc("audiobook time remaining and total duration", "%1 left · %2 total",
                    root.formatTime(player.duration - player.position), root.formatTime(player.duration))
                wrapMode: Text.Wrap
            }

            QQC2.Button {
                Layout.alignment: Qt.AlignHCenter
                action: playPause
                highlighted: true
            }

            Kirigami.InlineMessage {
                Layout.fillWidth: true
                visible: player.error !== MediaPlayer.NoError
                type: Kirigami.MessageType.Error
                text: KI18n.i18n("Could not play this audiobook. %1", player.errorString)
            }
        }

        ColumnLayout {
            Layout.alignment: Qt.AlignTop
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Heading {
                level: 2
                text: KI18n.i18nc("@title", "Chapters")
            }

            QQC2.Label {
                Layout.fillWidth: true
                visible: root.chapters.length === 0
                text: KI18n.i18n("No chapter markers available.")
                wrapMode: Text.Wrap
                opacity: 0.75
            }

            Repeater {
                model: root.chapters

                Delegates.RoundedItemDelegate {
                    id: chapterDelegate

                    required property int index
                    required property var modelData

                    readonly property string chapterTitle: modelData.title
                        || KI18n.i18nc("@item", "Chapter %1", index + 1)

                    Layout.fillWidth: true
                    enabled: root.ready && player.seekable
                    highlighted: index === root.activeChapter
                    Accessible.name: chapterTitle
                    onClicked: {
                        root.seek(chapterDelegate.modelData.start);
                        player.play();
                    }

                    contentItem: RowLayout {
                        spacing: Kirigami.Units.smallSpacing

                        QQC2.Label {
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 2
                            text: chapterDelegate.index + 1
                            opacity: 0.65
                        }

                        QQC2.Label {
                            Layout.fillWidth: true
                            text: chapterDelegate.chapterTitle
                            elide: Text.ElideRight
                        }

                        QQC2.Label {
                            text: root.formatTime(chapterDelegate.modelData.duration)
                            opacity: 0.75
                        }
                    }
                }
            }
        }
    }

    footer: QQC2.ToolBar {
        leftPadding: Kirigami.Units.smallSpacing
        rightPadding: Kirigami.Units.smallSpacing

        contentItem: GridLayout {
            columns: root.compact ? 1 : 2
            columnSpacing: Kirigami.Units.largeSpacing

            RowLayout {
                Layout.alignment: Qt.AlignHCenter

                QQC2.ToolButton {
                    text: KI18n.i18nc("@action:button", "Back 15 seconds")
                    icon.name: "media-seek-backward"
                    display: QQC2.AbstractButton.IconOnly
                    enabled: root.ready && player.seekable
                    onClicked: root.seek(player.position - 15000)

                    QQC2.ToolTip.visible: hovered || visualFocus
                    QQC2.ToolTip.text: text
                    QQC2.ToolTip.delay: Platform.Units.toolTipDelay
                }

                QQC2.ToolButton {
                    action: playPause
                    display: QQC2.AbstractButton.IconOnly

                    QQC2.ToolTip.visible: hovered || visualFocus
                    QQC2.ToolTip.text: text
                    QQC2.ToolTip.delay: Platform.Units.toolTipDelay
                }

                QQC2.ToolButton {
                    text: KI18n.i18nc("@action:button", "Forward 30 seconds")
                    icon.name: "media-seek-forward"
                    display: QQC2.AbstractButton.IconOnly
                    enabled: root.ready && player.seekable
                    onClicked: root.seek(player.position + 30000)

                    QQC2.ToolTip.visible: hovered || visualFocus
                    QQC2.ToolTip.text: text
                    QQC2.ToolTip.delay: Platform.Units.toolTipDelay
                }
            }

            RowLayout {
                Layout.fillWidth: true

                QQC2.Label {
                    text: root.formatTime(seekSlider.pressed ? seekSlider.position * player.duration : player.position)
                }

                QQC2.Slider {
                    id: seekSlider

                    Layout.fillWidth: true
                    Accessible.name: KI18n.i18n("Playback position")
                    enabled: root.ready && player.seekable
                    from: 0
                    to: player.duration
                    value: player.position
                    live: false
                    onMoved: if (!pressed) {
                        root.seek(value);
                    }
                    onPressedChanged: if (!pressed) {
                        root.seek(position * to);
                    }
                }

                QQC2.Label {
                    text: root.formatTime(player.duration)
                }

                QQC2.ToolButton {
                    id: speedButton

                    text: KI18n.i18nc("@action:button", "Playback speed")
                    icon.name: "speedometer"
                    display: QQC2.AbstractButton.IconOnly
                    checkable: true
                    checked: speedMenu.opened
                    onClicked: speedMenu.open()

                    QQC2.Menu {
                        id: speedMenu

                        y: -implicitHeight

                        Repeater {
                            model: [0.75, 1, 1.25, 1.5, 1.75, 2]

                            QQC2.MenuItem {
                                required property real modelData

                                text: KI18n.i18nc("@item:inmenu playback speed multiplier", "%1×", modelData)
                                checkable: true
                                checked: player.playbackRate === modelData
                                onTriggered: player.playbackRate = modelData
                            }
                        }
                    }

                    QQC2.ToolTip.visible: hovered || visualFocus
                    QQC2.ToolTip.text: text
                    QQC2.ToolTip.delay: Platform.Units.toolTipDelay
                }

                QQC2.ToolButton {
                    text: output.muted ? KI18n.i18nc("@action:button", "Unmute") : KI18n.i18nc("@action:button", "Mute")
                    icon.name: output.muted ? "audio-volume-muted" : "audio-volume-high"
                    display: QQC2.AbstractButton.IconOnly
                    onClicked: output.muted = !output.muted

                    QQC2.ToolTip.visible: hovered || visualFocus
                    QQC2.ToolTip.text: text
                    QQC2.ToolTip.delay: Platform.Units.toolTipDelay
                }
            }
        }
    }
}
