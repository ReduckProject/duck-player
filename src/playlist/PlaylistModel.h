#pragma once

#include <QAbstractListModel>
#include <QList>
#include <QString>
#include <QVariantList>

class PlayerController;

class PlaylistModel final : public QAbstractListModel
{
    Q_OBJECT
    Q_PROPERTY(int currentIndex READ currentIndex NOTIFY currentIndexChanged)
    Q_PROPERTY(QString currentTitle READ currentTitle NOTIFY currentIndexChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(bool hasPrevious READ hasPrevious NOTIFY navigationChanged)
    Q_PROPERTY(bool hasNext READ hasNext NOTIFY navigationChanged)
    Q_PROPERTY(QString playbackMode READ playbackMode WRITE setPlaybackMode NOTIFY playbackModeChanged)
    Q_PROPERTY(QString repeatMode READ repeatMode WRITE setRepeatMode NOTIFY playbackModeChanged)
    Q_PROPERTY(bool shuffleEnabled READ shuffleEnabled WRITE setShuffleEnabled NOTIFY playbackModeChanged)

public:
    enum Role {
        TitleRole = Qt::UserRole + 1,
        SourceRole,
        ActiveRole
    };
    Q_ENUM(Role)

    explicit PlaylistModel(PlayerController *player, QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;

    int currentIndex() const;
    QString currentTitle() const;
    int count() const;
    bool hasPrevious() const;
    bool hasNext() const;
    QString playbackMode() const;
    QString repeatMode() const;
    bool shuffleEnabled() const;

    Q_INVOKABLE void addSource(const QString &source, bool playNow = true);
    Q_INVOKABLE void addSources(const QVariantList &sources, bool playFirst = true);
    Q_INVOKABLE void playIndex(int index);
    Q_INVOKABLE void previous();
    Q_INVOKABLE void next();
    Q_INVOKABLE void removeIndex(int index);
    Q_INVOKABLE void moveIndex(int from, int to);
    Q_INVOKABLE void clear();
    Q_INVOKABLE void setPlaybackMode(const QString &mode);
    Q_INVOKABLE void setRepeatMode(const QString &mode);
    Q_INVOKABLE void cycleRepeatMode();
    Q_INVOKABLE void setShuffleEnabled(bool enabled);
    Q_INVOKABLE void toggleShuffle();

signals:
    void currentIndexChanged();
    void countChanged();
    void navigationChanged();
    void playbackModeChanged();

private:
    struct MediaItem {
        QString source;
        QString title;
    };

    static QString normalizeSource(const QString &source);
    static QString normalizePlaybackMode(const QString &mode);
    static QString titleForSource(const QString &source);

    void loadSettings();
    void saveSettings() const;
    void setCurrentIndex(int index);
    void handlePlaybackFinished();
    int randomNextIndex() const;
    void emitRowActiveChanged(int index);

    PlayerController *m_player = nullptr;
    QList<MediaItem> m_items;
    int m_currentIndex = -1;
    QString m_playbackMode = QStringLiteral("sequential");
};
