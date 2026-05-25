#pragma once

#include <QPointer>
#include <QQuickItem>
#include <QVector>
#include <QString>
#include <QWindow>

class QQuickWindow;

class VideoSurfaceItem : public QQuickItem
{
    Q_OBJECT
    Q_PROPERTY(QString windowId READ windowId NOTIFY windowIdChanged)

public:
    explicit VideoSurfaceItem(QQuickItem *parent = nullptr);
    ~VideoSurfaceItem() override;

    QString windowId() const;

signals:
    void windowIdChanged();

protected:
    void geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) override;
    void itemChange(ItemChange change, const ItemChangeData &value) override;

private:
    void attachQuickWindow(QQuickWindow *quickWindow);
    void ensureSurfaceWindow(QQuickWindow *quickWindow);
    void syncSurfaceWindow();
    void destroySurfaceWindow();

    QPointer<QQuickWindow> m_quickWindow;
    QPointer<QWindow> m_surfaceWindow;
    QVector<QMetaObject::Connection> m_windowConnections;
    QString m_windowId;
};
