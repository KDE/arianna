// SPDX-FileCopyrightText: Carl Schwan <carl@carlschwan.eu>
// SPDX-License-Identifier: LGPL-2.1-only or LGPL-3.0-only or LicenseRef-KDE-Accepted-LGPL

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.ki18n
import org.kde.kirigami as Kirigami
import org.kde.kirigamiaddons.formcard as FormCard
import org.kde.arianna as Arianna

FormCard.FormCardPage {
    id: root

    property var metadata
    property var readerMetadata
    property string fallbackTitle

    function metadataText(value, separator = ", "): string {
        if (typeof value === "string") {
            return value.trim();
        }
        if (typeof value?.length === "number") {
            return Array.from(value, item => root.metadataText(item, separator)).filter(Boolean).join(separator);
        }
        if (value && typeof value === "object") {
            return root.metadataText(value.name ?? Object.values(value)[0], separator);
        }
        return "";
    }

    function field(name, separator = ", "): string {
        return root.metadataText(root.metadata?.[name], separator) || root.metadataText(root.readerMetadata?.[name], separator);
    }

    title: KI18n.i18nc("@info:title", "Book Details")

    FormCard.FormHeader {
        title: root.field("title") || root.fallbackTitle
        visible: title.length > 0
    }

    FormCard.FormCard {
        visible: authorField.description.length > 0 || descriptionField.description.length > 0 || publisherField.description.length > 0
            || languageField.description.length > 0 || publishingField.description.length > 0 || copyrightField.description.length > 0

        FormCard.FormTextDelegate {
            id: authorField

            text: KI18n.i18n("Author:")
            description: root.field("author")
            visible: description.length > 0
        }

        FormCard.FormDelegateSeparator {
            visible: authorField.visible && (descriptionField.visible || publisherField.visible || languageField.visible || publishingField.visible || copyrightField.visible)
        }

        FormCard.FormTextDelegate {
            id: descriptionField

            text: KI18n.i18n("Description:")
            description: root.field("description", "\n")
            visible: description.length > 0
        }

        FormCard.FormDelegateSeparator {
            visible: descriptionField.visible && (publisherField.visible || languageField.visible || publishingField.visible || copyrightField.visible)
        }

        FormCard.FormTextDelegate {
            id: publisherField

            text: KI18n.i18n("Publisher:")
            description: root.field("publisher")
            visible: description.length > 0
        }

        FormCard.FormDelegateSeparator {
            visible: publisherField.visible && (languageField.visible || publishingField.visible || copyrightField.visible)
        }

        FormCard.FormTextDelegate {
            id: languageField

            text: KI18n.i18n("Language:")
            description: root.field("language").split(", ").filter(Boolean)
                .map(language => Qt.locale(language).nativeLanguageName || language).join(", ")
            visible: description.length > 0
        }

        FormCard.FormDelegateSeparator {
            visible: languageField.visible && (publishingField.visible || copyrightField.visible)
        }

        FormCard.FormTextDelegate {
            id: publishingField

            text: KI18n.i18n("Publishing date:")
            description: {
                const published = root.field("published");
                if (!published || /^\d{4}$/.test(published)) {
                    return published;
                }
                const date = new Date(published);
                return isNaN(date.getTime()) ? published : date.toLocaleDateString();
            }
            visible: description.length > 0
        }

        FormCard.FormDelegateSeparator {
            visible: publishingField.visible && copyrightField.visible
        }

        FormCard.FormTextDelegate {
            id: copyrightField
            text: KI18n.i18n("Copyright:")
            description: root.field("rights")
            visible: description.length > 0
        }
    }
}
