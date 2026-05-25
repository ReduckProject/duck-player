#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QtQml>

#include "player/MpvProcessBackend.h"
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

    MpvProcessBackend mpvBackend;
    MockPlayerBackend mockBackend;
    IPlayerBackend *backend = mpvBackend.isAvailable()
        ? static_cast<IPlayerBackend *>(&mpvBackend)
        : static_cast<IPlayerBackend *>(&mockBackend);
    PlayerController player(backend);
    PlaylistModel playlist(&player);

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("player"), &player);
    engine.rootContext()->setContextProperty(QStringLiteral("playlist"), &playlist);

    QObject::connect(
        &engine,
        &QQmlApplicationEngine::objectCreationFailed,
        &app,
        []() { QCoreApplication::exit(-1); },
        Qt::QueuedConnection);
    engine.loadFromModule(QStringLiteral("DuckPlayer"), QStringLiteral("Main"));

    return app.exec();
}
