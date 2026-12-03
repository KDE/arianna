// SPDX-FileCopyrightText: none
// SPDX-License-Identifier: LGPL-2.0-or-later

#include "quoteimage.h"

#include <QByteArray>
#include <QSaveFile>

bool QuoteImage::save(const QUrl &destination, const QString &pngBase64) const
{
    if (!destination.isLocalFile()) {
        return false;
    }

    const auto png = QByteArray::fromBase64Encoding(pngBase64.toLatin1(), QByteArray::AbortOnBase64DecodingErrors);
    if (!png || !png.decoded.startsWith("\x89PNG\r\n\x1a\n")) {
        return false;
    }

    QSaveFile file(destination.toLocalFile());
    return file.open(QIODevice::WriteOnly) && file.write(png.decoded) == png.decoded.size() && file.commit();
}

#include "moc_quoteimage.cpp"
