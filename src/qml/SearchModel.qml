// SPDX-FileCopyrightText: 2022 Carl Schwan <carl@carlschwan.eu>
// SPDX-License-Identifier: LGPL-2.1-only or LGPL-3.0-only or LicenseRef-KDE-Accepted-LGPL

import QtQuick
import org.kde.ki18n

ListModel {
    id: root

    property string query
    property int requestId: 0
    property bool loading: false
    property bool failed: false

    signal searchTriggered(query: string, requestId: int)

    function reset(): void {
        ++requestId;
        clear();
        query = "";
        loading = false;
        failed = false;
    }

    function search(text: string): void {
        reset();
        query = text.trim();
        loading = query.length > 0;
        searchTriggered(query, requestId);
    }

    function appendResults(batch): void {
        if (batch.requestId !== requestId) {
            return;
        }

        const escape = text => text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
        const section = batch.label || KI18n.i18nc("@item:inlistbox", "Chapter %1", batch.index + 1);
        for (const { cfi, excerpt } of batch.subitems) {
            root.append({
                cfi: cfi,
                markup: escape(excerpt.pre) + "<b>" + escape(excerpt.match) + "</b>" + escape(excerpt.post),
                section: section
            });
        }
    }

    function finish(id: int, error: bool): void {
        if (id === requestId) {
            loading = false;
            failed = error;
        }
    }
}
