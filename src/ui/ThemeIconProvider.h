#pragma once

#include <QQuickImageProvider>

class ThemeIconProvider : public QQuickImageProvider {
public:
    ThemeIconProvider();

    QPixmap requestPixmap(const QString& id, QSize* size, const QSize& requestedSize) override;

private:
    static QString decodePathPart(const QString& value);
    static QColor parseColor(const QString& value, const QColor& fallback);
    static QPixmap fallbackPixmap(const QSize& iconSize, const QColor& color);
    static QPixmap tintedPixmap(const QPixmap& source, const QColor& color);
};
