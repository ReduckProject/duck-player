#pragma once

#include <QObject>
#include <QString>
#include <QUrl>
#include <QVariantList>

class IPlayerBackend : public QObject
{
    Q_OBJECT

public:
    enum class PlaybackStatus {
        Stopped,
        Playing,
        Paused,
        Buffering,
        Error
    };
    Q_ENUM(PlaybackStatus)

    explicit IPlayerBackend(QObject *parent = nullptr)
        : QObject(parent)
    {
    }

    ~IPlayerBackend() override = default;

    virtual QString backendName() const = 0;
    virtual bool isAvailable() const = 0;

    virtual void open(const QUrl &source) = 0;
    virtual void play() = 0;
    virtual void pause() = 0;
    virtual void stop() = 0;
    virtual void seek(double seconds) = 0;
    virtual void setVolume(double volume) = 0;
    virtual void setMuted(bool muted) = 0;
    virtual void setPlaybackRate(double rate) = 0;
    virtual void setVideoWindowId(const QString &windowId) = 0;
    virtual void loadSubtitle(const QUrl &source) = 0;
    virtual void selectAudioTrack(const QString &trackId) = 0;
    virtual void selectSubtitleTrack(const QString &trackId) = 0;
    virtual void shutdown()
    {
        stop();
    }

signals:
    void sourceChanged(const QUrl &source);
    void statusChanged(IPlayerBackend::PlaybackStatus status);
    void positionChanged(double seconds);
    void durationChanged(double seconds);
    void volumeChanged(double volume);
    void mutedChanged(bool muted);
    void playbackRateChanged(double rate);
    void audioTracksChanged(const QVariantList &tracks);
    void subtitleTracksChanged(const QVariantList &tracks);
    void currentAudioTrackChanged(const QString &trackId);
    void currentSubtitleTrackChanged(const QString &trackId);
    void playbackFinished();
    void errorOccurred(const QString &message);
};
