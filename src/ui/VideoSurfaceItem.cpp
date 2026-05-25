#include "VideoSurfaceItem.h"

#include <QQuickWindow>

VideoSurfaceItem::VideoSurfaceItem(QQuickItem *parent)
    : QQuickItem(parent)
{
    setFlag(QQuickItem::ItemHasContents, false);

    connect(this, &QQuickItem::visibleChanged, this, &VideoSurfaceItem::syncSurfaceWindow);
    connect(this, &QQuickItem::windowChanged, this, &VideoSurfaceItem::syncSurfaceWindow);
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

void VideoSurfaceItem::ensureSurfaceWindow()
{
    if (m_surfaceWindow) {
        return;
    }

    auto *surfaceWindow = new QWindow();
    surfaceWindow->setFlags(Qt::FramelessWindowHint);
    surfaceWindow->create();

    m_surfaceWindow = surfaceWindow;
    m_windowId = QString::number(static_cast<qulonglong>(surfaceWindow->winId()));
    emit windowIdChanged();
}

void VideoSurfaceItem::syncSurfaceWindow()
{
    if (!window()) {
        if (m_surfaceWindow) {
            m_surfaceWindow->hide();
        }
        return;
    }

    ensureSurfaceWindow();
    if (!m_surfaceWindow) {
        return;
    }

    if (m_surfaceWindow->parent() != window()) {
        m_surfaceWindow->setParent(window());
    }

    if (!isVisible() || width() <= 0.0 || height() <= 0.0) {
        m_surfaceWindow->hide();
        return;
    }

    const QRectF sceneRect = mapRectToScene(QRectF(0.0, 0.0, width(), height()));
    m_surfaceWindow->setGeometry(
        qRound(sceneRect.x()),
        qRound(sceneRect.y()),
        qMax(1, qRound(sceneRect.width())),
        qMax(1, qRound(sceneRect.height())));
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
