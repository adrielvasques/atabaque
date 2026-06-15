#pragma once

#include <QObject>
#include <QSettings>

// Preferencias de UI persistidas via QSettings (org/app definidos em main).
class UiPreferences : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool darkMode READ darkMode WRITE setDarkMode NOTIFY darkModeChanged)

public:
    explicit UiPreferences(QObject* parent = nullptr);

    bool darkMode() const;
    void setDarkMode(bool value);

signals:
    void darkModeChanged();

private:
    QSettings settings_;
    bool darkMode_ = false;
};
