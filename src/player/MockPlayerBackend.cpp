#include "MockPlayerBackend.h"

#include <QVariantMap>
#include <QtGlobal>

namespace {
QVariantMap trackItem(const QString &id, const QString &label)
{
    return QVariantMap {
        { QStringLiteral("id"), id },
        { QStringLiteral("label"), label }
    };
}
}

MockPlayerBackend::MockPlayerBackend(QObject *parent)
    : IPlayerBackend(parent)
{
    m_timer.setInterval(250);
    connect(&m_timer, &QTimer::timeout, this, &MockPlayerBackend::tick);
}

QString MockPlayerBackend::backendName() const
{
    return QStringLiteral("Mock backend");
}

bool MockPlayerBackend::isAvailable() const
{
    return true;
}

void MockPlayerBackend::open(const QUrl &source)
{
    m_source = source;
    m_position = 0.0;
    m_duration = 180.0;

    emit sourceChanged(m_source);
    emit positionChanged(m_position);
    emit durationChanged(m_duration);
    emit audioTracksChanged(QVariantList {
        trackItem(QStringLiteral("auto"), QStringLiteral("Default audio"))
    });
    emit subtitleTracksChanged(QVariantList {
        trackItem(QStringLiteral("no"), QStringLiteral("No subtitles"))
    });
    emit currentAudioTrackChanged(QStringLiteral("auto"));
    emit currentSubtitleTrackChanged(QStringLiteral("no"));
    setStatus(PlaybackStatus::Paused);
}

void MockPlayerBackend::play()
{
    if (m_source.isEmpty()) {
        emit errorOccurred(QStringLiteral("No media source selected."));
        return;
    }

    setStatus(PlaybackStatus::Playing);
    m_timer.start();
}

void MockPlayerBackend::pause()
{
    m_timer.stop();
    setStatus(PlaybackStatus::Paused);
}

void MockPlayerBackend::stop()
{
    m_timer.stop();
    m_position = 0.0;
    emit positionChanged(m_position);
    setStatus(PlaybackStatus::Stopped);
}

void MockPlayerBackend::seek(double seconds)
{
    m_position = qBound(0.0, seconds, m_duration);
    emit positionChanged(m_position);
}

void MockPlayerBackend::setVolume(double volume)
{
    m_volume = qBound(0.0, volume, 100.0);
    emit volumeChanged(m_volume);
}

void MockPlayerBackend::setMuted(bool muted)
{
    if (m_muted == muted) {
        return;
    }

    m_muted = muted;
    emit mutedChanged(m_muted);
}

void MockPlayerBackend::setPlaybackRate(double rate)
{
    m_playbackRate = qBound(0.25, rate, 3.0);
    emit playbackRateChanged(m_playbackRate);
}

void MockPlayerBackend::setVideoWindowId(const QString &windowId)
{
    Q_UNUSED(windowId)
}

void MockPlayerBackend::loadSubtitle(const QUrl &source)
{
    Q_UNUSED(source)
}

void MockPlayerBackend::selectAudioTrack(const QString &trackId)
{
    emit currentAudioTrackChanged(trackId);
}

void MockPlayerBackend::selectSubtitleTrack(const QString &trackId)
{
    emit currentSubtitleTrackChanged(trackId);
}

void MockPlayerBackend::tick()
{
    if (m_status != PlaybackStatus::Playing) {
        return;
    }

    m_position += 0.25 * m_playbackRate;
    if (m_position >= m_duration) {
        m_position = m_duration;
        emit positionChanged(m_position);
        m_timer.stop();
        setStatus(PlaybackStatus::Stopped);
        emit playbackFinished();
        return;
    }

    emit positionChanged(m_position);
}

void MockPlayerBackend::setStatus(PlaybackStatus status)
{
    if (m_status == status) {
        return;
    }

    m_status = status;
    emit statusChanged(m_status);
}
