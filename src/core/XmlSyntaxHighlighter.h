#pragma once

#include <QColor>
#include <QQuickTextDocument>
#include <QSyntaxHighlighter>

// Realce de sintaxe XML para um TextArea editavel do QML.
// Liga-se ao QTextDocument via a propriedade textDocument; cores vem do Theme.
class XmlSyntaxHighlighter : public QSyntaxHighlighter {
    Q_OBJECT
    Q_PROPERTY(QQuickTextDocument* textDocument READ textDocument WRITE setTextDocument NOTIFY textDocumentChanged)
    Q_PROPERTY(QColor tagColor READ tagColor WRITE setTagColor NOTIFY colorsChanged)
    Q_PROPERTY(QColor attrColor READ attrColor WRITE setAttrColor NOTIFY colorsChanged)
    Q_PROPERTY(QColor valueColor READ valueColor WRITE setValueColor NOTIFY colorsChanged)
    Q_PROPERTY(QColor commentColor READ commentColor WRITE setCommentColor NOTIFY colorsChanged)
    Q_PROPERTY(QColor punctColor READ punctColor WRITE setPunctColor NOTIFY colorsChanged)

public:
    explicit XmlSyntaxHighlighter(QObject* parent = nullptr);

    QQuickTextDocument* textDocument() const { return quickDoc_; }
    void setTextDocument(QQuickTextDocument* doc);

    QColor tagColor() const { return tagColor_; }
    QColor attrColor() const { return attrColor_; }
    QColor valueColor() const { return valueColor_; }
    QColor commentColor() const { return commentColor_; }
    QColor punctColor() const { return punctColor_; }

    void setTagColor(const QColor& c);
    void setAttrColor(const QColor& c);
    void setValueColor(const QColor& c);
    void setCommentColor(const QColor& c);
    void setPunctColor(const QColor& c);

signals:
    void textDocumentChanged();
    void colorsChanged();

protected:
    void highlightBlock(const QString& text) override;

private:
    QQuickTextDocument* quickDoc_ = nullptr;
    QColor tagColor_ = QColor(QStringLiteral("#1f6feb"));
    QColor attrColor_ = QColor(QStringLiteral("#8250df"));
    QColor valueColor_ = QColor(QStringLiteral("#0a7d33"));
    QColor commentColor_ = QColor(QStringLiteral("#57606a"));
    QColor punctColor_ = QColor(QStringLiteral("#57606a"));
};
