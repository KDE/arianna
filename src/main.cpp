// SPDX-FileCopyrightText: 2022 Carl Schwan <carl@carlschwan.eu>
// SPDX-License-Identifier: LGPL-2.1-only or LGPL-3.0-only or LicenseRef-KDE-Accepted-LGPL

#include <QCommandLineParser>
#include <QDir>
#include <QFontDatabase>
#include <QNetworkProxy>
#include <QNetworkProxyFactory>
#include <QQmlApplicationEngine>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QtWebEngineQuick>

#include <QApplication>

#include <KAboutData>
#include <KConfig>
#include <KCrash>
#include <KDBusService>
#include <KLocalizedQmlContext>
#include <KLocalizedString>
#include <KWindowConfig>
#include <KWindowSystem>
#include <KirigamiAppDefaults>
#include <QStringLiteral>

#include "arianna-version.h"
#include "bookdatabase.h"
#include "bookformats.h"
#include "bookserver.h"
#include "navigation.h"

int main(int argc, char *argv[])
{
    QNetworkProxyFactory::setUseSystemConfiguration(true);
    QtWebEngineQuick::initialize();

    QApplication app(argc, argv);

    KirigamiAppDefaults::apply(&app);

    KLocalizedString::setApplicationDomain(QByteArrayLiteral("arianna"));

    auto about = KAboutData::fromAppStreamId(QStringLiteral("org.kde.arianna"));
    about.setVersion(ARIANNA_VERSION_STRING);
    about.addAuthor(i18n("Niccolò Venerandi"), i18n("Maintainer"), QStringLiteral("niccolo@venerandi.com"));
    about.addAuthor(i18n("Carl Schwan"), i18n("Maintainer"), QStringLiteral("carl@carlschwan.eu"));
    about.setTranslator(i18nc("NAME OF TRANSLATORS", "Your names"), i18nc("EMAIL OF TRANSLATORS", "Your emails"));
    about.setOrganizationDomain("kde.org");
    about.setBugAddress("https://bugs.kde.org/describecomponents.cgi?product=arianna");

    KAboutData::setApplicationData(about);

    QGuiApplication::setWindowIcon(QIcon::fromTheme(QStringLiteral("org.kde.arianna")));

    KDBusService service(KDBusService::Unique);
    QQmlApplicationEngine engine;
    KLocalization::setupLocalizedContext(&engine);

    QCommandLineParser parser;
    parser.setApplicationDescription(i18n("E-book reader"));
    parser.addPositionalArgument(QStringLiteral("file"), i18n("Book file to open"));

    about.setupCommandLine(&parser);
    parser.process(app);
    about.processCommandLine(&parser);

    KirigamiAppDefaults::load("org.kde.arianna", "Main", &engine);
    if (engine.rootObjects().isEmpty()) {
        return -1;
    }

    auto navigation = engine.singletonInstance<Navigation *>("org.kde.arianna", "Navigation");

    BookServer bookServer(navigation->bookServerToken());

    const auto openBook = [navigation](const QString &fileName, const QString &workingDirectory) {
        const QUrl url(fileName);
        const auto localFile = url.isLocalFile() ? url.toLocalFile() : fileName;
        if (BookFormats::isAudiobook(localFile)) {
            Q_EMIT navigation->importAudiobook(QUrl::fromLocalFile(QDir(workingDirectory).absoluteFilePath(localFile)));
            return;
        }

        const auto entry = BookDatabase::self().loadEntry(fileName);
        if (entry) {
            Q_EMIT navigation->openBook(fileName, entry->locations, entry->currentLocation, *entry);
        } else {
            Q_EMIT navigation->openBook(fileName, {}, {}, BookEntry{});
        }
    };

    QObject::connect(&service, &KDBusService::activateRequested, &engine, [&engine, openBook](const QStringList &arguments, const QString &workingDirectory) {
        const auto rootObjects = engine.rootObjects();
        for (auto obj : rootObjects) {
            auto view = qobject_cast<QQuickWindow *>(obj);
            if (view) {
                KWindowSystem::updateStartupId(view);
                KWindowSystem::activateWindow(view);

                if (arguments.count() > 1) {
                    openBook(arguments[1], workingDirectory);
                }
                return;
            }
        }
    });

    const QStringList args = parser.positionalArguments();
    if (!args.isEmpty()) {
        openBook(args[0], QDir::currentPath());
    }

    return QCoreApplication::exec();
}
