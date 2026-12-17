# SPDX-FileCopyrightText: 2021 Carl Schwan <carlschwan@kde.org>
# SPDX-License-Identifier: BSD-2-Clause

add_library(arianna_static STATIC)

ecm_add_qml_module(arianna_static
    GENERATE_PLUGIN_SOURCE
    OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/src/org/kde/arianna # Shuts up an annoying upstream Qt warning
    URI org.kde.arianna
)

file(GLOB foliate_pdf_assets CONFIGURE_DEPENDS
    RELATIVE ${CMAKE_CURRENT_SOURCE_DIR}
    qml/foliate-js/vendor/pdfjs/cmaps/*.bcmap
    qml/foliate-js/vendor/pdfjs/standard_fonts/*.pfb
    qml/foliate-js/vendor/pdfjs/standard_fonts/*.ttf
)

qt_target_qml_sources(arianna_static
    QML_FILES
        qml/Main.qml
        qml/AudiobookPage.qml
        qml/BookDetailsPage.qml
        qml/SettingsPage.qml
        qml/ColorSchemeDelegate.qml
        qml/LibraryPage.qml
        qml/EpubViewerPage.qml
        qml/TableOfContentDrawer.qml
        qml/GridBrowserDelegate.qml
        qml/SearchModel.qml
    RESOURCES
        qml/main.html
        qml/reader.js
        qml/foliate-js/reader.html
        qml/markup.js

        qml/foliate-js/vendor/pdfjs/pdf.mjs
        qml/foliate-js/vendor/pdfjs/pdf.worker.mjs
        qml/foliate-js/vendor/pdfjs/annotation_layer_builder.css
        qml/foliate-js/vendor/pdfjs/text_layer_builder.css
        qml/foliate-js/vendor/pdfjs/cmaps/LICENSE
        qml/foliate-js/vendor/pdfjs/standard_fonts/LICENSE_FOXIT
        qml/foliate-js/vendor/pdfjs/standard_fonts/LICENSE_LIBERATION
        ${foliate_pdf_assets}
        qml/foliate-js/vendor/fflate.js
        qml/foliate-js/vendor/zip.js

        qml/foliate-js/comic-book.js
        qml/foliate-js/dict.js
        qml/foliate-js/epub.js
        qml/foliate-js/epubcfi.js
        qml/foliate-js/fb2.js
        qml/foliate-js/fixed-layout.js
        qml/foliate-js/footnotes.js
        qml/foliate-js/mobi.js
        qml/foliate-js/opds.js
        qml/foliate-js/overlayer.js
        qml/foliate-js/paginator.js
        qml/foliate-js/pdf.js
        qml/foliate-js/pdf-polyfill.mjs
        qml/foliate-js/pdf-worker.mjs
        qml/foliate-js/progress.js
        qml/foliate-js/reader.js
        qml/foliate-js/search.js
        qml/foliate-js/text-walker.js
        qml/foliate-js/tts.js
        qml/foliate-js/uri-template.js
        qml/foliate-js/view.js
        qml/foliate-js/quote-image.js

        qml/jszip.min.js
        qml/utils.js
)

ecm_qt_declare_logging_category(arianna_static
    HEADER arianna_debug.h
    IDENTIFIER ARIANNA_LOG
    CATEGORY_NAME org.kde.arianna
    DESCRIPTION "arianna"
    EXPORT ARIANNA
)

target_sources(arianna_static PRIVATE
    clipboard.cpp
    clipboard.h
    quoteimage.cpp
    quoteimage.h
    format.cpp
    format.h
    bookdatabase.cpp
    bookdatabase.h
    bookformats.h
    bookserver.cpp
    bookserver.h
    categoryentriesmodel.cpp
    categoryentriesmodel.h
    colorschemer.cpp
    colorschemer.h
    booklistmodel.cpp
    booklistmodel.h
    epubcontainer.cpp
    epubcontainer.h
    tableofcontentmodel.cpp
    tableofcontentmodel.h
    navigation.cpp
    navigation.h
    mpris2.cpp
    mpris2.h
    contentlist/contentlist.cpp
    contentlist/contentlist.h
    contentlist/contentquery.cpp
    contentlist/contentquery.h
    contentlist/contentlisterbase.cpp
    contentlist/contentlisterbase.h
    contentlist/filesystemcontentlister.cpp
    contentlist/filesystemcontentlister.h
    contentlist/manualcontentlister.cpp
    contentlist/manualcontentlister.h
)

if (CMAKE_SYSTEM_NAME MATCHES "^(Linux|FreeBSD)$")
    find_package(Qt6 ${QT_MIN_VERSION} REQUIRED COMPONENTS DBus)
    target_link_libraries(arianna_static PRIVATE Qt6::DBus)
    target_compile_definitions(arianna_static PUBLIC HAVE_MPRIS2)
endif()

kconfig_add_kcfg_files(arianna_static GENERATE_MOC config.kcfgc)

target_link_libraries(arianna_static PUBLIC
    Qt6::Quick
    Qt6::Qml
    Qt6::Gui
    Qt6::HttpServer
    Qt6::Multimedia
    Qt6::Network
    Qt6::QuickControls2
    Qt6::Svg
    Qt6::Sql
    Qt6::Xml
    Qt6::Widgets
    KF6::I18n
    KF6::Kirigami
    KF6::ConfigCore
    KF6::ConfigGui
    KF6::WindowSystem
    KF6::DBusAddons
    KF6::FileMetaData
    KF6::Archive
    KF6::CoreAddons
    KF6::Crash
    KF6::ColorScheme
    KF6::I18nQml
)

target_link_libraries(arianna_static PUBLIC Qt::WebEngineQuick)

if (FFmpeg_FOUND)
    target_link_libraries(arianna_static PRIVATE FFmpeg::FFmpeg)
    target_compile_definitions(arianna_static PRIVATE HAVE_FFMPEG)
endif()

if (NOT WIN32)
    target_link_libraries(arianna_static PUBLIC KF6::Baloo)
    target_sources(arianna_static PRIVATE contentlist/baloocontentlister.cpp contentlist/baloocontentlister.h)
    target_compile_definitions(arianna_static PUBLIC -DHAVE_BALOO)
endif()

if (BUILD_TESTING)
    add_subdirectory(autotests)
endif()

add_executable(arianna
    main.cpp
)

target_include_directories(arianna PRIVATE ${CMAKE_BINARY_DIR})
target_link_libraries(arianna PRIVATE arianna_static arianna_staticplugin KirigamiApp)

install(TARGETS arianna ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})
