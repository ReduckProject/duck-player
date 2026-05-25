#include "MpvLibBackend.h"

#include <QByteArray>
#include <QCoreApplication>
#include <QDir>
#include <QElapsedTimer>
#include <QFileInfo>
#include <QStandardPaths>
#include <QVariantMap>
#include <QtGlobal>

#include <cstddef>
#include <cstdint>

struct mpv_node_list;
struct mpv_byte_array {
    void *data;
    size_t size;
};

struct mpv_node {
    union {
        char *string;
        int flag;
        int64_t int64;
        double double_;
        mpv_node_list *list;
        mpv_byte_array *ba;
    } u;
    int format;
};

struct mpv_node_list {
    int num;
    mpv_node *values;
    char **keys;
};

struct mpv_event_property {
    const char *name;
    int format;
    void *data;
};

struct mpv_event_end_file {
    int reason;
    int error;
    int64_t playlistEntryId;
    int64_t playlistInsertId;
    int playlistInsertNumEntries;
};

struct mpv_event {
    int event_id;
    int error;
    uint64_t reply_userdata;
    void *data;
};

namespace {
enum MpvFormat {
    MpvFormatNone = 0,
    MpvFormatString = 1,
    MpvFormatFlag = 3,
    MpvFormatInt64 = 4,
    MpvFormatDouble = 5,
    MpvFormatNode = 6,
    MpvFormatNodeArray = 7,
    MpvFormatNodeMap = 8
};

enum MpvEventId {
    MpvEventNone = 0,
    MpvEventShutdown = 1,
    MpvEventStartFile = 6,
    MpvEventEndFile = 7,
    MpvEventFileLoaded = 8,
    MpvEventPropertyChange = 22
};

enum PropertyObservation : quint64 {
    TimePosition = 1,
    Duration = 2,
    Pause = 3,
    Volume = 4,
    Mute = 5,
    Speed = 6,
    TrackList = 7,
    AudioId = 8,
    SubtitleId = 9
};

constexpr int MpvEndFileReasonEof = 0;

QVariantMap trackItem(const QString &id, const QString &label)
{
    return QVariantMap {
        { QStringLiteral("id"), id },
        { QStringLiteral("label"), label }
    };
}

const mpv_node *mapValue(const mpv_node &node, const char *key)
{
    if (node.format != MpvFormatNodeMap || !node.u.list || !node.u.list->keys) {
        return nullptr;
    }

    for (int i = 0; i < node.u.list->num; ++i) {
        if (qstrcmp(node.u.list->keys[i], key) == 0) {
            return &node.u.list->values[i];
        }
    }

    return nullptr;
}

QString nodeToString(const mpv_node *node, const QString &fallback = {})
{
    if (!node) {
        return fallback;
    }

    switch (node->format) {
    case MpvFormatString:
        return node->u.string ? QString::fromUtf8(node->u.string) : fallback;
    case MpvFormatFlag:
        return node->u.flag ? QStringLiteral("yes") : QStringLiteral("no");
    case MpvFormatInt64:
        return QString::number(node->u.int64);
    case MpvFormatDouble:
        return QString::number(node->u.double_);
    default:
        return fallback;
    }
}

QString trackIdFromNode(const mpv_node *node, const QString &fallback)
{
    const QString value = nodeToString(node, fallback);
    return value.isEmpty() ? fallback : value;
}

QString trackLabel(const mpv_node &track)
{
    const QString id = trackIdFromNode(mapValue(track, "id"), QStringLiteral("?"));
    const QString title = nodeToString(mapValue(track, "title"));
    const QString lang = nodeToString(mapValue(track, "lang"));
    const QString codec = nodeToString(mapValue(track, "codec"));

    QStringList parts;
    parts << QStringLiteral("#%1").arg(id);
    if (!title.isEmpty()) {
        parts << title;
    }
    if (!lang.isEmpty()) {
        parts << lang.toUpper();
    }
    if (!codec.isEmpty()) {
        parts << codec;
    }

    return parts.join(QStringLiteral(" - "));
}
}

bool MpvLibBackend::Api::load(const QString &fileName)
{
    if (fileName.isEmpty()) {
        return false;
    }

    library.setFileName(fileName);
    if (!library.load()) {
        return false;
    }

    create = reinterpret_cast<CreateFn>(library.resolve("mpv_create"));
    initialize = reinterpret_cast<InitializeFn>(library.resolve("mpv_initialize"));
    terminateDestroy = reinterpret_cast<TerminateDestroyFn>(library.resolve("mpv_terminate_destroy"));
    commandAsync = reinterpret_cast<CommandAsyncFn>(library.resolve("mpv_command_async"));
    setOptionString = reinterpret_cast<SetOptionStringFn>(library.resolve("mpv_set_option_string"));
    setProperty = reinterpret_cast<SetPropertyFn>(library.resolve("mpv_set_property"));
    observeProperty = reinterpret_cast<ObservePropertyFn>(library.resolve("mpv_observe_property"));
    waitEvent = reinterpret_cast<WaitEventFn>(library.resolve("mpv_wait_event"));
    errorString = reinterpret_cast<ErrorStringFn>(library.resolve("mpv_error_string"));

    if (!isLoaded()) {
        library.unload();
        return false;
    }

    return true;
}

bool MpvLibBackend::Api::isLoaded() const
{
    return library.isLoaded()
        && create
        && initialize
        && terminateDestroy
        && commandAsync
        && setOptionString
        && setProperty
        && observeProperty
        && waitEvent
        && errorString;
}

MpvLibBackend::MpvLibBackend(QObject *parent)
    : IPlayerBackend(parent)
    , m_libPath(findLibMpvLibrary())
{
    if (!m_libPath.isEmpty()) {
        m_api.load(m_libPath);
    }

    if (!m_api.isLoaded()) {
        m_api.load(QStringLiteral("mpv-2"));
    }
    if (!m_api.isLoaded()) {
        m_api.load(QStringLiteral("libmpv-2"));
    }

    m_eventTimer.setInterval(30);
    connect(&m_eventTimer, &QTimer::timeout, this, &MpvLibBackend::drainEvents);
}

MpvLibBackend::~MpvLibBackend()
{
    destroyHandle();
}

QString MpvLibBackend::backendName() const
{
    if (!isAvailable()) {
        return QStringLiteral("libmpv backend unavailable");
    }

    return QStringLiteral("libmpv dynamic backend");
}

bool MpvLibBackend::isAvailable() const
{
    return m_api.isLoaded();
}

void MpvLibBackend::open(const QUrl &source)
{
    if (source.isEmpty()) {
        return;
    }

    if (!ensureHandle()) {
        return;
    }

    m_source = source;
    m_currentAudioTrackId = QStringLiteral("auto");
    m_currentSubtitleTrackId = QStringLiteral("no");
    emit sourceChanged(m_source);
    emit audioTracksChanged(QVariantList { trackItem(QStringLiteral("auto"), QStringLiteral("Default audio")) });
    emit subtitleTracksChanged(QVariantList { trackItem(QStringLiteral("no"), QStringLiteral("No subtitles")) });
    emit currentAudioTrackChanged(m_currentAudioTrackId);
    emit currentSubtitleTrackChanged(m_currentSubtitleTrackId);

    sendCommand(QStringList {
        QStringLiteral("loadfile"),
        sourceToMpvArgument(source),
        QStringLiteral("replace")
    });
    setStatus(PlaybackStatus::Buffering);
}

void MpvLibBackend::play()
{
    if (m_source.isEmpty()) {
        emit errorOccurred(QStringLiteral("No media source selected."));
        return;
    }

    if (!ensureHandle()) {
        return;
    }

    setFlagProperty("pause", false);
}

void MpvLibBackend::pause()
{
    setFlagProperty("pause", true);
}

void MpvLibBackend::stop()
{
    sendCommand(QStringList { QStringLiteral("stop") });
    m_position = 0.0;
    emit positionChanged(m_position);
    setStatus(PlaybackStatus::Stopped);
}

void MpvLibBackend::seek(double seconds)
{
    sendCommand(QStringList {
        QStringLiteral("seek"),
        QString::number(seconds),
        QStringLiteral("absolute"),
        QStringLiteral("exact")
    });
}

void MpvLibBackend::setVolume(double volume)
{
    m_volume = qBound(0.0, volume, 100.0);
    emit volumeChanged(m_volume);
    setDoubleProperty("volume", m_volume);
}

void MpvLibBackend::setMuted(bool muted)
{
    if (m_muted == muted) {
        return;
    }

    m_muted = muted;
    emit mutedChanged(m_muted);
    setFlagProperty("mute", m_muted);
}

void MpvLibBackend::setPlaybackRate(double rate)
{
    m_playbackRate = qBound(0.25, rate, 3.0);
    emit playbackRateChanged(m_playbackRate);
    setDoubleProperty("speed", m_playbackRate);
}

void MpvLibBackend::setVideoWindowId(const QString &windowId)
{
    m_videoWindowId = windowId.trimmed();
    if (m_handle && !m_videoWindowId.isEmpty()) {
        setStringOption("wid", m_videoWindowId);
    }
}

void MpvLibBackend::loadSubtitle(const QUrl &source)
{
    if (source.isEmpty()) {
        return;
    }

    sendCommand(QStringList {
        QStringLiteral("sub-add"),
        sourceToMpvArgument(source),
        QStringLiteral("select")
    });
}

void MpvLibBackend::selectAudioTrack(const QString &trackId)
{
    m_currentAudioTrackId = trackId.isEmpty() ? QStringLiteral("auto") : trackId;
    emit currentAudioTrackChanged(m_currentAudioTrackId);
    sendCommand(QStringList {
        QStringLiteral("set_property"),
        QStringLiteral("aid"),
        m_currentAudioTrackId
    });
}

void MpvLibBackend::selectSubtitleTrack(const QString &trackId)
{
    m_currentSubtitleTrackId = trackId.isEmpty() ? QStringLiteral("no") : trackId;
    emit currentSubtitleTrackChanged(m_currentSubtitleTrackId);
    sendCommand(QStringList {
        QStringLiteral("set_property"),
        QStringLiteral("sid"),
        m_currentSubtitleTrackId
    });
}

void MpvLibBackend::shutdown()
{
    destroyHandle();
    setStatus(PlaybackStatus::Stopped);
}

QString MpvLibBackend::findLibMpvLibrary()
{
    const QString fromLibEnv = qEnvironmentVariable("DUCK_PLAYER_LIBMPV");
    const QString fromMpvEnv = qEnvironmentVariable("DUCK_PLAYER_MPV");
    const QString appDir = QCoreApplication::applicationDirPath();
    const QString mpvExecutable = QStandardPaths::findExecutable(QStringLiteral("mpv.exe"));

    QStringList candidates {
        fromLibEnv,
        QDir(appDir).absoluteFilePath(QStringLiteral("mpv-2.dll")),
        QDir(appDir).absoluteFilePath(QStringLiteral("libmpv-2.dll")),
        QDir(appDir).absoluteFilePath(QStringLiteral("mpv/mpv-2.dll")),
        QDir(appDir).absoluteFilePath(QStringLiteral("mpv/libmpv-2.dll")),
        QDir(appDir).absoluteFilePath(QStringLiteral("../mpv/mpv-2.dll")),
        QDir(appDir).absoluteFilePath(QStringLiteral("../mpv/libmpv-2.dll"))
    };

    if (!fromMpvEnv.isEmpty()) {
        candidates << QDir(QFileInfo(fromMpvEnv).absolutePath()).absoluteFilePath(QStringLiteral("mpv-2.dll"));
        candidates << QDir(QFileInfo(fromMpvEnv).absolutePath()).absoluteFilePath(QStringLiteral("libmpv-2.dll"));
    }
    if (!mpvExecutable.isEmpty()) {
        candidates << QDir(QFileInfo(mpvExecutable).absolutePath()).absoluteFilePath(QStringLiteral("mpv-2.dll"));
        candidates << QDir(QFileInfo(mpvExecutable).absolutePath()).absoluteFilePath(QStringLiteral("libmpv-2.dll"));
    }

    for (const QString &candidate : candidates) {
        const QString resolved = existingFile(candidate);
        if (!resolved.isEmpty()) {
            return resolved;
        }
    }

    return {};
}

QString MpvLibBackend::existingFile(const QString &path)
{
    if (path.isEmpty()) {
        return {};
    }

    const QFileInfo fileInfo(path);
    if (!fileInfo.exists() || !fileInfo.isFile()) {
        return {};
    }

    return fileInfo.absoluteFilePath();
}

QString MpvLibBackend::sourceToMpvArgument(const QUrl &source)
{
    if (source.isLocalFile()) {
        return source.toLocalFile();
    }

    return source.toString();
}

bool MpvLibBackend::ensureHandle()
{
    if (m_handle) {
        return true;
    }

    if (!isAvailable()) {
        emit errorOccurred(QStringLiteral("mpv-2.dll/libmpv-2.dll was not found. Install mpv, set DUCK_PLAYER_LIBMPV, or bundle mpv runtime."));
        setStatus(PlaybackStatus::Error);
        return false;
    }

    m_handle = m_api.create();
    if (!m_handle) {
        emit errorOccurred(QStringLiteral("Failed to create libmpv handle."));
        setStatus(PlaybackStatus::Error);
        return false;
    }

    setStringOption("idle", QStringLiteral("yes"));
    setStringOption("force-window", QStringLiteral("yes"));
    setStringOption("keep-open", QStringLiteral("yes"));
    setStringOption("terminal", QStringLiteral("no"));
    setStringOption("input-terminal", QStringLiteral("no"));
    setStringOption("keepaspect", QStringLiteral("yes"));
    setStringOption("volume", QString::number(m_volume));
    setStringOption("mute", m_muted ? QStringLiteral("yes") : QStringLiteral("no"));
    setStringOption("speed", QString::number(m_playbackRate));
    if (!m_videoWindowId.isEmpty()) {
        setStringOption("wid", m_videoWindowId);
    }

    const int result = m_api.initialize(m_handle);
    if (result < 0) {
        emit errorOccurred(QStringLiteral("Failed to initialize libmpv: %1").arg(errorText(result)));
        destroyHandle();
        setStatus(PlaybackStatus::Error);
        return false;
    }

    observeProperties();
    m_eventTimer.start();
    return true;
}

void MpvLibBackend::destroyHandle()
{
    m_eventTimer.stop();
    if (!m_handle) {
        return;
    }

    sendCommand(QStringList { QStringLiteral("stop") });
    sendCommand(QStringList { QStringLiteral("quit") });

    QElapsedTimer timer;
    timer.start();
    while (timer.elapsed() < 500) {
        const mpv_event *event = m_api.waitEvent(m_handle, 0.05);
        if (!event || event->event_id == MpvEventNone) {
            continue;
        }
        if (event->event_id == MpvEventShutdown) {
            break;
        }
    }

    m_api.terminateDestroy(m_handle);
    m_handle = nullptr;
}

void MpvLibBackend::observeProperties()
{
    if (!m_handle) {
        return;
    }

    m_api.observeProperty(m_handle, TimePosition, "time-pos", MpvFormatDouble);
    m_api.observeProperty(m_handle, Duration, "duration", MpvFormatDouble);
    m_api.observeProperty(m_handle, Pause, "pause", MpvFormatFlag);
    m_api.observeProperty(m_handle, Volume, "volume", MpvFormatDouble);
    m_api.observeProperty(m_handle, Mute, "mute", MpvFormatFlag);
    m_api.observeProperty(m_handle, Speed, "speed", MpvFormatDouble);
    m_api.observeProperty(m_handle, TrackList, "track-list", MpvFormatNode);
    m_api.observeProperty(m_handle, AudioId, "aid", MpvFormatNode);
    m_api.observeProperty(m_handle, SubtitleId, "sid", MpvFormatNode);
}

void MpvLibBackend::drainEvents()
{
    if (!m_handle) {
        return;
    }

    while (true) {
        const mpv_event *event = m_api.waitEvent(m_handle, 0.0);
        if (!event || event->event_id == MpvEventNone) {
            break;
        }

        handleEvent(event);
    }
}

void MpvLibBackend::handleEvent(const mpv_event *event)
{
    switch (event->event_id) {
    case MpvEventStartFile:
        setStatus(PlaybackStatus::Buffering);
        break;
    case MpvEventFileLoaded:
        setStatus(PlaybackStatus::Playing);
        break;
    case MpvEventEndFile: {
        setStatus(PlaybackStatus::Stopped);
        const auto *endFile = static_cast<const mpv_event_end_file *>(event->data);
        if (endFile && endFile->reason == MpvEndFileReasonEof) {
            emit playbackFinished();
        }
        break;
    }
    case MpvEventPropertyChange: {
        const auto *property = static_cast<const mpv_event_property *>(event->data);
        if (property) {
            handleProperty(property->name, property->format, property->data);
        }
        break;
    }
    case MpvEventShutdown:
        setStatus(PlaybackStatus::Stopped);
        break;
    default:
        break;
    }
}

void MpvLibBackend::handleProperty(const char *name, int format, void *data)
{
    if (!name || !data) {
        return;
    }

    const QByteArray propertyName(name);
    if (propertyName == "time-pos" && format == MpvFormatDouble) {
        m_position = *static_cast<double *>(data);
        emit positionChanged(m_position);
    } else if (propertyName == "duration" && format == MpvFormatDouble) {
        m_duration = *static_cast<double *>(data);
        emit durationChanged(m_duration);
    } else if (propertyName == "pause" && format == MpvFormatFlag) {
        const bool paused = *static_cast<int *>(data) != 0;
        setStatus(paused ? PlaybackStatus::Paused : PlaybackStatus::Playing);
    } else if (propertyName == "volume" && format == MpvFormatDouble) {
        m_volume = *static_cast<double *>(data);
        emit volumeChanged(m_volume);
    } else if (propertyName == "mute" && format == MpvFormatFlag) {
        m_muted = *static_cast<int *>(data) != 0;
        emit mutedChanged(m_muted);
    } else if (propertyName == "speed" && format == MpvFormatDouble) {
        m_playbackRate = *static_cast<double *>(data);
        emit playbackRateChanged(m_playbackRate);
    } else if (propertyName == "track-list" && format == MpvFormatNode) {
        updateTracks(*static_cast<mpv_node *>(data));
    } else if (propertyName == "aid" && format == MpvFormatNode) {
        m_currentAudioTrackId = trackIdFromNode(static_cast<mpv_node *>(data), QStringLiteral("auto"));
        emit currentAudioTrackChanged(m_currentAudioTrackId);
    } else if (propertyName == "sid" && format == MpvFormatNode) {
        m_currentSubtitleTrackId = trackIdFromNode(static_cast<mpv_node *>(data), QStringLiteral("no"));
        emit currentSubtitleTrackChanged(m_currentSubtitleTrackId);
    }
}

void MpvLibBackend::updateTracks(const mpv_node &node)
{
    if (node.format != MpvFormatNodeArray || !node.u.list) {
        return;
    }

    QVariantList audioTracks {
        trackItem(QStringLiteral("auto"), QStringLiteral("Default audio"))
    };
    QVariantList subtitleTracks {
        trackItem(QStringLiteral("no"), QStringLiteral("No subtitles"))
    };

    for (int i = 0; i < node.u.list->num; ++i) {
        const mpv_node &track = node.u.list->values[i];
        if (track.format != MpvFormatNodeMap) {
            continue;
        }

        const QString id = trackIdFromNode(mapValue(track, "id"), {});
        const QString type = nodeToString(mapValue(track, "type"));
        if (id.isEmpty()) {
            continue;
        }

        if (type == QStringLiteral("audio")) {
            audioTracks.append(trackItem(id, trackLabel(track)));
        } else if (type == QStringLiteral("sub")) {
            subtitleTracks.append(trackItem(id, trackLabel(track)));
        }
    }

    emit audioTracksChanged(audioTracks);
    emit subtitleTracksChanged(subtitleTracks);
}

void MpvLibBackend::sendCommand(const QStringList &command)
{
    if (!m_handle || command.isEmpty()) {
        return;
    }

    QVector<QByteArray> encodedCommand;
    encodedCommand.reserve(command.size());
    for (const QString &argument : command) {
        encodedCommand.append(argument.toUtf8());
    }

    QVector<const char *> arguments;
    arguments.reserve(encodedCommand.size() + 1);
    for (const QByteArray &argument : std::as_const(encodedCommand)) {
        arguments.append(argument.constData());
    }
    arguments.append(nullptr);

    const int result = m_api.commandAsync(m_handle, 0, arguments.data());
    if (result < 0) {
        emit errorOccurred(QStringLiteral("libmpv command failed: %1").arg(errorText(result)));
    }
}

void MpvLibBackend::setFlagProperty(const char *name, bool value)
{
    if (!m_handle) {
        return;
    }

    int flag = value ? 1 : 0;
    const int result = m_api.setProperty(m_handle, name, MpvFormatFlag, &flag);
    if (result < 0) {
        emit errorOccurred(QStringLiteral("libmpv property update failed: %1").arg(errorText(result)));
    }
}

void MpvLibBackend::setDoubleProperty(const char *name, double value)
{
    if (!m_handle) {
        return;
    }

    const int result = m_api.setProperty(m_handle, name, MpvFormatDouble, &value);
    if (result < 0) {
        emit errorOccurred(QStringLiteral("libmpv property update failed: %1").arg(errorText(result)));
    }
}

void MpvLibBackend::setStringOption(const char *name, const QString &value)
{
    if (!m_handle) {
        return;
    }

    const QByteArray encodedValue = value.toUtf8();
    const int result = m_api.setOptionString(m_handle, name, encodedValue.constData());
    if (result < 0) {
        emit errorOccurred(QStringLiteral("libmpv option update failed: %1").arg(errorText(result)));
    }
}

void MpvLibBackend::setStatus(PlaybackStatus status)
{
    if (m_status == status) {
        return;
    }

    m_status = status;
    emit statusChanged(m_status);
}

QString MpvLibBackend::errorText(int result) const
{
    if (!m_api.errorString) {
        return QString::number(result);
    }

    return QString::fromUtf8(m_api.errorString(result));
}
