#include "PlaylistModel.h"

#include <QFileInfo>
#include <QRandomGenerator>
#include <QSettings>
#include <QUrl>

#include "../player/PlayerController.h"

PlaylistModel::PlaylistModel(PlayerController *player, QObject *parent)
    : QAbstractListModel(parent)
    , m_player(player)
{
    Q_ASSERT(m_player);
    loadSettings();
    connect(m_player, &PlayerController::playbackFinished, this, &PlaylistModel::handlePlaybackFinished);
}

int PlaylistModel::rowCount(const QModelIndex &parent) const
{
    if (parent.isValid()) {
        return 0;
    }

    return m_items.size();
}

QVariant PlaylistModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_items.size()) {
        return {};
    }

    const MediaItem &item = m_items.at(index.row());
    switch (role) {
    case Qt::DisplayRole:
    case TitleRole:
        return item.title;
    case SourceRole:
        return item.source;
    case ActiveRole:
        return index.row() == m_currentIndex;
    default:
        return {};
    }
}

QHash<int, QByteArray> PlaylistModel::roleNames() const
{
    return {
        { TitleRole, "title" },
        { SourceRole, "source" },
        { ActiveRole, "active" }
    };
}

int PlaylistModel::currentIndex() const
{
    return m_currentIndex;
}

int PlaylistModel::count() const
{
    return m_items.size();
}

bool PlaylistModel::hasPrevious() const
{
    return !m_items.isEmpty()
        && (m_currentIndex > 0
            || m_repeatMode == QStringLiteral("all")
            || (m_shuffleEnabled && m_items.size() > 1));
}

bool PlaylistModel::hasNext() const
{
    return !m_items.isEmpty()
        && (m_repeatMode == QStringLiteral("one")
            || m_currentIndex < m_items.size() - 1
            || m_repeatMode == QStringLiteral("all")
            || (m_shuffleEnabled && m_items.size() > 1));
}

QString PlaylistModel::repeatMode() const
{
    return m_repeatMode;
}

bool PlaylistModel::shuffleEnabled() const
{
    return m_shuffleEnabled;
}

void PlaylistModel::addSource(const QString &source, bool playNow)
{
    const QString normalized = normalizeSource(source);
    if (normalized.isEmpty()) {
        return;
    }

    const int index = m_items.size();
    beginInsertRows(QModelIndex(), index, index);
    m_items.append(MediaItem {
        normalized,
        titleForSource(normalized)
    });
    endInsertRows();

    emit countChanged();
    emit navigationChanged();

    if (playNow) {
        playIndex(index);
    } else if (m_currentIndex < 0) {
        setCurrentIndex(0);
        saveSettings();
    } else {
        saveSettings();
    }
}

void PlaylistModel::addSources(const QVariantList &sources, bool playFirst)
{
    if (sources.isEmpty()) {
        return;
    }

    const int firstInsertedIndex = m_items.size();
    QList<MediaItem> newItems;
    newItems.reserve(sources.size());

    for (const QVariant &source : sources) {
        const QString normalized = normalizeSource(source.toString());
        if (normalized.isEmpty()) {
            continue;
        }

        newItems.append(MediaItem {
            normalized,
            titleForSource(normalized)
        });
    }

    if (newItems.isEmpty()) {
        return;
    }

    beginInsertRows(QModelIndex(), firstInsertedIndex, firstInsertedIndex + newItems.size() - 1);
    m_items.append(newItems);
    endInsertRows();

    emit countChanged();
    emit navigationChanged();

    if (playFirst) {
        playIndex(firstInsertedIndex);
    } else if (m_currentIndex < 0) {
        setCurrentIndex(0);
        saveSettings();
    } else {
        saveSettings();
    }
}

void PlaylistModel::playIndex(int index)
{
    if (index < 0 || index >= m_items.size()) {
        return;
    }

    setCurrentIndex(index);
    m_player->open(m_items.at(index).source);
    m_player->play();
    saveSettings();
}

void PlaylistModel::previous()
{
    if (m_items.isEmpty()) {
        return;
    }

    if (m_shuffleEnabled && m_items.size() > 1) {
        playIndex(randomNextIndex());
    } else if (m_currentIndex > 0) {
        playIndex(m_currentIndex - 1);
    } else if (m_repeatMode == QStringLiteral("all")) {
        playIndex(m_items.size() - 1);
    }
}

void PlaylistModel::next()
{
    if (m_items.isEmpty()) {
        return;
    }

    if (m_repeatMode == QStringLiteral("one") && m_currentIndex >= 0) {
        playIndex(m_currentIndex);
    } else if (m_shuffleEnabled && m_items.size() > 1) {
        playIndex(randomNextIndex());
    } else if (m_currentIndex < m_items.size() - 1) {
        playIndex(m_currentIndex + 1);
    } else if (m_repeatMode == QStringLiteral("all")) {
        playIndex(0);
    }
}

void PlaylistModel::removeIndex(int index)
{
    if (index < 0 || index >= m_items.size()) {
        return;
    }

    const int oldCurrentIndex = m_currentIndex;
    const bool removedCurrentItem = oldCurrentIndex == index;
    beginRemoveRows(QModelIndex(), index, index);
    m_items.removeAt(index);
    endRemoveRows();

    if (m_items.isEmpty()) {
        m_currentIndex = -1;
    } else if (oldCurrentIndex == index) {
        m_currentIndex = qMin(index, m_items.size() - 1);
    } else if (oldCurrentIndex > index) {
        m_currentIndex = oldCurrentIndex - 1;
    }

    emit countChanged();
    emit currentIndexChanged();
    emit navigationChanged();
    emitRowActiveChanged(m_currentIndex);

    if (removedCurrentItem) {
        if (m_currentIndex >= 0) {
            m_player->open(m_items.at(m_currentIndex).source);
            m_player->play();
        } else {
            m_player->stop();
        }
    }

    saveSettings();
}

void PlaylistModel::moveIndex(int from, int to)
{
    if (from < 0 || from >= m_items.size() || m_items.size() < 2) {
        return;
    }

    const int destination = qBound(0, to, m_items.size() - 1);
    if (from == destination) {
        return;
    }

    const int oldCurrentIndex = m_currentIndex;
    const int destinationChild = destination > from ? destination + 1 : destination;
    if (!beginMoveRows(QModelIndex(), from, from, QModelIndex(), destinationChild)) {
        return;
    }
    m_items.move(from, destination);
    endMoveRows();

    if (m_currentIndex == from) {
        m_currentIndex = destination;
    } else if (from < m_currentIndex && m_currentIndex <= destination) {
        --m_currentIndex;
    } else if (destination <= m_currentIndex && m_currentIndex < from) {
        ++m_currentIndex;
    }

    emitRowActiveChanged(oldCurrentIndex);
    emitRowActiveChanged(m_currentIndex);
    if (oldCurrentIndex != m_currentIndex) {
        emit currentIndexChanged();
    }
    emit navigationChanged();
    saveSettings();
}

void PlaylistModel::clear()
{
    if (m_items.isEmpty()) {
        return;
    }

    beginResetModel();
    m_items.clear();
    m_currentIndex = -1;
    endResetModel();

    m_player->stop();

    emit countChanged();
    emit currentIndexChanged();
    emit navigationChanged();
    saveSettings();
}

void PlaylistModel::setRepeatMode(const QString &mode)
{
    const QString normalized = mode == QStringLiteral("one") || mode == QStringLiteral("all")
        ? mode
        : QStringLiteral("none");
    if (m_repeatMode == normalized) {
        return;
    }

    m_repeatMode = normalized;
    emit playbackModeChanged();
    emit navigationChanged();
    saveSettings();
}

void PlaylistModel::cycleRepeatMode()
{
    if (m_repeatMode == QStringLiteral("none")) {
        setRepeatMode(QStringLiteral("all"));
    } else if (m_repeatMode == QStringLiteral("all")) {
        setRepeatMode(QStringLiteral("one"));
    } else {
        setRepeatMode(QStringLiteral("none"));
    }
}

void PlaylistModel::setShuffleEnabled(bool enabled)
{
    if (m_shuffleEnabled == enabled) {
        return;
    }

    m_shuffleEnabled = enabled;
    emit playbackModeChanged();
    emit navigationChanged();
    saveSettings();
}

void PlaylistModel::toggleShuffle()
{
    setShuffleEnabled(!m_shuffleEnabled);
}

QString PlaylistModel::normalizeSource(const QString &source)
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

QString PlaylistModel::titleForSource(const QString &source)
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

void PlaylistModel::loadSettings()
{
    QSettings settings;
    settings.beginGroup(QStringLiteral("playlist"));

    const QStringList sources = settings.value(QStringLiteral("sources")).toStringList();
    const int savedCurrentIndex = settings.value(QStringLiteral("currentIndex"), -1).toInt();
    m_repeatMode = settings.value(QStringLiteral("repeatMode"), QStringLiteral("none")).toString();
    if (m_repeatMode != QStringLiteral("one") && m_repeatMode != QStringLiteral("all")) {
        m_repeatMode = QStringLiteral("none");
    }
    m_shuffleEnabled = settings.value(QStringLiteral("shuffleEnabled"), false).toBool();

    QList<MediaItem> savedItems;
    savedItems.reserve(sources.size());
    for (const QString &source : sources) {
        const QString normalized = normalizeSource(source);
        if (!normalized.isEmpty()) {
            savedItems.append(MediaItem {
                normalized,
                titleForSource(normalized)
            });
        }
    }

    if (!savedItems.isEmpty()) {
        beginInsertRows(QModelIndex(), 0, savedItems.size() - 1);
        m_items = savedItems;
        endInsertRows();
    }

    if (!m_items.isEmpty()) {
        m_currentIndex = qBound(0, savedCurrentIndex, m_items.size() - 1);
    }

    settings.endGroup();
}

void PlaylistModel::saveSettings() const
{
    QSettings settings;
    settings.beginGroup(QStringLiteral("playlist"));

    QStringList sources;
    sources.reserve(m_items.size());
    for (const MediaItem &item : m_items) {
        sources.append(item.source);
    }

    settings.setValue(QStringLiteral("sources"), sources);
    settings.setValue(QStringLiteral("currentIndex"), m_currentIndex);
    settings.setValue(QStringLiteral("repeatMode"), m_repeatMode);
    settings.setValue(QStringLiteral("shuffleEnabled"), m_shuffleEnabled);
    settings.endGroup();
}

void PlaylistModel::setCurrentIndex(int index)
{
    if (index < -1 || index >= m_items.size() || m_currentIndex == index) {
        return;
    }

    const int oldIndex = m_currentIndex;
    m_currentIndex = index;

    emitRowActiveChanged(oldIndex);
    emitRowActiveChanged(m_currentIndex);
    emit currentIndexChanged();
    emit navigationChanged();
}

void PlaylistModel::handlePlaybackFinished()
{
    if (m_items.isEmpty() || m_currentIndex < 0) {
        return;
    }

    if (hasNext()) {
        next();
    }
}

int PlaylistModel::randomNextIndex() const
{
    if (m_items.size() <= 1) {
        return m_currentIndex;
    }

    int nextIndex = m_currentIndex;
    while (nextIndex == m_currentIndex) {
        nextIndex = QRandomGenerator::global()->bounded(m_items.size());
    }

    return nextIndex;
}

void PlaylistModel::emitRowActiveChanged(int index)
{
    if (index < 0 || index >= m_items.size()) {
        return;
    }

    const QModelIndex modelIndex = createIndex(index, 0);
    emit dataChanged(modelIndex, modelIndex, { ActiveRole });
}
