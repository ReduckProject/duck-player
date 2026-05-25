#pragma once

#include <QLibrary>
#include <QStringList>
#include <QTimer>
#include <QUrl>

#include "IPlayerBackend.h"

struct mpv_event;
struct mpv_handle;
struct mpv_node;

class MpvLibBackend final : public IPlayerBackend
{
    Q_OBJECT

public:
    explicit MpvLibBackend(QObject *parent = nullptr);
    ~MpvLibBackend() override;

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
    struct Api {
        using CreateFn = mpv_handle *(*)();
        using InitializeFn = int (*)(mpv_handle *);
        using TerminateDestroyFn = void (*)(mpv_handle *);
        using CommandAsyncFn = int (*)(mpv_handle *, quint64, const char **);
        using SetOptionStringFn = int (*)(mpv_handle *, const char *, const char *);
        using SetPropertyFn = int (*)(mpv_handle *, const char *, int, void *);
        using ObservePropertyFn = int (*)(mpv_handle *, quint64, const char *, int);
        using WaitEventFn = mpv_event *(*)(mpv_handle *, double);
        using ErrorStringFn = const char *(*)(int);

        bool load(const QString &fileName);
        bool isLoaded() const;

        QLibrary library;
        CreateFn create = nullptr;
        InitializeFn initialize = nullptr;
        TerminateDestroyFn terminateDestroy = nullptr;
        CommandAsyncFn commandAsync = nullptr;
        SetOptionStringFn setOptionString = nullptr;
        SetPropertyFn setProperty = nullptr;
        ObservePropertyFn observeProperty = nullptr;
        WaitEventFn waitEvent = nullptr;
        ErrorStringFn errorString = nullptr;
    };

    static QString findLibMpvLibrary();
    static QString existingFile(const QString &path);
    static QString sourceToMpvArgument(const QUrl &source);

    bool ensureHandle();
    void destroyHandle();
    void observeProperties();
    void drainEvents();
    void handleEvent(const mpv_event *event);
    void handleProperty(const char *name, int format, void *data);
    void updateTracks(const mpv_node &node);
    void sendCommand(const QStringList &command);
    void setFlagProperty(const char *name, bool value);
    void setDoubleProperty(const char *name, double value);
    void setStringOption(const char *name, const QString &value);
    void setStatus(PlaybackStatus status);
    QString errorText(int result) const;

    Api m_api;
    mpv_handle *m_handle = nullptr;
    QTimer m_eventTimer;
    QString m_libPath;
    QString m_videoWindowId;
    QUrl m_source;
    PlaybackStatus m_status = PlaybackStatus::Stopped;
    double m_position = 0.0;
    double m_duration = 0.0;
    double m_volume = 80.0;
    double m_playbackRate = 1.0;
    QString m_currentAudioTrackId = QStringLiteral("auto");
    QString m_currentSubtitleTrackId = QStringLiteral("no");
    bool m_muted = false;
};
