// SPDX-FileCopyrightText: none
// SPDX-License-Identifier: LGPL-2.0-or-later

#pragma once

#include <QObject>
#include <QString>
#include <QUrl>
#include <qqmlintegration.h>

class QuoteImage : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    Q_INVOKABLE bool save(const QUrl &destination, const QString &pngBase64) const;
};
