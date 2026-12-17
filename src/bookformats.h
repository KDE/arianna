// SPDX-FileCopyrightText: none
// SPDX-License-Identifier: LGPL-2.0-or-later

#pragma once

#include <QLatin1StringView>
#include <QString>

#include <algorithm>
#include <array>

namespace BookFormats
{
using namespace Qt::StringLiterals;

inline constexpr auto pdfSuffix = ".pdf"_L1;
inline constexpr auto audiobookSuffix = ".m4b"_L1;
inline constexpr std::array
    suffixes{".epub"_L1, pdfSuffix, ".cbz"_L1, ".fb2"_L1, ".fb2.zip"_L1, ".fbz"_L1, ".fb2zip"_L1, ".mobi"_L1, ".azw3"_L1, audiobookSuffix};

inline bool isAudiobook(const QString &fileName)
{
    return fileName.endsWith(audiobookSuffix, Qt::CaseInsensitive);
}

inline bool supportsFileName(const QString &fileName)
{
    return std::any_of(suffixes.cbegin(), suffixes.cend(), [&fileName](QLatin1StringView suffix) {
        return fileName.endsWith(suffix, Qt::CaseInsensitive);
    });
}

inline bool supportsDiscovery(const QString &fileName)
{
    return !fileName.endsWith(pdfSuffix, Qt::CaseInsensitive) && supportsFileName(fileName);
}
}
