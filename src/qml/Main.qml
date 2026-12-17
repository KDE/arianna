// SPDX-FileCopyrightText: 2022 Carl Schwan <carl@carlschwan.eu>
// SPDX-License-Identifier: LGPL-2.1-only or LGPL-3.0-only or LicenseRef-KDE-Accepted-LGPL

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Qt.labs.platform
import org.kde.ki18n
import org.kde.arianna
import org.kde.kitemmodels as KItemModels
import org.kde.kirigami as Kirigami
import org.kde.kirigamiaddons.delegates as Delegates
import org.kde.config as KConfig

Kirigami.ApplicationWindow {
    id: root

    property bool isLoading: true;
    property list<url> pendingImports

    function importBooks(files): void {
        if (root.bookListModel.cacheLoaded) {
            contentList.addFiles(files);
        } else {
            root.pendingImports = root.pendingImports.concat(files);
        }
    }

    title: KI18n.i18n("Arianna")

    width: Kirigami.Units.gridUnit * 65
    height: Kirigami.Units.gridUnit * 45
    minimumWidth: Kirigami.Units.gridUnit * 20
    minimumHeight: Kirigami.Units.gridUnit * 30

    pageStack {
        defaultColumnWidth: Kirigami.Units.gridUnit * 30
        globalToolBar {
            canContainHandles: true
            style: Kirigami.ApplicationHeaderStyle.ToolBar
            showNavigationButtons: applicationWindow().pageStack.currentIndex > 0 ? Kirigami.ApplicationHeaderStyle.ShowBackButton : 0
        }
        initialPage: LibraryPage {
            bookListModel: root.bookListModel
            actions: addBookAction
        }
    }

    readonly property BookListModel bookListModel: BookListModel {
        contentModel: ContentList {
            id: contentList

            autoSearch: false

            onSearchStarted: root.isLoading = true
            onSearchCompleted: root.isLoading = false

            ContentQuery {
                type: ContentQuery.Books
                locations: Config.bookLocations
            }
        }
        onCacheLoadedChanged: {
            if (!cacheLoaded) {
                return;
            }
            contentModel.setKnownFiles(knownBookFiles());
            contentModel.addFiles(root.pendingImports);
            root.pendingImports = [];
            contentModel.startSearch()
        }
    }

    globalDrawer: Kirigami.OverlayDrawer {
        edge: Qt.application.layoutDirection === Qt.RightToLeft ? Qt.RightEdge : Qt.LeftEdge
        modal: Kirigami.Settings.isMobile || (applicationWindow().width < Kirigami.Units.gridUnit * 50 && !collapsed) // Only modal when not collapsed, otherwise collapsed won't show.
        z: modal ? Math.round(position * 10000000) : 100
        drawerOpen: !Kirigami.Settings.isMobile && enabled
        enabled: pageStack.currentItem && pageStack.currentItem.hideSidebar !== true && pageStack.layers.currentItem.hideSidebar !== true
        onEnabledChanged: drawerOpen = !Kirigami.Settings.isMobile && enabled
        width: root.pageStack.currentItem?.hideSidebar === true ? 0 : Kirigami.Units.gridUnit * 16
        Behavior on width {
            NumberAnimation {
                duration: Kirigami.Units.longDuration
                easing.type: Easing.InOutQuad
            }
        }
        Kirigami.Theme.colorSet: Kirigami.Theme.View
        Kirigami.Theme.inherit: false

        handleClosedIcon.source: modal ? null : "sidebar-expand-left"
        handleOpenIcon.source: modal ? null : "sidebar-collapse-left"
        handleVisible: modal
        onModalChanged: if (!modal && pageStack.layers.currentItem.hideSidebar !== true) {
            drawerOpen = true;
        }

        leftPadding: 0
        rightPadding: 0
        topPadding: 0
        bottomPadding: 0

        contentItem: ColumnLayout {
            spacing: 0

            Controls.ToolBar {
                Layout.fillWidth: true
                Layout.preferredHeight: root.pageStack.globalToolBar.preferredHeight

                leftPadding: Kirigami.Units.smallSpacing
                rightPadding: Kirigami.Units.smallSpacing
                topPadding: Kirigami.Units.smallSpacing
                bottomPadding: Kirigami.Units.smallSpacing

                contentItem: Controls.SearchField {
                    id: librarySearch

                    Accessible.name: KI18n.i18nc("@info:accessibility", "Search library")
                    textRole: "title"

                    suggestionModel: KItemModels.KSortFilterProxyModel {
                        id: searchFilterProxyModel
                        sourceModel: root.bookListModel
                        filterRole: CategoryEntriesModel.TitleRole
                        filterCaseSensitivity: Qt.CaseInsensitive
                    }

                    onTextEdited: searchFilterProxyModel.setFilterFixedString(text)
                    onClearButtonPressed: searchFilterProxyModel.setFilterFixedString("")
                    onActivated: index => {
                        const entry = searchFilterProxyModel.data(searchFilterProxyModel.index(index, 0), CategoryEntriesModel.EntryRole);
                        if (!entry?.filename) {
                            return;
                        }

                        text = "";
                        searchFilterProxyModel.setFilterFixedString("");
                        Navigation.openBook(entry.filename, entry.locations, entry.currentLocation, entry);
                    }

                    Shortcut {
                        sequence: StandardKey.Find
                        enabled: librarySearch.visible
                        onActivated: librarySearch.forceActiveFocus()
                    }

                    delegate: Delegates.RoundedItemDelegate {
                        id: searchDelegate

                        required property int index
                        required property string title
                        required property string author

                        width: ListView.view?.width ?? implicitWidth
                        highlighted: librarySearch.highlightedIndex === index
                        hoverEnabled: librarySearch.hoverEnabled

                        contentItem: ColumnLayout {
                            Controls.Label {
                                Layout.fillWidth: true
                                text: searchDelegate.title
                                wrapMode: Text.WordWrap
                            }
                            Controls.Label {
                                Layout.fillWidth: true
                                text: searchDelegate.author
                                wrapMode: Text.WordWrap
                                font: Kirigami.Theme.smallFont
                            }
                        }
                    }
                }
            }

            Controls.ButtonGroup {
                id: placeGroup
            }

            Controls.ScrollView {
                id: scrollView

                Layout.fillHeight: true
                Layout.fillWidth: true

                contentWidth: availableWidth
                topPadding: Kirigami.Units.smallSpacing / 2

                component PlaceItem : Delegates.RoundedItemDelegate {
                    id: item
                    signal triggered;
                    checkable: true
                    Layout.fillWidth: true
                    Keys.onDownPressed: nextItemInFocusChain().forceActiveFocus(Qt.TabFocusReason)
                    Keys.onUpPressed: nextItemInFocusChain(false).forceActiveFocus(Qt.TabFocusReason)
                    Accessible.role: Accessible.MenuItem
                    highlighted: checked || activeFocus
                    onToggled: if (checked) {
                        item.triggered();
                    }
                }

                ColumnLayout {
                    spacing: 0
                    width: scrollView.width
                    PlaceItem {
                        id: goHomeButton
                        text: KI18n.i18nc("Switch to the listing page showing the most recently read books", "Home");
                        icon.name: "go-home";
                        checked: true
                        Controls.ButtonGroup.group: placeGroup
                        onTriggered: Navigation.openLibrary(KI18n.i18n("Home"), bookListModel, true)
                    }
                    PlaceItem {
                        text: KI18n.i18nc("Switch to the listing page showing the most recently discovered books", "Recently Added Books");
                        icon.name: "appointment-new";
                        Controls.ButtonGroup.group: placeGroup
                        onTriggered: Navigation.openLibrary(text, bookListModel.newlyAddedCategoryModel, true)
                    }
                    PlaceItem {
                        text: KI18n.i18nc("Open a book from somewhere on disk (uses the open dialog, or a drilldown on touch devices)", "Open Other...");
                        icon.name: "document-open";
                        action: addBookAction
                        Controls.ButtonGroup.group: null
                        checkable: false
                    }

                    PlaceItem {
                        text: KI18n.i18nc("Open the settings page", "Settings");
                        icon.name: "configure"
                        onClicked: Navigation.openSettings()
                        Controls.ButtonGroup.group: placeGroup
                        checkable: false
                        Layout.bottomMargin: Kirigami.Units.smallSpacing / 2
                    }

                    Kirigami.ListSectionHeader {
                        text: KI18n.i18nc("Heading for switching to listing page showing items grouped by some properties", "Group By")
                    }
                    PlaceItem {
                        text: KI18n.i18nc("Switch to the listing page showing items grouped by author", "Author");
                        icon.name: "actor";
                        onTriggered: Navigation.openLibrary(text, bookListModel.authorCategoryModel, true)
                        Controls.ButtonGroup.group: placeGroup
                    }
                    PlaceItem {
                        text: KI18n.i18nc("Switch to the listing page showing items grouped by series", "Series");
                        icon.name: "edit-group";
                        onTriggered: Navigation.openLibrary(KI18n.i18nc("Title of the page with books grouped by what series they are in", "Group by Series"), bookListModel.seriesCategoryModel, true)
                        Controls.ButtonGroup.group: placeGroup
                    }
                    PlaceItem {
                        text: KI18n.i18nc("Switch to the listing page showing items grouped by publisher", "Publisher");
                        icon.name: "view-media-publisher";
                        onTriggered: Navigation.openLibrary(text, bookListModel.publisherCategoryModel, true)
                        Controls.ButtonGroup.group: placeGroup
                    }
                    PlaceItem {
                        text: KI18n.i18nc("Switch to the listing page showing items grouped by genres", "Keywords");
                        icon.name: "tag";
                        onTriggered: Navigation.openLibrary(KI18n.i18nc("Title of the page with books grouped by genres", "Group by Genres"), bookListModel.keywordCategoryModel, true)
                        Controls.ButtonGroup.group: placeGroup
                    }
                }
            }

            Item {
                Layout.fillHeight: true
            }
        }
    }

    contextDrawer: TableOfContentDrawer {
        modal: !root.wideScreen || !enabled
        onEnabledChanged: drawerOpen = enabled && !modal
        enabled: root.pageStack.layers.depth > 1
        handleVisible: enabled
    }

    Component {
        id: audiobookPage

        AudiobookPage {}
    }

    Connections {
        target: Navigation

        function onImportAudiobook(fileUrl) {
            root.importBooks([fileUrl]);
        }

        function onOpenBook(filename, locations, currentLocation, entry) {
            if (Navigation.isAudiobook(filename)) {
                const page = audiobookPage.createObject(root.pageStack, {
                    filename: filename,
                    entry: entry,
                    initialPosition: Number(currentLocation) || 0,
                    library: root.bookListModel
                });
                const releasePage = removedPage => {
                    if (removedPage === page) {
                        root.pageStack.pageRemoved.disconnect(releasePage);
                        page.destroy();
                    }
                };
                root.pageStack.pageRemoved.connect(releasePage);
                root.pageStack.push(page);
                return;
            }

            const epubViewer = root.pageStack.layers.push('./EpubViewerPage.qml', {
                currentLocation: currentLocation,
                locations: locations,
                filename: filename,
                entry: entry,
                // url change is a loading trigger so put this last
                url: Navigation.bookUrl(filename)
            });

            epubViewer.relocated.connect((newLocation, newProgress) => {
                bookListModel.setBookData(filename, 'currentLocation', newLocation);
                bookListModel.setBookData(filename, 'currentProgress', newProgress);
            });

            epubViewer.locationsLoaded.connect((locations) => {
                bookListModel.setBookData(filename, 'locations', locations);
            });

            epubViewer.bookReady.connect((title) => {
                root.title = title;
            });

            epubViewer.bookClosed.connect(() => {
                root.title = KI18n.i18n("Arianna");
            });
        }

        function onOpenLibrary(title, model, replace) {
            if (!root.pageStack.currentItem.bookListModel) {
                root.pageStack.replace(Qt.resolvedUrl('./LibraryPage.qml'), {
                    title: title,
                    bookListModel: model,
                    actions: addBookAction
                });
                root.pageStack.currentItem.title = title;
                root.pageStack.currentItem.bookListModel = model;
                return;
            };
            if (replace) {
                while (root.pageStack.depth > 1) {
                    root.pageStack.pop();
                };
                root.pageStack.currentItem.title = title;
                root.pageStack.currentItem.bookListModel = model;
                return;
            }

            root.pageStack.push(Qt.resolvedUrl('./LibraryPage.qml'), {
                title: title,
                bookListModel: model,
            });
        }

        function onOpenSettings() {
            pageStack.pushDialogLayer(Qt.resolvedUrl('./SettingsPage.qml'), {}, {
                title: KI18n.i18n("Settings"),
                width: Kirigami.Units.gridUnit * 24,
            });
        }
    }

    Kirigami.Action {
        id: addBookAction
        text: KI18n.i18nc("@action:button", "Add Books…")
        icon.name: "list-add"
        onTriggered: {
            const fileDialog = openFileDialog.createObject(Controls.ApplicationWindow.overlay)
            fileDialog.accepted.connect(() => {
                const files = fileDialog.files;
                if (!files || files.length === 0) {
                    return;
                }
                root.importBooks(files);
            })
            fileDialog.open();
        }
    }

    Component {
        id: openFileDialog

        FileDialog {
            id: root
            parentWindow: applicationWindow()
            title: KI18n.i18n("Please choose files")
            nameFilters: [KI18n.i18nc("@item:inlistbox File format filter", "Book files (%1)", Navigation.bookFilePatterns.join(" "))]
            fileMode: FileDialog.OpenFiles // Changed to support multiple files
        }
    }

    KConfig.WindowStateSaver {
        configGroupName: "Main"
    }
}
