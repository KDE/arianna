// SPDX-FileCopyrightText: 2022 Carl Schwan <carl@carlschwan.eu>
// SPDX-License-Identifier: LGPL-2.1-only or LGPL-3.0-only or LicenseRef-KDE-Accepted-LGPL

#include "manualcontentlister.h"
#include "bookformats.h"
#include "contentquery.h"
#include <QDebug>
#include <QFileInfo>
#include <QMimeDatabase>
#include <QUrl>
#include <QVariant>

class ManualContentLister::Private
{
public:
    Private(ManualContentLister *qq)
        : q(qq)
    {
    }
    ManualContentLister *q = nullptr;
    QList<ContentQuery *> queries;
    QMimeDatabase mimeDatabase;
};

ManualContentLister::ManualContentLister(QObject *parent)
    : ContentListerBase(parent)
    , d(std::make_unique<ManualContentLister::Private>(this))
{
}

ManualContentLister::~ManualContentLister() = default;

void ManualContentLister::startSearch(const QList<ContentQuery *> &queries)
{
    d->queries = queries;
}

bool ManualContentLister::addFiles(const QList<QUrl> &filePaths)
{
    bool allSucceeded = true;

    for (const QUrl &filePath : filePaths) {
        const QFileInfo file(filePath.toLocalFile());
        if (!file.isFile()) {
            allSucceeded = false;
            continue;
        }

        const auto path = file.absoluteFilePath();
        const auto mimeType = d->mimeDatabase.mimeTypeForFile(file).name();
        bool mimeTypeAccepted = false;

        for (const auto &query : std::as_const(d->queries)) {
            if (query->mimeTypes().contains(mimeType)) {
                mimeTypeAccepted = true;
                break;
            }
        }

        // Explicit imports also accept formats outside the automatic discovery query.
        if (!mimeTypeAccepted && !BookFormats::supportsFileName(path)) {
            allSucceeded = false;
            continue;
        }

        auto metadata = ContentListerBase::metaDataForFile(path);
        Q_EMIT fileFound(path, metadata);
    }

    return allSucceeded;
}

#include "moc_manualcontentlister.cpp"
