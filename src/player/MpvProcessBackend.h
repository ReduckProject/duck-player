#pragma once

#include <QHash>
#include <QJsonArray>
#include <QLocalSocket>
#include <QProcess>
#include <QQueue>
#include <QTimer>

#include "IPlayerBackend.h"

class MpvProcessBackend final : public IPlayerBackend
{
    Q_OBJECT

public:
    explicit MpvProcessBackend(QObject *parent = nullptr);
    ~MpvProcessBackend() override;

    QString backendName() const override;
    bool isAvailable() const override;

    void open(const QUrl &source) override;
    void play() override;
    void pause() override;
    void stop() override;
    void seek(double seconds) override;
    void setVolume(double volume) override;
    void setMuted(bool muted) override;
    void setPlaybackRate(double rate) override;
    void setVideoWindowId(const QString &windowId) override;
    void loadSubtitle(const QUrl &source) override;
    void selectAudioTrack(const QString &trackId) override;
    void selectSubtitleTrack(const QString &trackId) override;
    void shutdown() override;

private:
    static QString findMpvExecutable();
    static QString sourceToMpvArgument(const QUrl &source);

    void startProcess(const QUrl &source);
    void connectIpc();
    void handleIpcReadyRead();
    void handleIpcLine(const QByteArray &line);
    void handleProperty(const QString &name, const QJsonValue &value);
    void updateTracks(const QJsonValue &value);
    void pollProperties();
    void sendCommand(const QJsonArray &command);
    void requestProperty(const QString &property);
    void flushQueuedCommands();
    void setStatus(PlaybackStatus status);
    void disconnectIpc();

    QProcess m_process;
    QLocalSocket m_socket;
    QTimer m_connectTimer;
    QTimer m_pollTimer;
    QQueue<QJsonArray> m_commandQueue;
    QHash<int, QString> m_pendingProperties;
    QByteArray m_readBuffer;
    QString m_mpvPath;
    QString m_ipcName;
    QString m_ipcPath;
    QString m_videoWindowId;
    QUrl m_source;
    PlaybackStatus m_status = PlaybackStatus::Stopped;
    int m_connectAttempts = 0;
    int m_nextRequestId = 1;
    double m_position = 0.0;
    double m_duration = 0.0;
    double m_volume = 80.0;
    double m_playbackRate = 1.0;
    QString m_currentAudioTrackId = QStringLiteral("auto");
    QString m_currentSubtitleTrackId = QStringLiteral("no");
    bool m_muted = false;
};
