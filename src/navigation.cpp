// SPDX-FileCopyrightText: 2022 Carl Schwan <carl@carlschwan.eu>
// SPDX-License-Identifier: LGPL-2.1-only or LGPL-3.0-only or LicenseRef-KDE-Accepted-LGPL

#include "navigation.h"
#include "bookformats.h"

#include <QFileInfo>
#include <QUrl>
#include <QUuid>

Navigation::Navigation(QObject *parent)
    : QObject(parent)
    , m_bookServerToken(QUuid::createUuid().toString(QUuid::WithoutBraces))
{
}

QString Navigation::bookServerToken() const
{
    return m_bookServerToken;
}

QStringList Navigation::bookFilePatterns() const
{
    QStringList patterns;
    for (const auto suffix : BookFormats::suffixes) {
        patterns.append(QStringLiteral("*") + suffix);
    }
    return patterns;
}

QString Navigation::bookUrl(const QString &fileName) const
{
    return QUrl::fromLocalFile(QFileInfo(fileName).absoluteFilePath()).toString(QUrl::FullyEncoded);
}

bool Navigation::isAudiobook(const QString &fileName) const
{
    return BookFormats::isAudiobook(fileName);
}

#include "moc_navigation.cpp"
