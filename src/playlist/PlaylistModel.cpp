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

QString PlaylistModel::currentTitle() const
{
    if (m_currentIndex < 0 || m_currentIndex >= m_items.size()) {
        return {};
    }

    return m_items.at(m_currentIndex).title;
}

int PlaylistModel::count() const
{
    return m_items.size();
}

bool PlaylistModel::hasPrevious() const
{
    return !m_items.isEmpty()
        && (m_currentIndex > 0
            || m_playbackMode == QStringLiteral("sequentialLoop")
            || (m_playbackMode == QStringLiteral("shuffle") && m_items.size() > 1));
}

bool PlaylistModel::hasNext() const
{
    return !m_items.isEmpty()
        && (m_currentIndex < m_items.size() - 1
            || m_playbackMode == QStringLiteral("sequentialLoop")
            || (m_playbackMode == QStringLiteral("shuffle") && m_items.size() > 1));
}

QString PlaylistModel::playbackMode() const
{
    return m_playbackMode;
}

QString PlaylistModel::repeatMode() const
{
    if (m_playbackMode == QStringLiteral("singleLoop")) {
        return QStringLiteral("one");
    }
    if (m_playbackMode == QStringLiteral("sequentialLoop")) {
        return QStringLiteral("all");
    }

    return QStringLiteral("none");
}

bool PlaylistModel::shuffleEnabled() const
{
    return m_playbackMode == QStringLiteral("shuffle");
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

    if (m_playbackMode == QStringLiteral("shuffle") && m_items.size() > 1) {
        playIndex(randomNextIndex());
    } else if (m_currentIndex > 0) {
        playIndex(m_currentIndex - 1);
    } else if (m_playbackMode == QStringLiteral("sequentialLoop")) {
        playIndex(m_items.size() - 1);
    }
}

void PlaylistModel::next()
{
    if (m_items.isEmpty()) {
        return;
    }

    if (m_playbackMode == QStringLiteral("shuffle") && m_items.size() > 1) {
        playIndex(randomNextIndex());
    } else if (m_currentIndex < m_items.size() - 1) {
        playIndex(m_currentIndex + 1);
    } else if (m_playbackMode == QStringLiteral("sequentialLoop")) {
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

void PlaylistModel::setPlaybackMode(const QString &mode)
{
    const QString normalized = normalizePlaybackMode(mode);
    if (m_playbackMode == normalized) {
        return;
    }

    m_playbackMode = normalized;
    emit playbackModeChanged();
    emit navigationChanged();
    saveSettings();
}

void PlaylistModel::setRepeatMode(const QString &mode)
{
    if (mode == QStringLiteral("one")) {
        setPlaybackMode(QStringLiteral("singleLoop"));
    } else if (mode == QStringLiteral("all")) {
        setPlaybackMode(QStringLiteral("sequentialLoop"));
    } else if (m_playbackMode == QStringLiteral("singleLoop")
               || m_playbackMode == QStringLiteral("sequentialLoop")
               || m_playbackMode == QStringLiteral("shuffle")) {
        setPlaybackMode(QStringLiteral("sequential"));
    }
}

void PlaylistModel::cycleRepeatMode()
{
    if (m_playbackMode == QStringLiteral("sequential")) {
        setPlaybackMode(QStringLiteral("sequentialLoop"));
    } else if (m_playbackMode == QStringLiteral("sequentialLoop")) {
        setPlaybackMode(QStringLiteral("singleLoop"));
    } else {
        setPlaybackMode(QStringLiteral("sequential"));
    }
}

void PlaylistModel::setShuffleEnabled(bool enabled)
{
    if (enabled) {
        setPlaybackMode(QStringLiteral("shuffle"));
    } else if (m_playbackMode == QStringLiteral("shuffle")) {
        setPlaybackMode(QStringLiteral("sequential"));
    }
}

void PlaylistModel::toggleShuffle()
{
    setShuffleEnabled(m_playbackMode != QStringLiteral("shuffle"));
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

QString PlaylistModel::normalizePlaybackMode(const QString &mode)
{
    if (mode == QStringLiteral("single")
        || mode == QStringLiteral("singleLoop")
        || mode == QStringLiteral("sequential")
        || mode == QStringLiteral("sequentialLoop")
        || mode == QStringLiteral("shuffle")) {
        return mode;
    }

    return QStringLiteral("sequential");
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
    m_playbackMode = normalizePlaybackMode(settings.value(QStringLiteral("playbackMode")).toString());
    if (!settings.contains(QStringLiteral("playbackMode"))) {
        const QString repeatMode = settings.value(QStringLiteral("repeatMode"), QStringLiteral("none")).toString();
        const bool shuffleEnabled = settings.value(QStringLiteral("shuffleEnabled"), false).toBool();
        if (shuffleEnabled) {
            m_playbackMode = QStringLiteral("shuffle");
        } else if (repeatMode == QStringLiteral("one")) {
            m_playbackMode = QStringLiteral("singleLoop");
        } else if (repeatMode == QStringLiteral("all")) {
            m_playbackMode = QStringLiteral("sequentialLoop");
        }
    }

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
    settings.setValue(QStringLiteral("playbackMode"), m_playbackMode);
    settings.setValue(QStringLiteral("repeatMode"), repeatMode());
    settings.setValue(QStringLiteral("shuffleEnabled"), shuffleEnabled());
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

    if (m_playbackMode == QStringLiteral("single")) {
        return;
    }

    if (m_playbackMode == QStringLiteral("singleLoop")) {
        playIndex(m_currentIndex);
        return;
    }

    if (m_playbackMode == QStringLiteral("shuffle")) {
        if (m_items.size() > 1) {
            playIndex(randomNextIndex());
        }
        return;
    }

    if (m_currentIndex < m_items.size() - 1) {
        playIndex(m_currentIndex + 1);
    } else if (m_playbackMode == QStringLiteral("sequentialLoop")) {
        playIndex(0);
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
