#include "core/XmlSyntaxHighlighter.h"

#include <QQuickTextDocument>
#include <QRegularExpression>
#include <QRegularExpressionMatchIterator>

XmlSyntaxHighlighter::XmlSyntaxHighlighter(QObject* parent)
    : QSyntaxHighlighter(static_cast<QTextDocument*>(nullptr)) {
    setParent(parent);
}

void XmlSyntaxHighlighter::setTextDocument(QQuickTextDocument* doc) {
    if (quickDoc_ == doc)
        return;
    quickDoc_ = doc;
    setDocument(doc ? doc->textDocument() : nullptr);
    emit textDocumentChanged();
}

void XmlSyntaxHighlighter::setTagColor(const QColor& c) {
    if (tagColor_ == c) return;
    tagColor_ = c; emit colorsChanged(); rehighlight();
}
void XmlSyntaxHighlighter::setAttrColor(const QColor& c) {
    if (attrColor_ == c) return;
    attrColor_ = c; emit colorsChanged(); rehighlight();
}
void XmlSyntaxHighlighter::setValueColor(const QColor& c) {
    if (valueColor_ == c) return;
    valueColor_ = c; emit colorsChanged(); rehighlight();
}
void XmlSyntaxHighlighter::setCommentColor(const QColor& c) {
    if (commentColor_ == c) return;
    commentColor_ = c; emit colorsChanged(); rehighlight();
}
void XmlSyntaxHighlighter::setPunctColor(const QColor& c) {
    if (punctColor_ == c) return;
    punctColor_ = c; emit colorsChanged(); rehighlight();
}

void XmlSyntaxHighlighter::highlightBlock(const QString& text) {
    static const QRegularExpression punctRe(QStringLiteral("[<>/=]"));
    static const QRegularExpression tagRe(QStringLiteral("</?\\s*([A-Za-z_][\\w:.\\-]*)"));
    static const QRegularExpression attrRe(QStringLiteral("([A-Za-z_][\\w:.\\-]*)\\s*="));
    static const QRegularExpression valRe(QStringLiteral("\"[^\"]*\""));
    static const QRegularExpression commentRe(QStringLiteral("<!--.*?-->"));

    auto apply = [&](const QRegularExpression& re, const QColor& color, int group) {
        QRegularExpressionMatchIterator it = re.globalMatch(text);
        while (it.hasNext()) {
            const QRegularExpressionMatch m = it.next();
            setFormat(m.capturedStart(group), m.capturedLength(group), color);
        }
    };

    apply(punctRe, punctColor_, 0);
    apply(tagRe, tagColor_, 1);
    apply(attrRe, attrColor_, 1);
    apply(valRe, valueColor_, 0);
    apply(commentRe, commentColor_, 0);
}
