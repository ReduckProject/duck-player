#include "HistoryModel.h"

#include <QFileInfo>
#include <QSettings>
#include <QUrl>

#include <algorithm>

#include "../player/PlayerController.h"

HistoryModel::HistoryModel(PlayerController *player, QObject *parent)
    : QAbstractListModel(parent)
    , m_player(player)
{
    Q_ASSERT(m_player);
    loadSettings();
    connect(m_player, &PlayerController::sourceChanged, this, [this]() {
        addSource(m_player->source());
    });
}

int HistoryModel::rowCount(const QModelIndex &parent) const
{
    if (parent.isValid()) {
        return 0;
    }

    return m_items.size();
}

QVariant HistoryModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_items.size()) {
        return {};
    }

    const HistoryItem &item = m_items.at(index.row());
    switch (role) {
    case Qt::DisplayRole:
    case TitleRole:
        return item.title;
    case SourceRole:
        return item.source;
    default:
        return {};
    }
}

QHash<int, QByteArray> HistoryModel::roleNames() const
{
    return {
        { TitleRole, "title" },
        { SourceRole, "source" }
    };
}

int HistoryModel::count() const
{
    return m_items.size();
}

void HistoryModel::openIndex(int index)
{
    if (index < 0 || index >= m_items.size()) {
        return;
    }

    m_player->open(m_items.at(index).source);
    m_player->play();
}

void HistoryModel::removeIndex(int index)
{
    if (index < 0 || index >= m_items.size()) {
        return;
    }

    beginRemoveRows(QModelIndex(), index, index);
    m_items.removeAt(index);
    endRemoveRows();

    emit countChanged();
    saveSettings();
}

void HistoryModel::clear()
{
    if (m_items.isEmpty()) {
        return;
    }

    beginResetModel();
    m_items.clear();
    endResetModel();

    emit countChanged();
    saveSettings();
}

QString HistoryModel::normalizeSource(const QString &source)
{
    const QString trimmed = source.trimmed();
    if (trimmed.isEmpty()) {
        return {};
    }

    const QUrl url = QUrl::fromUserInput(trimmed);
    if (url.isLocalFile()) {
        return QUrl::fromLocalFile(QFileInfo(url.toLocalFile()).absoluteFilePath()).toString();
    }

    return url.toString();
}

QString HistoryModel::titleForSource(const QString &source)
{
    const QUrl url = QUrl::fromUserInput(source);
    if (url.isLocalFile()) {
        const QFileInfo fileInfo(url.toLocalFile());
        if (!fileInfo.fileName().isEmpty()) {
            return fileInfo.fileName();
        }
    }

    if (!url.fileName().isEmpty()) {
        return url.fileName();
    }

    return source;
}

void HistoryModel::addSource(const QString &source)
{
    const QString normalized = normalizeSource(source);
    if (normalized.isEmpty()) {
        return;
    }

    QList<HistoryItem> updatedItems;
    updatedItems.reserve(qMin(MaxItems, m_items.size() + 1));
    updatedItems.append(HistoryItem {
        normalized,
        titleForSource(normalized)
    });

    for (const HistoryItem &item : std::as_const(m_items)) {
        if (item.source != normalized && updatedItems.size() < MaxItems) {
            updatedItems.append(item);
        }
    }

    if (updatedItems == m_items) {
        return;
    }

    const int oldCount = m_items.size();
    beginResetModel();
    m_items = updatedItems;
    endResetModel();

    if (oldCount != m_items.size()) {
        emit countChanged();
    }
    saveSettings();
}

void HistoryModel::loadSettings()
{
    QSettings settings;
    settings.beginGroup(QStringLiteral("history"));
    const QStringList sources = settings.value(QStringLiteral("sources")).toStringList();
    settings.endGroup();

    QList<HistoryItem> savedItems;
    savedItems.reserve(qMin(MaxItems, sources.size()));
    for (const QString &source : sources) {
        const QString normalized = normalizeSource(source);
        if (normalized.isEmpty()) {
            continue;
        }

        const bool exists = std::any_of(
            savedItems.cbegin(),
            savedItems.cend(),
            [&normalized](const HistoryItem &item) { return item.source == normalized; });
        if (!exists) {
            savedItems.append(HistoryItem {
                normalized,
                titleForSource(normalized)
            });
        }

        if (savedItems.size() >= MaxItems) {
            break;
        }
    }

    if (!savedItems.isEmpty()) {
        beginInsertRows(QModelIndex(), 0, savedItems.size() - 1);
        m_items = savedItems;
        endInsertRows();
    }
}

void HistoryModel::saveSettings() const
{
    QSettings settings;
    settings.beginGroup(QStringLiteral("history"));

    QStringList sources;
    sources.reserve(m_items.size());
    for (const HistoryItem &item : m_items) {
        sources.append(item.source);
    }

    settings.setValue(QStringLiteral("sources"), sources);
    settings.endGroup();
}
