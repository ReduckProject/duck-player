#include "PlayerController.h"

#include <QByteArray>
#include <QSettings>
#include <QTimer>
#include <QtGlobal>

PlayerController::PlayerController(IPlayerBackend *backend, QObject *parent)
    : QObject(parent)
    , m_backend(backend)
{
    Q_ASSERT(m_backend);
    loadPlaybackSettings();

    connect(m_backend, &IPlayerBackend::sourceChanged, this, [this](const QUrl &source) {
        m_source = source;
        emit sourceChanged();
        restoreResumePosition(m_source);
    });

    connect(m_backend, &IPlayerBackend::statusChanged, this, [this](IPlayerBackend::PlaybackStatus status) {
        m_status = status;
        emit statusChanged();
    });

    connect(m_backend, &IPlayerBackend::positionChanged, this, [this](double seconds) {
        m_position = seconds;
        emit positionChanged();
    });

    connect(m_backend, &IPlayerBackend::durationChanged, this, [this](double seconds) {
        m_duration = seconds;
        emit durationChanged();
    });

    connect(m_backend, &IPlayerBackend::volumeChanged, this, [this](double volume) {
        m_volume = volume;
        emit volumeChanged();
        savePlaybackSettings();
    });

    connect(m_backend, &IPlayerBackend::mutedChanged, this, [this](bool muted) {
        m_muted = muted;
        emit mutedChanged();
        savePlaybackSettings();
    });

    connect(m_backend, &IPlayerBackend::playbackRateChanged, this, [this](double rate) {
        m_playbackRate = rate;
        emit playbackRateChanged();
        savePlaybackSettings();
    });

    connect(m_backend, &IPlayerBackend::audioTracksChanged, this, [this](const QVariantList &tracks) {
        m_audioTracks = tracks;
        emit audioTracksChanged();
    });

    connect(m_backend, &IPlayerBackend::subtitleTracksChanged, this, [this](const QVariantList &tracks) {
        m_subtitleTracks = tracks;
        emit subtitleTracksChanged();
    });

    connect(m_backend, &IPlayerBackend::currentAudioTrackChanged, this, [this](const QString &trackId) {
        m_currentAudioTrackId = trackId;
        emit currentAudioTrackChanged();
    });

    connect(m_backend, &IPlayerBackend::currentSubtitleTrackChanged, this, [this](const QString &trackId) {
        m_currentSubtitleTrackId = trackId;
        emit currentSubtitleTrackChanged();
    });

    connect(m_backend, &IPlayerBackend::playbackFinished, this, &PlayerController::playbackFinished);

    connect(m_backend, &IPlayerBackend::errorOccurred, this, [this](const QString &message) {
        m_errorMessage = message;
        emit errorMessageChanged();
    });

    m_resumeSaveTimer.setInterval(5000);
    connect(&m_resumeSaveTimer, &QTimer::timeout, this, &PlayerController::saveResumePosition);
    m_resumeSaveTimer.start();

    m_backend->setVolume(m_volume);
    m_backend->setMuted(m_muted);
    m_backend->setPlaybackRate(m_playbackRate);
}

PlayerController::~PlayerController()
{
    shutdown();
}

QString PlayerController::backendName() const
{
    return m_backend->backendName();
}

QString PlayerController::source() const
{
    return m_source.toDisplayString();
}

QString PlayerController::status() const
{
    return statusToString(m_status);
}

double PlayerController::position() const
{
    return m_position;
}

double PlayerController::duration() const
{
    return m_duration;
}

double PlayerController::volume() const
{
    return m_volume;
}

bool PlayerController::muted() const
{
    return m_muted;
}

double PlayerController::playbackRate() const
{
    return m_playbackRate;
}

QVariantList PlayerController::audioTracks() const
{
    return m_audioTracks;
}

QVariantList PlayerController::subtitleTracks() const
{
    return m_subtitleTracks;
}

QString PlayerController::currentAudioTrackId() const
{
    return m_currentAudioTrackId;
}

QString PlayerController::currentSubtitleTrackId() const
{
    return m_currentSubtitleTrackId;
}

QString PlayerController::errorMessage() const
{
    return m_errorMessage;
}

void PlayerController::open(const QString &source)
{
    if (source.trimmed().isEmpty()) {
        return;
    }

    const QUrl url = QUrl::fromUserInput(source);
    m_backend->open(url);
}

void PlayerController::play()
{
    m_backend->play();
}

void PlayerController::pause()
{
    m_backend->pause();
}

void PlayerController::playPause()
{
    if (m_status == IPlayerBackend::PlaybackStatus::Playing) {
        pause();
        return;
    }

    play();
}

void PlayerController::stop()
{
    m_backend->stop();
    clearResumePosition(m_source);
}

void PlayerController::seek(double seconds)
{
    m_backend->seek(seconds);
}

void PlayerController::seekRelative(double seconds)
{
    seek(m_position + seconds);
}

void PlayerController::setVolume(double volume)
{
    m_backend->setVolume(volume);
}

void PlayerController::setMuted(bool muted)
{
    m_backend->setMuted(muted);
}

void PlayerController::toggleMuted()
{
    setMuted(!m_muted);
}

void PlayerController::setPlaybackRate(double rate)
{
    m_backend->setPlaybackRate(rate);
}

void PlayerController::setVideoWindowId(const QString &windowId)
{
    m_backend->setVideoWindowId(windowId);
}

void PlayerController::loadSubtitle(const QString &source)
{
    if (source.trimmed().isEmpty()) {
        return;
    }

    m_backend->loadSubtitle(QUrl::fromUserInput(source));
}

void PlayerController::selectAudioTrack(const QString &trackId)
{
    m_backend->selectAudioTrack(trackId);
}

void PlayerController::selectSubtitleTrack(const QString &trackId)
{
    m_backend->selectSubtitleTrack(trackId);
}

void PlayerController::shutdown()
{
    if (m_shutdown) {
        return;
    }

    m_shutdown = true;
    m_resumeSaveTimer.stop();
    saveResumePosition();
    m_backend->shutdown();
}

QString PlayerController::formatTime(double seconds) const
{
    if (seconds < 0.0) {
        seconds = 0.0;
    }

    const int totalSeconds = static_cast<int>(seconds);
    const int hours = totalSeconds / 3600;
    const int minutes = (totalSeconds % 3600) / 60;
    const int remainingSeconds = totalSeconds % 60;

    if (hours > 0) {
        return QStringLiteral("%1:%2:%3")
            .arg(hours)
            .arg(minutes, 2, 10, QLatin1Char('0'))
            .arg(remainingSeconds, 2, 10, QLatin1Char('0'));
    }

    return QStringLiteral("%1:%2")
        .arg(minutes)
        .arg(remainingSeconds, 2, 10, QLatin1Char('0'));
}

QString PlayerController::statusToString(IPlayerBackend::PlaybackStatus status)
{
    switch (status) {
    case IPlayerBackend::PlaybackStatus::Stopped:
        return QStringLiteral("Stopped");
    case IPlayerBackend::PlaybackStatus::Playing:
        return QStringLiteral("Playing");
    case IPlayerBackend::PlaybackStatus::Paused:
        return QStringLiteral("Paused");
    case IPlayerBackend::PlaybackStatus::Buffering:
        return QStringLiteral("Buffering");
    case IPlayerBackend::PlaybackStatus::Error:
        return QStringLiteral("Error");
    }

    return QStringLiteral("Unknown");
}

QString PlayerController::resumeKey(const QUrl &source)
{
    return QString::fromLatin1(source.toString().toUtf8().toBase64(
        QByteArray::Base64UrlEncoding | QByteArray::OmitTrailingEquals));
}

void PlayerController::loadPlaybackSettings()
{
    QSettings settings;
    settings.beginGroup(QStringLiteral("playback"));
    m_volume = qBound(0.0, settings.value(QStringLiteral("volume"), m_volume).toDouble(), 100.0);
    m_muted = settings.value(QStringLiteral("muted"), m_muted).toBool();
    m_playbackRate = qBound(0.25, settings.value(QStringLiteral("playbackRate"), m_playbackRate).toDouble(), 3.0);
    settings.endGroup();
}

void PlayerController::savePlaybackSettings() const
{
    QSettings settings;
    settings.beginGroup(QStringLiteral("playback"));
    settings.setValue(QStringLiteral("volume"), m_volume);
    settings.setValue(QStringLiteral("muted"), m_muted);
    settings.setValue(QStringLiteral("playbackRate"), m_playbackRate);
    settings.endGroup();
}

void PlayerController::restoreResumePosition(const QUrl &source)
{
    if (source.isEmpty()) {
        return;
    }

    QSettings settings;
    settings.beginGroup(QStringLiteral("resume"));
    const double resumePosition = settings.value(resumeKey(source), 0.0).toDouble();
    settings.endGroup();

    if (resumePosition < 5.0) {
        return;
    }

    QTimer::singleShot(150, this, [this, source, resumePosition]() {
        if (m_source == source) {
            seek(resumePosition);
        }
    });
}

void PlayerController::saveResumePosition() const
{
    if (m_source.isEmpty() || m_duration <= 0.0) {
        return;
    }

    QSettings settings;
    settings.beginGroup(QStringLiteral("resume"));
    const QString key = resumeKey(m_source);

    if (m_position < 5.0 || m_position > m_duration - 5.0) {
        settings.remove(key);
    } else {
        settings.setValue(key, m_position);
    }

    settings.endGroup();
}

void PlayerController::clearResumePosition(const QUrl &source) const
{
    if (source.isEmpty()) {
        return;
    }

    QSettings settings;
    settings.beginGroup(QStringLiteral("resume"));
    settings.remove(resumeKey(source));
    settings.endGroup();
}
