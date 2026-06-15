#include "ui/ThemeIconProvider.h"

#include <QColor>
#include <QGuiApplication>
#include <QPainter>
#include <QPixmap>
#include <QSvgRenderer>
#include <QUrl>

#include <cmath>

ThemeIconProvider::ThemeIconProvider()
    : QQuickImageProvider(QQuickImageProvider::Pixmap) {
}

QPixmap ThemeIconProvider::requestPixmap(const QString& id, QSize* size, const QSize& requestedSize) {
    const QStringList parts = id.split(QLatin1Char('/'), Qt::SkipEmptyParts);
    const QString iconName = parts.isEmpty()
        ? QStringLiteral("fallback")
        : decodePathPart(parts[0]);

    const int requestedWidth = requestedSize.width() > 0 ? requestedSize.width() : 24;
    const int explicitSize = parts.size() > 1 ? parts[1].toInt() : 0;
    const int logicalSize = explicitSize > 0 ? explicitSize : requestedWidth;

    const QColor tint = parts.size() > 2
        ? parseColor(parts[2], QColor(QStringLiteral("#c6652e")))
        : QColor(QStringLiteral("#c6652e"));

    const qreal dpr = qApp ? qApp->devicePixelRatio() : 1.0;
    const int pixelSize = std::max(1, static_cast<int>(std::lround(logicalSize * dpr)));

    QSvgRenderer renderer(QStringLiteral(":/assets/icons/%1.svg").arg(iconName));
    if (!renderer.isValid()) {
        renderer.load(QStringLiteral(":/assets/icons/fallback.svg"));
    }

    QPixmap pixmap(pixelSize, pixelSize);
    pixmap.fill(Qt::transparent);

    if (renderer.isValid()) {
        QPainter painter(&pixmap);
        painter.setRenderHint(QPainter::Antialiasing);
        painter.setRenderHint(QPainter::SmoothPixmapTransform);
        renderer.render(&painter, QRectF(0, 0, pixelSize, pixelSize));
        painter.end();
        pixmap = tintedPixmap(pixmap, tint);
    } else {
        pixmap = fallbackPixmap(QSize(pixelSize, pixelSize), tint);
    }

    pixmap.setDevicePixelRatio(dpr);

    if (size) {
        *size = QSize(logicalSize, logicalSize);
    }
    return pixmap;
}

QString ThemeIconProvider::decodePathPart(const QString& value) {
    return QUrl::fromPercentEncoding(value.toUtf8());
}

QColor ThemeIconProvider::parseColor(const QString& value, const QColor& fallback) {
    QString normalized = value.trimmed();
    if (!normalized.startsWith(QLatin1Char('#'))) {
        normalized.prepend(QLatin1Char('#'));
    }

    const QColor color(normalized);
    return color.isValid() ? color : fallback;
}

QPixmap ThemeIconProvider::fallbackPixmap(const QSize& iconSize, const QColor& color) {
    QPixmap pixmap(iconSize);
    pixmap.fill(Qt::transparent);

    QPainter painter(&pixmap);
    painter.setRenderHint(QPainter::Antialiasing);
    QPen pen(color, qMax(1, iconSize.width() / 12), Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin);
    painter.setPen(pen);
    painter.drawRoundedRect(pixmap.rect().adjusted(3, 3, -3, -3), 4, 4);
    painter.drawLine(QPoint(iconSize.width() / 3, iconSize.height() / 2),
                     QPoint(iconSize.width() * 2 / 3, iconSize.height() / 2));
    painter.end();

    return pixmap;
}

QPixmap ThemeIconProvider::tintedPixmap(const QPixmap& source, const QColor& color) {
    QPixmap tinted(source.size());
    tinted.fill(Qt::transparent);

    QPainter painter(&tinted);
    painter.drawPixmap(0, 0, source);
    painter.setCompositionMode(QPainter::CompositionMode_SourceIn);
    painter.fillRect(tinted.rect(), color);
    painter.end();

    tinted.setDevicePixelRatio(source.devicePixelRatio());
    return tinted;
}
