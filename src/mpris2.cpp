// SPDX-FileCopyrightText: 2026 Carl Schwan <carl@carlschwan.eu>
// SPDX-FileCopyrightText: 2014 Sujith Haridasan <sujith.haridasan@kdemail.net>
// SPDX-FileCopyrightText: 2014 Ashish Madeti <ashishmadeti@gmail.com>
// SPDX-FileCopyrightText: 2016 Matthieu Gallien <matthieu.gallien@yahoo.fr>
// SPDX-License-Identifier: GPL-3.0-or-later

#include "mpris2.h"

#ifdef HAVE_MPRIS2

#include <QAudioOutput>
#include <QCoreApplication>
#include <QDBusAbstractAdaptor>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QMediaPlayer>
#include <QVariantMap>

class Mpris2RootAdaptor final : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.mpris.MediaPlayer2")
    Q_PROPERTY(bool CanQuit READ canQuit CONSTANT)
    Q_PROPERTY(bool CanRaise READ canRaise CONSTANT)
    Q_PROPERTY(bool HasTrackList READ hasTrackList CONSTANT)
    Q_PROPERTY(QString Identity READ identity CONSTANT)
    Q_PROPERTY(QString DesktopEntry READ desktopEntry CONSTANT)
    Q_PROPERTY(QStringList SupportedUriSchemes READ uriSchemes CONSTANT)
    Q_PROPERTY(QStringList SupportedMimeTypes READ mimeTypes CONSTANT)
public:
    explicit Mpris2RootAdaptor(QObject *parent)
        : QDBusAbstractAdaptor(parent)
    {
    }
    bool canQuit() const
    {
        return false;
    }
    bool canRaise() const
    {
        return true;
    }
    bool hasTrackList() const
    {
        return false;
    }
    QString identity() const
    {
        return QStringLiteral("Arianna");
    }
    QString desktopEntry() const
    {
        return QStringLiteral("org.kde.arianna");
    }
    QStringList uriSchemes() const
    {
        return {QStringLiteral("file")};
    }
    QStringList mimeTypes() const
    {
        return {QStringLiteral("audio/mp4"), QStringLiteral("audio/x-m4b")};
    }
public Q_SLOTS:
    void Raise()
    {
    }
    void Quit()
    {
    }
};

class Mpris2PlayerAdaptor final : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.mpris.MediaPlayer2.Player")
    Q_PROPERTY(QString PlaybackStatus READ playbackStatus)
    Q_PROPERTY(double Rate READ rate WRITE setRate)
    Q_PROPERTY(QVariantMap Metadata READ metadata)
    Q_PROPERTY(double Volume READ volume WRITE setVolume)
    Q_PROPERTY(qlonglong Position READ position)
    Q_PROPERTY(double MinimumRate READ minRate CONSTANT)
    Q_PROPERTY(double MaximumRate READ maxRate CONSTANT)
    Q_PROPERTY(bool CanGoNext READ no CONSTANT)
    Q_PROPERTY(bool CanGoPrevious READ no CONSTANT)
    Q_PROPERTY(bool CanPlay READ canPlay)
    Q_PROPERTY(bool CanPause READ canPause)
    Q_PROPERTY(bool CanSeek READ canSeek)
    Q_PROPERTY(bool CanControl READ canControl)
public:
    explicit Mpris2PlayerAdaptor(Mpris2 *parent)
        : QDBusAbstractAdaptor(parent)
        , m_owner(parent)
    {
    }
    QString playbackStatus() const
    {
        if (!m_owner->m_player)
            return QStringLiteral("Stopped");
        return m_owner->m_player->playbackState() == QMediaPlayer::PlayingState
            ? QStringLiteral("Playing")
            : (m_owner->m_player->playbackState() == QMediaPlayer::PausedState ? QStringLiteral("Paused") : QStringLiteral("Stopped"));
    }
    double rate() const
    {
        return m_owner->m_player ? m_owner->m_player->playbackRate() : 1.0;
    }
    void setRate(double rate)
    {
        if (m_owner->m_player && rate >= 0.5 && rate <= 2.0) {
            m_owner->m_player->setPlaybackRate(rate);
        }
    }
    QVariantMap metadata() const
    {
        QVariantMap map;
        map.insert(QStringLiteral("mpris:trackid"), QVariant::fromValue(QDBusObjectPath(QStringLiteral("/org/mpris/MediaPlayer2/track/1"))));
        if (!m_owner->m_title.isEmpty())
            map.insert(QStringLiteral("xesam:title"), m_owner->m_title);
        if (!m_owner->m_artist.isEmpty())
            map.insert(QStringLiteral("xesam:artist"), QStringList{m_owner->m_artist});
        if (m_owner->m_artUrl.isValid())
            map.insert(QStringLiteral("mpris:artUrl"), m_owner->m_artUrl.toString());
        if (m_owner->m_player)
            map.insert(QStringLiteral("mpris:length"), qlonglong(m_owner->m_player->duration()) * 1000);
        return map;
    }
    double volume() const
    {
        return m_owner->m_audioOutput ? m_owner->m_audioOutput->volume() : 1.0;
    }
    void setVolume(double volume)
    {
        if (m_owner->m_audioOutput) {
            m_owner->m_audioOutput->setVolume(qBound(0.0, volume, 1.0));
        }
    }
    qlonglong position() const
    {
        return m_owner->m_player ? qlonglong(m_owner->m_player->position()) * 1000 : 0;
    }
    double minRate() const
    {
        return 0.5;
    }
    double maxRate() const
    {
        return 2.0;
    }
    bool no() const
    {
        return false;
    }
    bool canPlay() const
    {
        return m_owner->m_player;
    }
    bool canPause() const
    {
        return m_owner->m_player;
    }
    bool canSeek() const
    {
        return m_owner->m_player && m_owner->m_player->isSeekable();
    }
    bool canControl() const
    {
        return m_owner->m_player;
    }
public Q_SLOTS:
    void Next()
    {
    }
    void Previous()
    {
    }
    void Pause()
    {
        if (m_owner->m_player)
            m_owner->m_player->pause();
    }
    void PlayPause()
    {
        if (!m_owner->m_player)
            return;
        if (m_owner->m_player->playbackState() == QMediaPlayer::PlayingState)
            m_owner->m_player->pause();
        else
            m_owner->m_player->play();
    }
    void Stop()
    {
        if (m_owner->m_player)
            m_owner->m_player->stop();
    }
    void Play()
    {
        if (m_owner->m_player)
            m_owner->m_player->play();
    }
    void Seek(qlonglong offset)
    {
        if (canSeek()) {
            m_owner->m_player->setPosition(m_owner->m_player->position() + offset / 1000);
            Q_EMIT Seeked(position());
        }
    }
    void SetPosition(const QDBusObjectPath &, qlonglong pos)
    {
        if (canSeek()) {
            m_owner->m_player->setPosition(pos / 1000);
            Q_EMIT Seeked(position());
        }
    }
    void OpenUri(const QString &)
    {
    }
Q_SIGNALS:
    void Seeked(qlonglong position);

private:
    Mpris2 *m_owner;
};

Mpris2::Mpris2(QObject *parent)
    : QObject(parent)
{
    m_rootAdaptor = new Mpris2RootAdaptor(this);
    m_playerAdaptor = new Mpris2PlayerAdaptor(this);
    auto bus = QDBusConnection::sessionBus();
    auto service = QStringLiteral("org.mpris.MediaPlayer2.arianna");
    if (!bus.registerService(service)) {
        service += QStringLiteral(".instance") + QString::number(QCoreApplication::applicationPid());
        bus.registerService(service);
    }
    bus.registerObject(QStringLiteral("/org/mpris/MediaPlayer2"), this, QDBusConnection::ExportAdaptors);
}

void Mpris2::setPlayer(QObject *player, QObject *audioOutput, const QString &title, const QString &artist, const QUrl &artUrl)
{
    auto mediaPlayer = qobject_cast<QMediaPlayer *>(player);
    auto output = qobject_cast<QAudioOutput *>(audioOutput);
    if (m_player == mediaPlayer && m_audioOutput == output && m_title == title && m_artist == artist && m_artUrl == artUrl) {
        return;
    }
    m_player = mediaPlayer;
    m_audioOutput = output;
    m_title = title;
    m_artist = artist;
    m_artUrl = artUrl;
    notifyProperties(
        {QStringLiteral("Metadata"), QStringLiteral("PlaybackStatus"), QStringLiteral("CanPlay"), QStringLiteral("CanPause"), QStringLiteral("CanSeek")});
    if (m_player) {
        connect(m_player, &QMediaPlayer::playbackStateChanged, this, [this, mediaPlayer] {
            if (m_player == mediaPlayer) {
                notifyProperties({QStringLiteral("PlaybackStatus")});
            }
        });
        connect(m_player, &QMediaPlayer::durationChanged, this, [this, mediaPlayer] {
            if (m_player == mediaPlayer) {
                notifyProperties({QStringLiteral("Metadata")});
            }
        });
        connect(m_player, &QMediaPlayer::seekableChanged, this, [this, mediaPlayer] {
            if (m_player == mediaPlayer) {
                notifyProperties({QStringLiteral("CanSeek")});
            }
        });
    }
}

void Mpris2::clearPlayer(QObject *player)
{
    if (m_player != player)
        return;
    m_player.clear();
    m_title.clear();
    m_artist.clear();
    m_artUrl.clear();
    notifyProperties(
        {QStringLiteral("Metadata"), QStringLiteral("PlaybackStatus"), QStringLiteral("CanPlay"), QStringLiteral("CanPause"), QStringLiteral("CanSeek")});
}

void Mpris2::notifyProperties(const QStringList &properties)
{
    QVariantMap changed;
    for (const auto &name : properties) {
        if (name == QLatin1String("Metadata")) {
            changed.insert(name, m_playerAdaptor->metadata());
        } else if (name == QLatin1String("PlaybackStatus")) {
            changed.insert(name, m_playerAdaptor->playbackStatus());
        } else if (name == QLatin1String("CanPlay")) {
            changed.insert(name, m_playerAdaptor->canPlay());
        } else if (name == QLatin1String("CanPause")) {
            changed.insert(name, m_playerAdaptor->canPause());
        } else if (name == QLatin1String("CanSeek")) {
            changed.insert(name, m_playerAdaptor->canSeek());
        }
    }
    auto message = QDBusMessage::createSignal(QStringLiteral("/org/mpris/MediaPlayer2"),
                                              QStringLiteral("org.freedesktop.DBus.Properties"),
                                              QStringLiteral("PropertiesChanged"));
    message << QStringLiteral("org.mpris.MediaPlayer2.Player") << changed << QStringList{};
    QDBusConnection::sessionBus().send(message);
}

#include "mpris2.moc"

#else

Mpris2::Mpris2(QObject *parent)
    : QObject(parent)
{
}

void Mpris2::setPlayer(QObject *, QObject *, const QString &, const QString &, const QUrl &)
{
}

void Mpris2::clearPlayer(QObject *)
{
}

#endif
