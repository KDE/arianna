// SPDX-FileCopyrightText: 2022 Carl Schwan <carl@carlschwan.eu>
// SPDX-License-Identifier: LGPL-2.1-only or LGPL-3.0-only or LicenseRef-KDE-Accepted-LGPL

import QtQuick
import QtQuick.Controls as QQC2
import QtWebEngine
import QtWebChannel
import QtQuick.Layouts
import org.kde.ki18n
import org.kde.kirigami as Kirigami
import org.kde.kirigamiaddons.delegates as Delegates
import org.kde.arianna
import Qt.labs.platform

Kirigami.Page {
    id: root

    property string url
    property string filename
    property string locations
    property string currentLocation
    property var entry: null
    readonly property color readerTheme: Kirigami.Theme.backgroundColor
    readonly property bool hideSidebar: true

    property var layouts: {
        'auto': {
            'renderTo': "'viewer'",
            'options': { width: '100%', flow: 'paginated', maxSpreadColumns: 2 }
        },
        'single': {
            renderTo: "'viewer'",
            options: { width: '100%', flow: 'paginated', spread: 'none' }
        },
        'scrolled': {
            renderTo: 'document.body',
            options: { width: '100%', flow: 'scrolled-doc' },
        },
        'continuous': {
            renderTo: 'document.body',
            options: { width: '100%', flow: 'scrolled', manager: 'continuous' },
        }
    }

    signal relocated(newLocation: var, newProgress: int)
    signal locationsLoaded(locations: var)
    signal bookReady(title: var)
    signal bookClosed()

    function reloadBook(): void {
        backend.canGoBack = false;
        backend.canGoForward = false;
        backend.canSearch = false;
        searchResultModel.reset();
        if (!root.url || view.loading) {
            return;
        }
        // HACK: renderTo and options are the value of layouts.auto, but referencing layouts.auto here crashes
        const renderTo = "'viewer'";
        const options = JSON.stringify({ width: '100%', flow: 'paginated', maxSpreadColumns: 2 });
        const urlNormalized = JSON.stringify('http://127.0.0.1:45961/book?token=' + Navigation.bookServerToken + '&url=' + encodeURIComponent(root.url));
        const initCfi = currentLocation ? JSON.stringify(currentLocation) : "null";
        console.info("opening book", root.url, " to ", initCfi);
        view.runJavaScript(`openSync(${urlNormalized}, ${initCfi})`);
    }

    title: backend.metadata ? backend.metadata.title : ''
    padding: 0

    onUrlChanged: reloadBook()
    onReaderThemeChanged: backend.applyStyle()

    Kirigami.SearchDialog {
        id: searchDialog

        onOpened: text = searchResultModel.query
        onAccepted: searchResultModel.search(text)
        onTextChanged: {
            if (!text && searchResultModel.query) {
                Qt.callLater(() => {
                    if (searchDialog.opened && !searchDialog.text && searchResultModel.query) {
                        searchResultModel.search("");
                    }
                });
            }
        }

        emptyText: if (searchResultModel.loading) {
            return KI18n.i18n("Searching…");
        } else if (searchResultModel.failed) {
            return KI18n.i18n("Could not search this book");
        } else if (searchResultModel.query) {
            return KI18n.i18n("No search results");
        } else {
            return '';
        }

        model: searchResultModel

        delegate: Delegates.RoundedItemDelegate {
            id: searchDelegate

            required property string section
            required property string markup
            required property string cfi

            onClicked: {
                view.goTo(searchDelegate.cfi);
                searchDialog.close();
            }

            contentItem: ColumnLayout {
                spacing: 0

                QQC2.Label {
                    Layout.fillWidth: true
                    text: searchDelegate.section
                    textFormat: Text.PlainText
                    wrapMode: Text.WordWrap
                    font: Kirigami.Theme.smallFont
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    text: searchDelegate.markup
                    textFormat: Text.StyledText
                    wrapMode: Text.WordWrap
                }
            }
        }

        Shortcut {
            sequence: "Ctrl+F"
            enabled: backend.canSearch
            onActivated: searchDialog.open()
        }
    }

    actions: [
        Kirigami.Action {
            text: KI18n.i18nc("@action:intoolbar", "Back in Book")
            displayHint: Kirigami.DisplayHint.IconOnly
            icon.name: "go-previous-symbolic"
            enabled: backend.canGoBack
            onTriggered: view.runJavaScript("globalThis.reader?.view.history.back()")
        },
        Kirigami.Action {
            text: KI18n.i18nc("@action:intoolbar", "Forward in Book")
            displayHint: Kirigami.DisplayHint.IconOnly
            icon.name: "go-next-symbolic"
            enabled: backend.canGoForward
            onTriggered: view.runJavaScript("globalThis.reader?.view.history.forward()")
        },
        Kirigami.Action {
            text: KI18n.i18nc("@action:intoolbar", "Search")
            displayHint: Kirigami.DisplayHint.IconOnly
            icon.name: "system-search-symbolic"
            enabled: backend.canSearch
            onTriggered: searchDialog.open();
        },
        Kirigami.Action {
            text: KI18n.i18n("Book Details")
            displayHint: Kirigami.DisplayHint.IconOnly
            icon.name: "documentinfo"
            enabled: backend.metadata
            onTriggered: {
                applicationWindow().pageStack.pushDialogLayer(Qt.resolvedUrl("./BookDetailsPage.qml"), {
                    metadata: root.entry,
                    readerMetadata: backend.metadata,
                    fallbackTitle: (root.filename || root.url).split('/').pop(),
                })
            }
        }
    ]

    SearchModel {
        id: searchResultModel

        onSearchTriggered: (query, requestId) => {
            view.runJavaScript(`globalThis.reader?.search(${JSON.stringify(query)}, ${requestId})`);
        }
    }

    Kirigami.PlaceholderMessage {
        anchors.centerIn: parent
        width: parent.width - Kirigami.Units.gridUnit * 4
        text: KI18n.i18n("No book selected")
        visible: root.url === ''
        helpfulAction: Kirigami.Action {
            text: KI18n.i18n("Open file")
            onTriggered: {
                const fileDialog = openFileDialog.createObject(QQC2.ApplicationWindow.overlay)
                fileDialog.accepted.connect(() => {
                    const file = fileDialog.file;
                    if (!file) {
                        return;
                    }
                    root.url = file;
                })
                fileDialog.open();
            }
        }
    }

    Component {
        id: openFileDialog

        FileDialog {
            id: root
            parentWindow: applicationWindow()
            title: KI18n.i18n("Please choose a file")
            nameFilters: [KI18n.i18nc("@item:inlistbox File format filter", "eBook files (%1)", Navigation.bookFilePatterns.join(" "))]
        }
    }

    Connections {
        target: applicationWindow().contextDrawer
        function onGoTo(cfi) {
            view.goTo(cfi);
        }
    }

    WebEngineView {
        id: view
        anchors.fill: parent
        url: Qt.resolvedUrl("main.html")
        visible: root.url !== ''
        webChannel: channel

        onVisibleChanged: if (!visible) {
            root.bookClosed();
        }

        onJavaScriptConsoleMessage: (level, message, lineNumber, sourceID) => {
            console.error('WEB:', level, message, lineNumber, sourceID)
        }
        onLoadingChanged: reloadBook()

        function next() {
            view.runJavaScript('reader.view.next()');
        }

        function prev() {
            view.runJavaScript('reader.view.prev()');
        }

        function goTo(cfi) {
            view.runJavaScript(`reader.view.goTo(${JSON.stringify(cfi)})`);
        }

        QQC2.Menu {
            id: selectionPopup
            Connections {
                target: backend
                function onSelectionChanged() {
                    if (backend.selection?.text) {
                        selectionPopup.popup();
                    }
                }
            }

            QQC2.MenuItem {
                text: KI18n.i18n("Copy")
                icon.name: 'edit-copy'
                onClicked: Clipboard.saveText(backend.selection.text)
            }

            QQC2.MenuItem {
                text: KI18n.i18n("Find")
                icon.name: 'search'
                enabled: backend.canSearch
                onClicked: {
                    searchResultModel.search(backend.selection.text);
                    searchDialog.open();
                }
            }

            QQC2.MenuItem {
                text: KI18n.i18nc("@action:inmenu", "Export Quote as Image…")
                icon.name: "document-export"
                enabled: !quoteImageDialog.visible && quoteImageDialog.destination.toString() === ""
                onClicked: {
                    quoteImageDialog.quote = backend.selection.text;
                    quoteImageDialog.open();
                }
            }
        }
    }

    FileDialog {
        id: quoteImageDialog

        property string quote
        property url destination

        parentWindow: applicationWindow()
        title: KI18n.i18nc("@title:window", "Export Quote as Image")
        fileMode: FileDialog.SaveFile
        defaultSuffix: "png"
        nameFilters: [KI18n.i18nc("@item:inlistbox File format filter", "PNG images (*.png)")]

        onAccepted: {
            destination = file;
            const fallbackTitle = (root.filename || root.url).split('/').pop();
            view.runJavaScript(`void reader.exportQuote(${JSON.stringify(quote)}, ${JSON.stringify(fallbackTitle)})`);
        }
    }

    // Allows the user to move pages by rotating the wheel
    MouseArea {
        anchors.fill: view
        acceptedButtons: Qt.NoButton
        onWheel: (event) => {
            let dx = event.angleDelta.x;
            let dy = event.angleDelta.y;

            // ignore tiny movements
            if (Math.abs(dx) < 1 && Math.abs(dy) < 1) return;

            if (Math.abs(dx) > Math.abs(dy)) {
                if (dx > 0) view.prev();
                else if (dx < 0) view.next();
            } else {
                if (dy > 0) view.prev();
                else if (dy < 0) view.next();
            }
        }
    }

    footer: QQC2.ToolBar {
        visible: backend.locationsReady
        contentItem: RowLayout {
            QQC2.ToolButton {
                id: progressButton
                text: KI18n.i18nc("Book reading progress", "%1%", Math.round(backend.progress * 100))
                property bool isMenuOpen: false
                onClicked: {
                    isMenuOpen = !isMenuOpen;
                    if(isMenuOpen){
                        menu.popup(progressButton, 0, - menu.height)
                    }else{
                        menu.close();
                    }
                }
                Accessible.role: Accessible.ButtonMenu

                property QQC2.Menu menu: QQC2.Menu {
                    width: Kirigami.Units.gridUnit * 10
                    height: Kirigami.Units.gridUnit * 15
                    closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutsideParent
                    contentItem: ColumnLayout {
                        Kirigami.FormLayout {
                            Layout.fillWidth: true
                            QQC2.Label {
                                Kirigami.FormData.label: KI18n.i18n("Time left in chapter:")
                                text: backend.timeInChapter ? Format.formatDuration(backend.timeInChapter * 1000) : KI18n.i18n("Loading")
                            }
                            QQC2.Label {
                                Kirigami.FormData.label: KI18n.i18n("Time left in book:")
                                text: backend.timeInBook ? Format.formatDuration(backend.timeInBook * 1000) : KI18n.i18n("Loading")
                            }
                        }
                    }
                }
                QQC2.ToolTip.text: text
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
            }
            QQC2.ToolButton {
                text: KI18n.i18n("Previous Page")
                display: QQC2.AbstractButton.IconOnly
                icon.name: "arrow-left"
                onClicked: view.prev()
                QQC2.ToolTip.text: text
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
            }
            QQC2.Slider {
                padding: Kirigami.Units.smallSpacing
                value: backend.progress
                onValueChanged: {
                    if (pressed) {
        	            backend.progress = value
                    }
                }
	            onPressedChanged: {
    	            if (!pressed) {
        	            backend.progress = value
        	            view.runJavaScript(`reader.view.goToFraction(${value})`)
    	            }
	            }
                live: false
                Layout.fillWidth: true
            }
            QQC2.ToolButton {
                text: KI18n.i18n("Next Page")
                icon.name: "arrow-right"
                onClicked: view.next()
                display: QQC2.AbstractButton.IconOnly
                QQC2.ToolTip.text: text
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
            }
        }
    }

    QtObject {
        id: backend
        WebChannel.id: "backend"
        property var selection: null
        property double progress: 0
        property var location
        property var locations: root.locations
        property bool locationsReady: false
        property bool canGoBack: false
        property bool canGoForward: false
        property bool canSearch: false
        property var metadata: null
        property var top: ({})
        property string file: root.url
        property int timeInChapter: 0
        property int timeInBook: 0

        function get(script, callback) {
            return view.runJavaScript(`JSON.stringify(${script})`, callback)
        }
        onMetadataChanged: if (metadata) {
            view.runJavaScript('reader.view.renderer.next()')
        }
        function dispatch(action) {
            switch (action.type) {
            case 'ready':
                const uiText = {
                    loc: KI18n.i18n("Loc. %s of %s"),
                    page: KI18n.i18n("Page %s of %s"),
                    pageWithoutTotal: KI18n.i18n("Page %s"),
                    close: KI18n.i18n("Close"),
                    references: {
                        "footnote": KI18n.i18n("Footnote"),
                        "footnote-go": KI18n.i18n("Go to Footnote"),
                        "endnote": KI18n.i18n("Endnote"),
                        "endnote-go": KI18n.i18n("Go to Endnote"),
                        "note": KI18n.i18n("Note"),
                        "note-go": KI18n.i18n("Go to Note"),
                        "glossary": KI18n.i18n("Definition"),
                        "glossary-go": KI18n.i18n("Go to Definition"),
                        "biblioentry": KI18n.i18n("Bibliography"),
                        "biblioentry-go": KI18n.i18n("Go to Bibliography"),
                    },
                }

                view.runJavaScript(`init({'uiText': ${JSON.stringify(uiText)}})`)
                break;
            case 'book-ready':
                backend.canSearch = action.payload.canSearch;

                const { book } = action.payload;
                if (book && book.toc) {
                    applicationWindow().contextDrawer.model.importFromJson(JSON.stringify(book.toc));
                } else {
                    console.warn('Book or TOC not available');
                }

                applyStyle();

                const metadata = action.payload.book.metadata;
                if (metadata) {
                    backend.metadata = metadata;
                    root.bookReady(backend.metadata.title);
                } else {
                    view.runJavaScript('reader.view.next()');
                }
                break;
            case 'book-error':
                console.error('Book error', action.payload);
                applicationWindow().showPassiveNotification(KI18n.i18nc("@info", "Could not open this book."));
                break;
            case 'selection':
                backend.selection = action.payload;
                break;
            case 'quote-image': {
                const destination = quoteImageDialog.destination;
                if (destination.toString() !== "") {
                    quoteImageDialog.destination = "";
                    if (action.payload && QuoteImage.save(destination, action.payload)) {
                        applicationWindow().showPassiveNotification(KI18n.i18nc("@info", "Quote image saved."));
                    } else {
                        applicationWindow().showPassiveNotification(KI18n.i18nc("@info", "Could not save the quote image."));
                    }
                }
                break;
            }
            case 'relocate':
                backend.progress = action.payload.fraction;
                backend.location = action.payload;
                backend.timeInChapter = Math.round(action.payload.time.section * 60);
                backend.timeInBook = Math.round(action.payload.time.total * 60);
                root.relocated(action.payload.cfi, action.payload.fraction * 100);
                backend.locationsReady = true;
                break;
            case 'history-index-change':
                backend.canGoBack = action.payload.canGoBack;
                backend.canGoForward = action.payload.canGoForward;
                break;
            case 'find-results':
                searchResultModel.appendResults(action.payload);
                break;
            case 'find-finished':
                searchResultModel.finish(action.payload.requestId, action.payload.failed);
                break;
            case 'external-link':
                Qt.openUrlExternally(action.payload.href)
                break;
            }
        }

        function applyStyle() {
            const getIbooksInternalTheme = bgColor => {
                const red = bgColor.r;
                const green = bgColor.g;
                const blue = bgColor.b;
                const l = 0.299 * red + 0.587 * green + 0.114 * blue;
                if (l < 0.3) return 'Night';
                else if (l < 0.7) return 'Gray';
                else if (red > green && green > blue) return 'Sepia';
                else return 'White';
            }
            const fontDesc = Config.defaultFont;
            const fontFamily = fontDesc.family
            const fontSizePt = fontDesc.pointSize
            const fontSize = fontDesc.pixelSize
            let fontWeight = 400
            const fontStyle = fontDesc.styleName

            const style = {
                layout: {
                    gap: 0.06,
                    maxInlineSize: 720,
                    maxBlockSize: 1440,
                    maxColumnCount: 2,
                    flow: 'paginated', // 'scrolled'
                    animated: true,
                },
                style: {
                    lineHeight: 1.5,
                    justify: Config.justify,
                    hyphenate: Config.hyphenate,
                    invert: Config.invert,
                    theme: {
                        light: {
                            fg: Config.invert ? Kirigami.Theme.backgroundColor.toString() : Kirigami.Theme.textColor.toString(),
                            bg: Config.invert ? Kirigami.Theme.textColor.toString() : Kirigami.Theme.backgroundColor.toString() 
                        },
                        dark: {
                            fg: Config.invert ? Kirigami.Theme.backgroundColor.toString() : Kirigami.Theme.textColor.toString(),
                            bg: Config.invert ? Kirigami.Theme.textColor.toString() : Kirigami.Theme.backgroundColor.toString()
                        }
                    },
                    overrideFont: !Config.usePublisherFont,
                    userStylesheet: '',
                }
            }

            view.runJavaScript(`reader.setAppearance(${JSON.stringify(style)})`)
        }
    }

    WebChannel {
        id: channel
        registeredObjects: [backend]
    }

    Shortcut {
        sequence: "Right"
        onActivated: view.next()
    }

    Shortcut {
        sequence: "Left"
        onActivated: view.prev()
    }
}
