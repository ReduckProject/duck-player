#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QtQml>

#include "history/HistoryModel.h"
#include "player/MpvProcessBackend.h"
#include "player/MpvLibBackend.h"
#include "player/MockPlayerBackend.h"
#include "player/PlayerController.h"
#include "playlist/PlaylistModel.h"
#include "ui/VideoSurfaceItem.h"

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);

    QCoreApplication::setApplicationName(QStringLiteral("Duck Player"));
    QCoreApplication::setOrganizationName(QStringLiteral("Duck Player"));
    QCoreApplication::setApplicationVersion(QStringLiteral("0.1.0"));

    QQuickStyle::setStyle(QStringLiteral("Fusion"));
    qmlRegisterType<VideoSurfaceItem>("DuckPlayer", 1, 0, "VideoSurfaceItem");

    MpvLibBackend libMpvBackend;
    MpvProcessBackend mpvBackend;
    MockPlayerBackend mockBackend;
    IPlayerBackend *backend = nullptr;
    if (libMpvBackend.isAvailable()) {
        backend = &libMpvBackend;
    } else if (mpvBackend.isAvailable()) {
        backend = &mpvBackend;
    } else {
        backend = &mockBackend;
    }
    PlayerController player(backend);
    PlaylistModel playlist(&player);
    HistoryModel history(&player);

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("player"), &player);
    engine.rootContext()->setContextProperty(QStringLiteral("playlist"), &playlist);
    engine.rootContext()->setContextProperty(QStringLiteral("history"), &history);

    QObject::connect(
        &engine,
        &QQmlApplicationEngine::objectCreationFailed,
        &app,
        []() { QCoreApplication::exit(-1); },
        Qt::QueuedConnection);
    engine.loadFromModule(QStringLiteral("DuckPlayer"), QStringLiteral("Main"));

    return app.exec();
}
