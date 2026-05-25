#pragma once

#include <QTimer>

#include "IPlayerBackend.h"

class MockPlayerBackend final : public IPlayerBackend
{
    Q_OBJECT

public:
    explicit MockPlayerBackend(QObject *parent = nullptr);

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

private:
    void tick();
    void setStatus(PlaybackStatus status);

    QTimer m_timer;
    QUrl m_source;
    PlaybackStatus m_status = PlaybackStatus::Stopped;
    double m_position = 0.0;
    double m_duration = 180.0;
    double m_volume = 80.0;
    double m_playbackRate = 1.0;
    bool m_muted = false;
};
