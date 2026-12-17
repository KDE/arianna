// SPDX-FileCopyrightText: 2026 Carl Schwan <carl@carlschwan.eu>
// SPDX-FileCopyrightText: 2014 Sujith Haridasan <sujith.haridasan@kdemail.net>
// SPDX-FileCopyrightText: 2014 Ashish Madeti <ashishmadeti@gmail.com>
// SPDX-FileCopyrightText: 2016 Matthieu Gallien <matthieu.gallien@yahoo.fr>
// SPDX-License-Identifier: GPL-3.0-or-later

#pragma once

#include <QObject>
#include <QPointer>
#include <QUrl>
#include <qqmlintegration.h>

class QMediaPlayer;
class QAudioOutput;
class Mpris2PlayerAdaptor;
class Mpris2RootAdaptor;

class Mpris2 final : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
public:
    explicit Mpris2(QObject *parent = nullptr);
    Q_INVOKABLE void setPlayer(QObject *player, QObject *audioOutput, const QString &title, const QString &artist, const QUrl &artUrl);
    Q_INVOKABLE void clearPlayer(QObject *player);

private:
    void notifyProperties(const QStringList &properties);
    friend class Mpris2PlayerAdaptor;
    friend class Mpris2RootAdaptor;
    QPointer<QMediaPlayer> m_player;
    QPointer<QAudioOutput> m_audioOutput;
    QString m_title;
    QString m_artist;
    QUrl m_artUrl;
    Mpris2PlayerAdaptor *m_playerAdaptor = nullptr;
    Mpris2RootAdaptor *m_rootAdaptor = nullptr;
};
