#include <QGuiApplication>
#include <QFileInfo>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QTimer>
#include <QUrl>
#include <QVariantList>
#include <QtQml>

#include "DuckPlayerVersion.h"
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
    QCoreApplication::setApplicationVersion(QStringLiteral(DUCK_PLAYER_VERSION));
    app.setWindowIcon(QIcon(QStringLiteral(":/logo2.png")));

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
    QVariantList startupSources;

    QObject::connect(&app, &QCoreApplication::aboutToQuit, &player, &PlayerController::shutdown);

    const QStringList arguments = app.arguments();
    for (int i = 1; i < arguments.size(); ++i) {
        const QString argument = arguments.at(i).trimmed();
        if (argument.isEmpty() || argument.startsWith(QLatin1Char('-'))) {
            continue;
        }

        const QFileInfo fileInfo(argument);
        startupSources.append(fileInfo.exists()
            ? QUrl::fromLocalFile(fileInfo.absoluteFilePath()).toString()
            : argument);
    }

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

    if (!startupSources.isEmpty()) {
        QTimer::singleShot(0, &playlist, [&playlist, startupSources]() {
            playlist.addSources(startupSources, true);
        });
    }

    return app.exec();
}
