#pragma once

#include <QObject>
#include <QString>
#include <QTimer>
#include <QUrl>
#include <QVariantList>

#include "IPlayerBackend.h"

class PlayerController final : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString backendName READ backendName CONSTANT)
    Q_PROPERTY(QString source READ source NOTIFY sourceChanged)
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)
    Q_PROPERTY(double position READ position NOTIFY positionChanged)
    Q_PROPERTY(double duration READ duration NOTIFY durationChanged)
    Q_PROPERTY(double volume READ volume WRITE setVolume NOTIFY volumeChanged)
    Q_PROPERTY(bool muted READ muted WRITE setMuted NOTIFY mutedChanged)
    Q_PROPERTY(double playbackRate READ playbackRate WRITE setPlaybackRate NOTIFY playbackRateChanged)
    Q_PROPERTY(QVariantList audioTracks READ audioTracks NOTIFY audioTracksChanged)
    Q_PROPERTY(QVariantList subtitleTracks READ subtitleTracks NOTIFY subtitleTracksChanged)
    Q_PROPERTY(QString currentAudioTrackId READ currentAudioTrackId NOTIFY currentAudioTrackChanged)
    Q_PROPERTY(QString currentSubtitleTrackId READ currentSubtitleTrackId NOTIFY currentSubtitleTrackChanged)
    Q_PROPERTY(QString errorMessage READ errorMessage NOTIFY errorMessageChanged)

public:
    explicit PlayerController(IPlayerBackend *backend, QObject *parent = nullptr);
    ~PlayerController() override;

    QString backendName() const;
    QString source() const;
    QString status() const;
    double position() const;
    double duration() const;
    double volume() const;
    bool muted() const;
    double playbackRate() const;
    QVariantList audioTracks() const;
    QVariantList subtitleTracks() const;
    QString currentAudioTrackId() const;
    QString currentSubtitleTrackId() const;
    QString errorMessage() const;

    Q_INVOKABLE void open(const QString &source);
    Q_INVOKABLE void play();
    Q_INVOKABLE void pause();
    Q_INVOKABLE void playPause();
    Q_INVOKABLE void stop();
    Q_INVOKABLE void seek(double seconds);
    Q_INVOKABLE void seekRelative(double seconds);
    Q_INVOKABLE void setVolume(double volume);
    Q_INVOKABLE void setMuted(bool muted);
    Q_INVOKABLE void toggleMuted();
    Q_INVOKABLE void setPlaybackRate(double rate);
    Q_INVOKABLE void setVideoWindowId(const QString &windowId);
    Q_INVOKABLE void loadSubtitle(const QString &source);
    Q_INVOKABLE void selectAudioTrack(const QString &trackId);
    Q_INVOKABLE void selectSubtitleTrack(const QString &trackId);
    Q_INVOKABLE void shutdown();
    Q_INVOKABLE QString formatTime(double seconds) const;

signals:
    void sourceChanged();
    void statusChanged();
    void positionChanged();
    void durationChanged();
    void volumeChanged();
    void mutedChanged();
    void playbackRateChanged();
    void audioTracksChanged();
    void subtitleTracksChanged();
    void currentAudioTrackChanged();
    void currentSubtitleTrackChanged();
    void playbackFinished();
    void errorMessageChanged();

private:
    static QString statusToString(IPlayerBackend::PlaybackStatus status);
    static QString resumeKey(const QUrl &source);

    void loadPlaybackSettings();
    void savePlaybackSettings() const;
    void restoreResumePosition(const QUrl &source);
    void saveResumePosition() const;
    void clearResumePosition(const QUrl &source) const;

    IPlayerBackend *m_backend = nullptr;
    QTimer m_resumeSaveTimer;
    QUrl m_source;
    IPlayerBackend::PlaybackStatus m_status = IPlayerBackend::PlaybackStatus::Stopped;
    double m_position = 0.0;
    double m_duration = 0.0;
    double m_volume = 80.0;
    bool m_muted = false;
    double m_playbackRate = 1.0;
    QVariantList m_audioTracks;
    QVariantList m_subtitleTracks;
    QString m_currentAudioTrackId = QStringLiteral("auto");
    QString m_currentSubtitleTrackId = QStringLiteral("no");
    QString m_errorMessage;
    bool m_shutdown = false;
};
