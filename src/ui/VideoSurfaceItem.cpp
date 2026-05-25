#include "VideoSurfaceItem.h"

#include <QQuickWindow>

VideoSurfaceItem::VideoSurfaceItem(QQuickItem *parent)
    : QQuickItem(parent)
{
    setFlag(QQuickItem::ItemHasContents, false);

    connect(this, &QQuickItem::visibleChanged, this, &VideoSurfaceItem::syncSurfaceWindow);
    connect(this, &QQuickItem::windowChanged, this, [this](QQuickWindow *quickWindow) {
        attachQuickWindow(quickWindow);
        syncSurfaceWindow();
    });
}

VideoSurfaceItem::~VideoSurfaceItem()
{
    destroySurfaceWindow();
}

QString VideoSurfaceItem::windowId() const
{
    return m_windowId;
}

void VideoSurfaceItem::geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry)
{
    QQuickItem::geometryChange(newGeometry, oldGeometry);
    syncSurfaceWindow();
}

void VideoSurfaceItem::itemChange(ItemChange change, const ItemChangeData &value)
{
    QQuickItem::itemChange(change, value);
    if (change == ItemVisibleHasChanged || change == ItemSceneChange) {
        syncSurfaceWindow();
    }
}

void VideoSurfaceItem::attachQuickWindow(QQuickWindow *quickWindow)
{
    if (m_quickWindow == quickWindow) {
        return;
    }

    for (const QMetaObject::Connection &connection : std::as_const(m_windowConnections)) {
        disconnect(connection);
    }
    m_windowConnections.clear();
    m_quickWindow = quickWindow;

    if (!quickWindow) {
        return;
    }

    m_windowConnections.append(connect(
        quickWindow, &QQuickWindow::visibleChanged, this, &VideoSurfaceItem::syncSurfaceWindow));
    m_windowConnections.append(connect(
        quickWindow, &QQuickWindow::visibilityChanged, this, &VideoSurfaceItem::syncSurfaceWindow));
    m_windowConnections.append(connect(
        quickWindow, &QQuickWindow::widthChanged, this, &VideoSurfaceItem::syncSurfaceWindow));
    m_windowConnections.append(connect(
        quickWindow, &QQuickWindow::heightChanged, this, &VideoSurfaceItem::syncSurfaceWindow));
    m_windowConnections.append(connect(
        quickWindow, &QQuickWindow::screenChanged, this, &VideoSurfaceItem::syncSurfaceWindow));
}

void VideoSurfaceItem::ensureSurfaceWindow(QQuickWindow *quickWindow)
{
    if (m_surfaceWindow) {
        return;
    }

    auto *surfaceWindow = new QWindow(quickWindow);
    surfaceWindow->setFlags(Qt::FramelessWindowHint | Qt::SubWindow | Qt::WindowTransparentForInput);
    surfaceWindow->setTitle(QStringLiteral("Duck Player Video Surface"));
    surfaceWindow->create();

    m_surfaceWindow = surfaceWindow;
    m_windowId = QString::number(static_cast<qulonglong>(surfaceWindow->winId()));
    emit windowIdChanged();
}

void VideoSurfaceItem::syncSurfaceWindow()
{
    auto *quickWindow = window();
    if (!quickWindow) {
        if (m_surfaceWindow) {
            m_surfaceWindow->hide();
        }
        return;
    }

    ensureSurfaceWindow(quickWindow);
    if (!m_surfaceWindow) {
        return;
    }

    if (m_surfaceWindow->parent() != quickWindow) {
        m_surfaceWindow->setParent(quickWindow);
    }

    if (!isVisible()
        || !quickWindow->isVisible()
        || quickWindow->visibility() == QWindow::Minimized
        || width() <= 0.0
        || height() <= 0.0) {
        m_surfaceWindow->hide();
        return;
    }

    const QRectF sceneRect = mapRectToScene(QRectF(0.0, 0.0, width(), height()));
    QRect surfaceGeometry = sceneRect.toAlignedRect();
    surfaceGeometry.setWidth(qMax(1, surfaceGeometry.width()));
    surfaceGeometry.setHeight(qMax(1, surfaceGeometry.height()));
    m_surfaceWindow->setGeometry(surfaceGeometry);
    m_surfaceWindow->show();
}

void VideoSurfaceItem::destroySurfaceWindow()
{
    if (!m_surfaceWindow) {
        return;
    }

    m_surfaceWindow->hide();
    delete m_surfaceWindow;
    m_surfaceWindow = nullptr;
}
