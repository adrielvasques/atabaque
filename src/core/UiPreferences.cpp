#include "core/UiPreferences.h"

namespace {
constexpr auto kDarkModeKey = "ui/darkMode";
}

UiPreferences::UiPreferences(QObject* parent)
    : QObject(parent) {
    darkMode_ = settings_.value(QString::fromLatin1(kDarkModeKey), false).toBool();
}

bool UiPreferences::darkMode() const {
    return darkMode_;
}

void UiPreferences::setDarkMode(bool value) {
    if (darkMode_ == value)
        return;

    darkMode_ = value;
    settings_.setValue(QString::fromLatin1(kDarkModeKey), value);
    settings_.sync();
    emit darkModeChanged();
}
