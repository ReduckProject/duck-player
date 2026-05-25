#pragma once

#include <QAbstractListModel>
#include <QList>
#include <QString>

class PlayerController;

class HistoryModel final : public QAbstractListModel
{
    Q_OBJECT
    Q_PROPERTY(int count READ count NOTIFY countChanged)

public:
    enum Role {
        TitleRole = Qt::UserRole + 1,
        SourceRole
    };
    Q_ENUM(Role)

    explicit HistoryModel(PlayerController *player, QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;

    int count() const;

    Q_INVOKABLE void openIndex(int index);
    Q_INVOKABLE void removeIndex(int index);
    Q_INVOKABLE void clear();

signals:
    void countChanged();

private:
    struct HistoryItem {
        QString source;
        QString title;

        friend bool operator==(const HistoryItem &left, const HistoryItem &right)
        {
            return left.source == right.source && left.title == right.title;
        }
    };

    static constexpr int MaxItems = 24;

    static QString normalizeSource(const QString &source);
    static QString titleForSource(const QString &source);

    void addSource(const QString &source);
    void loadSettings();
    void saveSettings() const;

    PlayerController *m_player = nullptr;
    QList<HistoryItem> m_items;
};
