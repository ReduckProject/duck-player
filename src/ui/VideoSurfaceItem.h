#pragma once

#include <QPointer>
#include <QQuickItem>
#include <QString>
#include <QWindow>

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
    void ensureSurfaceWindow();
    void syncSurfaceWindow();
    void destroySurfaceWindow();

    QPointer<QWindow> m_surfaceWindow;
    QString m_windowId;
};
