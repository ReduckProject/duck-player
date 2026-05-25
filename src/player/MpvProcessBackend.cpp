#include "MpvProcessBackend.h"

#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <QtGlobal>

namespace {
constexpr int MaxIpcConnectAttempts = 40;
constexpr int IpcConnectIntervalMs = 100;
constexpr int PollIntervalMs = 500;
}

MpvProcessBackend::MpvProcessBackend(QObject *parent)
    : IPlayerBackend(parent)
    , m_mpvPath(findMpvExecutable())
{
    m_process.setProcessChannelMode(QProcess::MergedChannels);

    connect(&m_process, &QProcess::started, this, &MpvProcessBackend::connectIpc);
    connect(&m_process, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            emit errorOccurred(QStringLiteral("Failed to start mpv: %1").arg(m_mpvPath));
        }
        setStatus(PlaybackStatus::Error);
    });
    connect(&m_process, &QProcess::finished, this, [this]() {
        disconnectIpc();
        setStatus(PlaybackStatus::Stopped);
    });

    m_connectTimer.setInterval(IpcConnectIntervalMs);
    connect(&m_connectTimer, &QTimer::timeout, this, &MpvProcessBackend::connectIpc);

    m_pollTimer.setInterval(PollIntervalMs);
    connect(&m_pollTimer, &QTimer::timeout, this, &MpvProcessBackend::pollProperties);

    connect(&m_socket, &QLocalSocket::connected, this, [this]() {
        m_connectTimer.stop();
        flushQueuedCommands();
        sendCommand(QJsonArray { QStringLiteral("observe_property"), 1, QStringLiteral("time-pos") });
        sendCommand(QJsonArray { QStringLiteral("observe_property"), 2, QStringLiteral("duration") });
        sendCommand(QJsonArray { QStringLiteral("observe_property"), 3, QStringLiteral("pause") });
        sendCommand(QJsonArray { QStringLiteral("observe_property"), 4, QStringLiteral("volume") });
        sendCommand(QJsonArray { QStringLiteral("observe_property"), 5, QStringLiteral("mute") });
        sendCommand(QJsonArray { QStringLiteral("observe_property"), 6, QStringLiteral("speed") });
        m_pollTimer.start();
    });
    connect(&m_socket, &QLocalSocket::readyRead, this, &MpvProcessBackend::handleIpcReadyRead);
}

MpvProcessBackend::~MpvProcessBackend()
{
    disconnectIpc();
    if (m_process.state() != QProcess::NotRunning) {
        sendCommand(QJsonArray { QStringLiteral("quit") });
        m_process.waitForFinished(1000);
    }
    if (m_process.state() != QProcess::NotRunning) {
        m_process.kill();
        m_process.waitForFinished(1000);
    }
}

QString MpvProcessBackend::backendName() const
{
    if (m_mpvPath.isEmpty()) {
        return QStringLiteral("mpv backend unavailable");
    }

    return QStringLiteral("mpv process backend");
}

bool MpvProcessBackend::isAvailable() const
{
    return !m_mpvPath.isEmpty();
}

void MpvProcessBackend::open(const QUrl &source)
{
    if (source.isEmpty()) {
        return;
    }

    if (!isAvailable()) {
        emit errorOccurred(QStringLiteral("mpv.exe was not found. Install mpv or set DUCK_PLAYER_MPV."));
        setStatus(PlaybackStatus::Error);
        return;
    }

    m_source = source;
    emit sourceChanged(m_source);

    if (m_process.state() == QProcess::NotRunning) {
        startProcess(source);
        return;
    }

    sendCommand(QJsonArray { QStringLiteral("loadfile"), sourceToMpvArgument(source), QStringLiteral("replace") });
    setStatus(PlaybackStatus::Buffering);
}

void MpvProcessBackend::play()
{
    if (m_process.state() == QProcess::NotRunning) {
        if (!m_source.isEmpty()) {
            startProcess(m_source);
        } else {
            emit errorOccurred(QStringLiteral("No media source selected."));
        }
        return;
    }

    sendCommand(QJsonArray { QStringLiteral("set_property"), QStringLiteral("pause"), false });
}

void MpvProcessBackend::pause()
{
    sendCommand(QJsonArray { QStringLiteral("set_property"), QStringLiteral("pause"), true });
}

void MpvProcessBackend::stop()
{
    sendCommand(QJsonArray { QStringLiteral("stop") });
    m_position = 0.0;
    emit positionChanged(m_position);
    setStatus(PlaybackStatus::Stopped);
}

void MpvProcessBackend::seek(double seconds)
{
    sendCommand(QJsonArray { QStringLiteral("seek"), seconds, QStringLiteral("absolute"), QStringLiteral("exact") });
}

void MpvProcessBackend::setVolume(double volume)
{
    m_volume = qBound(0.0, volume, 100.0);
    emit volumeChanged(m_volume);
    sendCommand(QJsonArray { QStringLiteral("set_property"), QStringLiteral("volume"), m_volume });
}

void MpvProcessBackend::setMuted(bool muted)
{
    if (m_muted == muted) {
        return;
    }

    m_muted = muted;
    emit mutedChanged(m_muted);
    sendCommand(QJsonArray { QStringLiteral("set_property"), QStringLiteral("mute"), m_muted });
}

void MpvProcessBackend::setPlaybackRate(double rate)
{
    m_playbackRate = qBound(0.25, rate, 4.0);
    emit playbackRateChanged(m_playbackRate);
    sendCommand(QJsonArray { QStringLiteral("set_property"), QStringLiteral("speed"), m_playbackRate });
}

QString MpvProcessBackend::findMpvExecutable()
{
    const QString fromEnv = qEnvironmentVariable("DUCK_PLAYER_MPV");
    if (!fromEnv.isEmpty() && QFileInfo::exists(fromEnv)) {
        return QFileInfo(fromEnv).absoluteFilePath();
    }

    const QString appDir = QCoreApplication::applicationDirPath();
    const QStringList localCandidates {
        QDir(appDir).absoluteFilePath(QStringLiteral("mpv.exe")),
        QDir(appDir).absoluteFilePath(QStringLiteral("mpv/mpv.exe")),
        QDir(QCoreApplication::applicationDirPath()).absoluteFilePath(QStringLiteral("../mpv/mpv.exe"))
    };

    for (const QString &candidate : localCandidates) {
        if (QFileInfo::exists(candidate)) {
            return QFileInfo(candidate).absoluteFilePath();
        }
    }

    return QStandardPaths::findExecutable(QStringLiteral("mpv.exe"));
}

QString MpvProcessBackend::sourceToMpvArgument(const QUrl &source)
{
    if (source.isLocalFile()) {
        return source.toLocalFile();
    }

    return source.toString();
}

void MpvProcessBackend::startProcess(const QUrl &source)
{
    setStatus(PlaybackStatus::Buffering);
    disconnectIpc();

    m_connectAttempts = 0;
    m_ipcName = QStringLiteral("duck-player-mpv-%1-%2")
        .arg(QCoreApplication::applicationPid())
        .arg(++m_nextRequestId);

#ifdef Q_OS_WIN
    m_ipcPath = QStringLiteral(R"(\\.\pipe\)") + m_ipcName;
#else
    m_ipcPath = QDir::temp().absoluteFilePath(m_ipcName + QStringLiteral(".sock"));
#endif

    QStringList arguments {
        QStringLiteral("--idle=yes"),
        QStringLiteral("--force-window=yes"),
        QStringLiteral("--keep-open=yes"),
        QStringLiteral("--no-terminal"),
        QStringLiteral("--input-terminal=no"),
        QStringLiteral("--input-ipc-server=%1").arg(m_ipcPath)
    };

    arguments << sourceToMpvArgument(source);

    m_process.setProgram(m_mpvPath);
    m_process.setArguments(arguments);
    m_process.start();
}

void MpvProcessBackend::connectIpc()
{
    if (m_ipcPath.isEmpty() || m_socket.state() == QLocalSocket::ConnectedState) {
        return;
    }

    if (m_socket.state() != QLocalSocket::UnconnectedState) {
        m_socket.abort();
    }

    if (++m_connectAttempts > MaxIpcConnectAttempts) {
        m_connectTimer.stop();
        emit errorOccurred(QStringLiteral("Timed out connecting to mpv IPC."));
        return;
    }

#ifdef Q_OS_WIN
    m_socket.connectToServer(m_ipcPath);
#else
    m_socket.connectToServer(m_ipcPath);
#endif

    if (m_socket.state() != QLocalSocket::ConnectedState && !m_connectTimer.isActive()) {
        m_connectTimer.start();
    }
}

void MpvProcessBackend::handleIpcReadyRead()
{
    m_readBuffer += m_socket.readAll();

    int newlineIndex = -1;
    while ((newlineIndex = m_readBuffer.indexOf('\n')) >= 0) {
        const QByteArray line = m_readBuffer.left(newlineIndex).trimmed();
        m_readBuffer.remove(0, newlineIndex + 1);
        if (!line.isEmpty()) {
            handleIpcLine(line);
        }
    }
}

void MpvProcessBackend::handleIpcLine(const QByteArray &line)
{
    QJsonParseError parseError;
    const QJsonDocument document = QJsonDocument::fromJson(line, &parseError);
    if (parseError.error != QJsonParseError::NoError || !document.isObject()) {
        return;
    }

    const QJsonObject object = document.object();
    const QString eventName = object.value(QStringLiteral("event")).toString();

    if (object.contains(QStringLiteral("request_id"))) {
        const int requestId = object.value(QStringLiteral("request_id")).toInt();
        const QString property = m_pendingProperties.take(requestId);
        if (!property.isEmpty()) {
            handleProperty(property, object.value(QStringLiteral("data")));
        }
    }

    if (eventName == QStringLiteral("property-change")) {
        handleProperty(
            object.value(QStringLiteral("name")).toString(),
            object.value(QStringLiteral("data")));
    } else if (eventName == QStringLiteral("start-file")) {
        setStatus(PlaybackStatus::Buffering);
    } else if (eventName == QStringLiteral("file-loaded")) {
        setStatus(PlaybackStatus::Playing);
        pollProperties();
    } else if (eventName == QStringLiteral("end-file")) {
        setStatus(PlaybackStatus::Stopped);
    } else if (eventName == QStringLiteral("shutdown")) {
        setStatus(PlaybackStatus::Stopped);
    }
}

void MpvProcessBackend::handleProperty(const QString &name, const QJsonValue &value)
{
    if (name == QStringLiteral("time-pos")) {
        if (!value.isDouble()) {
            return;
        }
        m_position = value.toDouble();
        emit positionChanged(m_position);
    } else if (name == QStringLiteral("duration")) {
        if (!value.isDouble()) {
            return;
        }
        m_duration = value.toDouble();
        emit durationChanged(m_duration);
    } else if (name == QStringLiteral("pause")) {
        if (!value.isBool()) {
            return;
        }
        setStatus(value.toBool() ? PlaybackStatus::Paused : PlaybackStatus::Playing);
    } else if (name == QStringLiteral("volume")) {
        if (!value.isDouble()) {
            return;
        }
        m_volume = value.toDouble();
        emit volumeChanged(m_volume);
    } else if (name == QStringLiteral("mute")) {
        if (!value.isBool()) {
            return;
        }
        m_muted = value.toBool();
        emit mutedChanged(m_muted);
    } else if (name == QStringLiteral("speed")) {
        if (!value.isDouble()) {
            return;
        }
        m_playbackRate = value.toDouble();
        emit playbackRateChanged(m_playbackRate);
    }
}

void MpvProcessBackend::pollProperties()
{
    if (m_socket.state() != QLocalSocket::ConnectedState) {
        return;
    }

    requestProperty(QStringLiteral("time-pos"));
    requestProperty(QStringLiteral("duration"));
}

void MpvProcessBackend::sendCommand(const QJsonArray &command)
{
    if (m_socket.state() != QLocalSocket::ConnectedState) {
        m_commandQueue.enqueue(command);
        return;
    }

    const QJsonObject payload {
        { QStringLiteral("command"), command }
    };
    m_socket.write(QJsonDocument(payload).toJson(QJsonDocument::Compact));
    m_socket.write("\n");
    m_socket.flush();
}

void MpvProcessBackend::requestProperty(const QString &property)
{
    const int requestId = ++m_nextRequestId;
    m_pendingProperties.insert(requestId, property);

    const QJsonObject payload {
        { QStringLiteral("command"), QJsonArray { QStringLiteral("get_property"), property } },
        { QStringLiteral("request_id"), requestId }
    };
    m_socket.write(QJsonDocument(payload).toJson(QJsonDocument::Compact));
    m_socket.write("\n");
    m_socket.flush();
}

void MpvProcessBackend::flushQueuedCommands()
{
    while (!m_commandQueue.isEmpty()) {
        sendCommand(m_commandQueue.dequeue());
    }
}

void MpvProcessBackend::setStatus(PlaybackStatus status)
{
    if (m_status == status) {
        return;
    }

    m_status = status;
    emit statusChanged(m_status);
}

void MpvProcessBackend::disconnectIpc()
{
    m_pollTimer.stop();
    m_connectTimer.stop();
    m_pendingProperties.clear();
    m_commandQueue.clear();
    m_readBuffer.clear();

    if (m_socket.state() != QLocalSocket::UnconnectedState) {
        m_socket.abort();
    }
}
