// SPDX-FileCopyrightText: 2015 Dan Leinir Turthra Jensen <admin@leinir.dk>
// SPDX-License-Identifier: LGPL-2.1-only or LGPL-3.0-only or LicenseRef-KDE-Accepted-LGPL

#include "booklistmodel.h"

#include "bookdatabase.h"
#include "bookformats.h"

#include <KFileMetaData/Extractor>
#include <KFileMetaData/ExtractorCollection>
#include <KFileMetaData/SimpleExtractionResult>
#include <KFileMetaData/UserMetaData>

#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QImage>
#include <QMimeDatabase>
#include <QStandardPaths>
#include <QTimer>
#include <QUrl>
#include <QUuid>

#include "epubcontainer.h"

#include <QChar>
#include <QLoggingCategory>
#include <arianna_debug.h>

using namespace Qt::StringLiterals;

namespace
{
KFileMetaData::SimpleExtractionResult extractMetadata(const QString &fileName, KFileMetaData::ExtractionResult::Flags flags)
{
    const auto mimeType = QMimeDatabase().mimeTypeForFile(fileName).name();
    static const KFileMetaData::ExtractorCollection extractors;
    KFileMetaData::SimpleExtractionResult result(fileName, mimeType, flags);
    for (auto *extractor : extractors.fetchExtractors(mimeType)) {
        extractor->extract(&result);
    }
    return result;
}

void applyMetadata(BookEntry &entry, const KFileMetaData::SimpleExtractionResult &result)
{
    using namespace KFileMetaData;
    const auto properties = result.properties();

    const auto title = properties.value(Property::Title).toString().trimmed();
    const auto album = properties.value(Property::Album).toString().trimmed();
    const auto metadataTitle = title.isEmpty() ? album : title;
    if (!metadataTitle.isEmpty()) {
        entry.title = metadataTitle;
    }
    if (BookFormats::isAudiobook(entry.filename)) {
        entry.series.clear();
        entry.seriesNumbers.clear();
        if (!title.isEmpty() && !album.isEmpty() && title != album) {
            entry.series.append(album);
            entry.seriesNumbers.append(properties.value(Property::TrackNumber).toString());
        }
    }
    if (BookFormats::isAudiobook(entry.filename)) {
        const auto narrators = properties.values(Property::Performer);
        entry.narrator.clear();
        for (const auto &narrator : narrators) {
            const auto name = narrator.toString().trimmed();
            if (!name.isEmpty() && !entry.narrator.contains(name)) {
                entry.narrator.append(name);
            }
        }
    }
    auto authors = properties.values(Property::Author);
    if (authors.isEmpty()) {
        authors = properties.values(Property::AlbumArtist);
    }
    if (authors.isEmpty()) {
        authors = properties.values(Property::Artist);
    }
    if (!authors.isEmpty()) {
        entry.author.clear();
        for (const auto &author : authors) {
            const auto name = author.toString().trimmed();
            if (!name.isEmpty() && !entry.author.contains(name)) {
                entry.author.append(name);
            }
        }
    }
    const auto publisher = properties.value(Property::Publisher).toString().trimmed();
    if (!publisher.isEmpty()) {
        entry.publisher = publisher;
    }
    const auto language = properties.value(Property::Language).toString().trimmed();
    if (!language.isEmpty()) {
        entry.language = language;
    }
    const auto rights = properties.value(Property::Copyright).toString().trimmed();
    if (!rights.isEmpty()) {
        entry.rights = rights;
    }
    const auto description = properties.value(Property::Description).toString().trimmed();
    if (!description.isEmpty()) {
        entry.description = description.split(QLatin1Char('\n'), Qt::SkipEmptyParts);
    }
    auto subjects = properties.values(Property::Subject);
    if (subjects.isEmpty()) {
        subjects = properties.values(Property::Genre);
    }
    if (subjects.isEmpty()) {
        subjects = properties.values(Property::Keywords);
    }
    if (!subjects.isEmpty()) {
        entry.genres.clear();
        for (const auto &subject : subjects) {
            const auto value = subject.toString().trimmed();
            if (!value.isEmpty() && !entry.genres.contains(value)) {
                entry.genres.append(value);
            }
        }
    }
    const auto cover = QImage::fromData(result.imageData().value(EmbeddedImageData::FrontCover));
    if (!cover.isNull()) {
        entry.thumbnail = entry.saveCover(cover, entry.thumbnail);
    }
}
}

class BookListModel::Private
{
public:
    Private()
        : contentModel(nullptr)
        , newlyAddedCategoryModel(nullptr)
        , authorCategoryModel(nullptr)
        , seriesCategoryModel(nullptr)
        , publisherCategoryModel(nullptr)
        , keywordCategoryModel(nullptr)
        , folderCategoryModel(nullptr)
        , cacheLoaded(false) {};

    QList<BookEntry> entries;

    ContentList *contentModel;
    CategoryEntriesModel *newlyAddedCategoryModel;
    CategoryEntriesModel *authorCategoryModel;
    CategoryEntriesModel *seriesCategoryModel;
    CategoryEntriesModel *publisherCategoryModel;
    CategoryEntriesModel *keywordCategoryModel;
    CategoryEntriesModel *folderCategoryModel;

    bool cacheLoaded;

    void initializeSubModels(BookListModel *q)
    {
        if (!newlyAddedCategoryModel) {
            newlyAddedCategoryModel = new CategoryEntriesModel(q);
            connect(q, &CategoryEntriesModel::entryDataUpdated, newlyAddedCategoryModel, &CategoryEntriesModel::entryDataUpdated);
            connect(q, &CategoryEntriesModel::entryRemoved, newlyAddedCategoryModel, &CategoryEntriesModel::entryRemoved);
            Q_EMIT q->newlyAddedCategoryModelChanged();
        }
        if (!authorCategoryModel) {
            authorCategoryModel = new CategoryEntriesModel(q);
            connect(q, &CategoryEntriesModel::entryDataUpdated, authorCategoryModel, &CategoryEntriesModel::entryDataUpdated);
            connect(q, &CategoryEntriesModel::entryRemoved, authorCategoryModel, &CategoryEntriesModel::entryRemoved);
            Q_EMIT q->authorCategoryModelChanged();
        }
        if (!seriesCategoryModel) {
            seriesCategoryModel = new CategoryEntriesModel(q);
            connect(q, &CategoryEntriesModel::entryDataUpdated, seriesCategoryModel, &CategoryEntriesModel::entryDataUpdated);
            connect(q, &CategoryEntriesModel::entryRemoved, seriesCategoryModel, &CategoryEntriesModel::entryRemoved);
            Q_EMIT q->seriesCategoryModelChanged();
        }
        if (!publisherCategoryModel) {
            publisherCategoryModel = new CategoryEntriesModel(q);
            connect(q, &CategoryEntriesModel::entryDataUpdated, publisherCategoryModel, &CategoryEntriesModel::entryDataUpdated);
            connect(q, &CategoryEntriesModel::entryRemoved, publisherCategoryModel, &CategoryEntriesModel::entryRemoved);
            Q_EMIT q->publisherCategoryModelChanged();
        }
        if (!keywordCategoryModel) {
            keywordCategoryModel = new CategoryEntriesModel(q);
            connect(q, &CategoryEntriesModel::entryDataUpdated, keywordCategoryModel, &CategoryEntriesModel::entryDataUpdated);
            connect(q, &CategoryEntriesModel::entryRemoved, keywordCategoryModel, &CategoryEntriesModel::entryRemoved);
            Q_EMIT q->keywordCategoryModelChanged();
        }
        if (!folderCategoryModel) {
            folderCategoryModel = new CategoryEntriesModel(q);
            connect(q, &CategoryEntriesModel::entryDataUpdated, folderCategoryModel, &CategoryEntriesModel::entryDataUpdated);
            connect(q, &CategoryEntriesModel::entryRemoved, folderCategoryModel, &CategoryEntriesModel::entryRemoved);
            q->folderCategoryModel();
        }
    }

    void addEntry(BookListModel *q, const BookEntry &entry)
    {
        entries.append(entry);
        q->append(entry);
        for (int i = 0; i < entry.author.size(); i++) {
            authorCategoryModel->addCategoryEntry(entry.author.at(i), entry);
        }
        for (int i = 0; i < entry.series.size(); i++) {
            seriesCategoryModel->addCategoryEntry(entry.series.at(i), entry, SeriesRole);
        }
        if (newlyAddedCategoryModel->indexOfFile(entry.filename) == -1) {
            newlyAddedCategoryModel->append(entry, CreatedRole);
        }
        publisherCategoryModel->addCategoryEntry(entry.publisher, entry);
        QUrl url(entry.filename.left(entry.filename.lastIndexOf(QLatin1Char('/'))));
        folderCategoryModel->addCategoryEntry(url.path().mid(1), entry);
        if (folderCategoryModel->indexOfFile(entry.filename) == -1) {
            folderCategoryModel->append(entry);
        }
        for (int i = 0; i < entry.genres.size(); i++) {
            keywordCategoryModel->addCategoryEntry(entry.genres.at(i), entry, GenreRole);
        }
    }

    void loadCache(BookListModel *q)
    {
        QList<BookEntry> entries = BookDatabase::self().loadEntries();
        if (!entries.isEmpty()) {
            initializeSubModels(q);
        }
        const QMimeDatabase mimeDatabase;
        int i = 0;
        for (BookEntry &entry : entries) {
            /*
             * This might turn out a little slow, but we should avoid having entries
             * that do not exist. If we end up with slowdown issues when loading the
             * cache this would be a good place to start investigating.
             */
            if (QFileInfo::exists(entry.filename)) {
                if (mimeDatabase.mimeTypeForFile(entry.filename).name() != "application/epub+zip"_L1) {
                    const auto previous = entry;
                    const auto result =
                        extractMetadata(entry.filename, KFileMetaData::ExtractionResult::ExtractMetaData | KFileMetaData::ExtractionResult::ExtractImageData);
                    applyMetadata(entry, result);
                    if (entry.title != previous.title) {
                        BookDatabase::self().updateEntry(entry.filename, QStringLiteral("title"), entry.title);
                    }
                    if (entry.author != previous.author) {
                        BookDatabase::self().updateEntry(entry.filename, QStringLiteral("author"), entry.author);
                    }
                    if (entry.narrator != previous.narrator) {
                        BookDatabase::self().updateEntry(entry.filename, QStringLiteral("narrator"), entry.narrator);
                    }
                    if (entry.series != previous.series) {
                        BookDatabase::self().updateEntry(entry.filename, QStringLiteral("series"), entry.series);
                    }
                    if (entry.seriesNumbers != previous.seriesNumbers) {
                        BookDatabase::self().updateEntry(entry.filename, QStringLiteral("seriesNumbers"), entry.seriesNumbers);
                    }
                    if (entry.publisher != previous.publisher) {
                        BookDatabase::self().updateEntry(entry.filename, QStringLiteral("publisher"), entry.publisher);
                    }
                    if (entry.language != previous.language) {
                        BookDatabase::self().updateEntry(entry.filename, QStringLiteral("language"), entry.language);
                    }
                    if (entry.rights != previous.rights) {
                        BookDatabase::self().updateEntry(entry.filename, QStringLiteral("rights"), entry.rights);
                    }
                    if (entry.description != previous.description) {
                        BookDatabase::self().updateEntry(entry.filename, QStringLiteral("description"), entry.description);
                    }
                    if (entry.genres != previous.genres) {
                        BookDatabase::self().updateEntry(entry.filename, QStringLiteral("genres"), entry.genres);
                    }
                    if (entry.thumbnail != previous.thumbnail) {
                        BookDatabase::self().updateEntry(entry.filename, QStringLiteral("thumbnail"), entry.thumbnail);
                    }
                } else if (entry.thumbnail.isEmpty() && mimeDatabase.mimeTypeForFile(entry.filename).name() == "application/epub+zip"_L1) {
                    EPubContainer epub(nullptr);
                    if (epub.openFile(entry.filename)) {
                        entry.thumbnail = entry.saveCover(epub.coverImage());
                        if (!entry.thumbnail.isEmpty()) {
                            BookDatabase::self().updateEntry(entry.filename, QStringLiteral("thumbnail"), entry.thumbnail);
                        }
                    }
                }
                addEntry(q, entry);
                if (++i % 100 == 0) {
                    Q_EMIT q->countChanged();
                    qApp->processEvents();
                }
            } else {
                BookDatabase::self().removeEntry(entry);
            }
        }
        cacheLoaded = true;
        Q_EMIT q->cacheLoadedChanged();
    }
};

BookListModel::BookListModel(QObject *parent)
    : CategoryEntriesModel(parent)
    , d(std::make_unique<Private>())
{
}

BookListModel::~BookListModel() = default;

void BookListModel::componentComplete()
{
    QTimer::singleShot(0, this, [this]() {
        d->loadCache(this);
    });
}

bool BookListModel::cacheLoaded() const
{
    return d->cacheLoaded;
}

void BookListModel::setContentModel(ContentList *newModel)
{
    if (d->contentModel) {
        d->contentModel->disconnect(this);
    }
    d->contentModel = newModel;
    if (d->contentModel) {
        connect(d->contentModel, &QAbstractItemModel::rowsInserted, this, &BookListModel::contentModelItemsInserted);
    }
    Q_EMIT contentModelChanged();
}

ContentList *BookListModel::contentModel() const
{
    return d->contentModel;
}

void BookListModel::contentModelItemsInserted(QModelIndex index, int first, int last)
{
    d->initializeSubModels(this);

    // Process items in batches for better performance
    QList<BookEntry> newEntries;
    newEntries.reserve(last - first + 1);

    for (int i = first; i < last + 1; ++i) {
        const auto contentIndex = d->contentModel->index(i, 0, index);
        QVariant filePath = d->contentModel->data(contentIndex, ContentList::FilePathRole);
        BookEntry entry;
        entry.filename = filePath.toUrl().toLocalFile();
        QStringList splitName = entry.filename.split(QLatin1Char('/'));
        if (!splitName.isEmpty())
            entry.filetitle = splitName.takeLast();
        if (!splitName.isEmpty()) {
            entry.series = QStringList{};
            entry.seriesNumbers = QStringList{QStringLiteral("0")};
            entry.seriesVolumes = QStringList{QStringLiteral("0")};
        }
        // just in case we end up without a title... using complete basename here,
        // as we would rather have "book one. part two" and the odd "book one - part two.tar"
        QFileInfo fileinfo(entry.filename);
        entry.title = fileinfo.completeBaseName();

        KFileMetaData::UserMetaData data(entry.filename);
        entry.rating = data.rating();
        entry.comment = data.userComment();
        entry.tags = data.tags();

        QVariantHash metadata = d->contentModel->data(contentIndex, ContentList::MetadataRole).toHash();
        QVariantHash::const_iterator it = metadata.constBegin();
        for (; it != metadata.constEnd(); it++) {
            if (it.key() == QLatin1String("author")) {
                entry.author = it.value().toStringList();
            } else if (it.key() == QLatin1String("title")) {
                entry.title = it.value().toString().trimmed();
            } else if (it.key() == QLatin1String("publisher")) {
                entry.publisher = it.value().toString().trimmed();
            } else if (it.key() == QLatin1String("created")) {
                entry.created = it.value().toDateTime();
            } else if (it.key() == QLatin1String("currentLocation")) {
                entry.currentLocation = it.value().toString();
            } else if (it.key() == QLatin1String("currentProgress")) {
                entry.currentProgress = it.value().toInt();
            } else if (it.key() == QLatin1String("comments")) {
                entry.comment = it.value().toString();
            } else if (it.key() == QLatin1String("tags")) {
                entry.tags = it.value().toStringList();
            } else if (it.key() == QLatin1String("rating")) {
                entry.rating = it.value().toInt();
            }
        }
        if (QMimeDatabase().mimeTypeForFile(entry.filename).name() == "application/epub+zip"_L1) {
            EPubContainer epub(nullptr);
            epub.openFile(entry.filename);
            const auto titles = epub.metadata(QStringLiteral("title"));
            if (!titles.isEmpty()) {
                entry.title = titles[0];
            }
            entry.author = epub.metadata(QStringLiteral("creator"));
            entry.rights = epub.metadata(QStringLiteral("rights")).join(QStringLiteral(", "));
            entry.source = epub.metadata(QStringLiteral("source")).join(QStringLiteral(", "));
            entry.identifier = epub.metadata(QStringLiteral("identifier")).join(QStringLiteral(", "));
            entry.language = epub.metadata(QStringLiteral("language")).join(QStringLiteral(", "));
            entry.genres = epub.metadata(QStringLiteral("subject"));
            entry.publisher = epub.metadata(QStringLiteral("publisher")).join(QStringLiteral(", "));

            entry.thumbnail = entry.saveCover(epub.coverImage());

            const auto collections = epub.collections();
            for (const auto &collection : collections) {
                entry.series.append(collection.name);
                entry.seriesVolumes.append(QString::number(collection.position));
            }
        } else {
            const auto result =
                extractMetadata(entry.filename, KFileMetaData::ExtractionResult::ExtractMetaData | KFileMetaData::ExtractionResult::ExtractImageData);
            applyMetadata(entry, result);
        }

        newEntries.append(entry);
    }

    // Batch process the entries
    for (const BookEntry &entry : std::as_const(newEntries)) {
        d->addEntry(this, entry);
        BookDatabase::self().addEntry(entry);
    }

    Q_EMIT countChanged();
}

CategoryEntriesModel *BookListModel::newlyAddedCategoryModel() const
{
    return d->newlyAddedCategoryModel;
}

CategoryEntriesModel *BookListModel::authorCategoryModel() const
{
    return d->authorCategoryModel;
}

CategoryEntriesModel *BookListModel::seriesCategoryModel() const
{
    return d->seriesCategoryModel;
}

CategoryEntriesModel *BookListModel::seriesModelForEntry(const QString &fileName)
{
    for (const BookEntry &entry : std::as_const(d->entries)) {
        if (entry.filename == fileName) {
            return d->seriesCategoryModel->leafModelForEntry(entry);
        }
    }
    return nullptr;
}

CategoryEntriesModel *BookListModel::publisherCategoryModel() const
{
    return d->publisherCategoryModel;
}

CategoryEntriesModel *BookListModel::keywordCategoryModel() const
{
    return d->keywordCategoryModel;
}

CategoryEntriesModel *BookListModel::folderCategoryModel() const
{
    return d->folderCategoryModel;
}

int BookListModel::count() const
{
    return d->entries.count();
}

void BookListModel::setBookData(const QString &fileName, const QString &property, const QString &value)
{
    for (BookEntry &entry : d->entries) {
        if (entry.filename == fileName) {
            if (property == QStringLiteral("currentLocation")) {
                entry.currentLocation = value;
                BookDatabase::self().updateEntry(entry.filename, property, {value});
            } else if (property == QStringLiteral("currentProgress")) {
                entry.currentProgress = value.toInt();
                BookDatabase::self().updateEntry(entry.filename, property, QVariant(value.toInt()));
            } else if (property == QStringLiteral("locations")) {
                entry.locations = value;
                BookDatabase::self().updateEntry(entry.filename, property, {value});
            } else if (property == QStringLiteral("rating")) {
                entry.rating = value.toInt();
                BookDatabase::self().updateEntry(entry.filename, property, QVariant(value.toInt()));
            } else if (property == QStringLiteral("tags")) {
                entry.tags = value.split(QLatin1Char(','));
                BookDatabase::self().updateEntry(entry.filename, property, QVariant(value.split(QLatin1Char(','))));
            } else if (property == QStringLiteral("comment")) {
                entry.comment = value;
                BookDatabase::self().updateEntry(entry.filename, property, QVariant(value));
            }
            Q_EMIT entryDataUpdated(entry);
            break;
        }
    }
}

void BookListModel::removeBook(const QString &fileName, bool deleteFile)
{
    if (deleteFile) {
        // KIO::DeleteJob *job = KIO::del(QUrl::fromLocalFile(fileName), KIO::HideProgressInfo);
        // job->start();
    }

    for (const BookEntry &entry : std::as_const(d->entries)) {
        if (entry.filename == fileName) {
            Q_EMIT entryRemoved(entry);
            BookDatabase::self().removeEntry(entry);
            break;
        }
    }
}

QStringList BookListModel::knownBookFiles() const
{
    QStringList files;
    for (const auto &entry : std::as_const(d->entries)) {
        files.append(entry.filename);
    }
    return files;
}

#include "moc_booklistmodel.cpp"
