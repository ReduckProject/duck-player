#pragma once

#include <QObject>
#include <QString>
#include <QUrl>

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

signals:
    void sourceChanged(const QUrl &source);
    void statusChanged(IPlayerBackend::PlaybackStatus status);
    void positionChanged(double seconds);
    void durationChanged(double seconds);
    void volumeChanged(double volume);
    void mutedChanged(bool muted);
    void playbackRateChanged(double rate);
    void errorOccurred(const QString &message);
};
