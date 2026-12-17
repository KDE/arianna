// SPDX-FileCopyrightText: 2022 Carl Schwan <carl@carlschwan.eu>
// SPDX-License-Identifier: LGPL-2.1-only or LGPL-3.0-only or LicenseRef-KDE-Accepted-LGPL

#include "navigation.h"
#include "bookformats.h"

#include <QFileInfo>
#include <QUrl>
#include <QUuid>

#ifdef HAVE_FFMPEG
extern "C" {
#include <libavformat/avformat.h>
#include <libavutil/mathematics.h>
}
#endif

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

QList<AudiobookChapter> Navigation::audiobookChapters(const QString &fileName) const
{
    QList<AudiobookChapter> chapters;
#ifdef HAVE_FFMPEG
    if (!BookFormats::hasAudiobookChapters(fileName) || !QFileInfo(fileName).isFile()) {
        return chapters;
    }

    AVFormatContext *context = nullptr;
    AVDictionary *options = nullptr;
    av_dict_set(&options, "protocol_whitelist", "file", 0);
    const auto path = QFileInfo(fileName).absoluteFilePath().toUtf8();
    const int result = avformat_open_input(&context, path.constData(), av_find_input_format("mov"), &options);
    av_dict_free(&options);
    if (result < 0) {
        return chapters;
    }

    chapters.reserve(context->nb_chapters);
    constexpr AVRational milliseconds{1, 1000};
    for (unsigned int i = 0; i < context->nb_chapters; ++i) {
        const auto *chapter = context->chapters[i];
        const auto *title = av_dict_get(chapter->metadata, "title", nullptr, 0);
        const auto start = av_rescale_q(chapter->start, chapter->time_base, milliseconds);
        const auto end = av_rescale_q(chapter->end, chapter->time_base, milliseconds);
        if (start >= 0 && end > start) {
            AudiobookChapter chapter;
            chapter.title = title ? QString::fromUtf8(title->value) : QString{};
            chapter.start = start;
            chapter.duration = end - start;
            chapters.append(chapter);
        }
    }
    avformat_close_input(&context);
#else
    Q_UNUSED(fileName);
#endif
    return chapters;
}

#include "moc_navigation.cpp"
