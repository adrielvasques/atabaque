cmake_minimum_required(VERSION 3.22)

project(atabaque
    VERSION 0.1.0
    DESCRIPTION "TV 3.0/ATSC 3.0 signaling and ROUTE inspection studio"
    LANGUAGES C CXX
)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")

include(LibAtsc3)

find_package(Qt6 6.4 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2 Svg Xml Concurrent)

qt_standard_project_setup()

qt_add_executable(atabaque-studio
    src/app/main.cpp
    src/core/Atsc3PcapExtractor.cpp
    src/core/Atsc3PcapExtractor.h
    src/core/Logging.h
    src/core/UiPreferences.cpp
    src/core/UiPreferences.h
    src/core/XmlTreeModel.cpp
    src/core/XmlTreeModel.h
    src/core/XmlSyntaxHighlighter.cpp
    src/core/XmlSyntaxHighlighter.h
    src/domain/Atsc3Models.h
    src/ui/ThemeIconProvider.cpp
    src/ui/ThemeIconProvider.h
)

target_include_directories(atabaque-studio
    PRIVATE
        "${CMAKE_CURRENT_SOURCE_DIR}/src"
)

target_link_libraries(atabaque-studio
    PRIVATE
        Qt6::Core
        Qt6::Gui
        Qt6::Qml
        Qt6::Quick
        Qt6::QuickControls2
        Qt6::Svg
        Qt6::Xml
        Qt6::Concurrent
        atabaque::libatsc3
        ${LIBATSC3_SYSTEM_LIBRARIES}
)

add_dependencies(atabaque-studio libatsc3_core_build)

set(ATABAQUE_QML_FILES
    src/ui/Main.qml
    src/ui/Theme.qml
    src/ui/components/StatusPill.qml
    src/ui/components/AppButton.qml
    src/ui/components/AppTextField.qml
    src/ui/components/EmptyState.qml
    src/ui/components/DataListCard.qml
    src/ui/components/XmlAnalyzer.qml
    src/ui/components/XmlTreeView.qml
    src/ui/components/XmlEditor.qml
    src/ui/components/XmlCodeEditor.qml
    src/ui/components/NodeInspector.qml
    src/ui/components/NodeInspectorCell.qml
    src/ui/components/IconButton.qml
    src/ui/components/ThemeToggle.qml
    src/ui/components/ModuleRail.qml
    src/ui/components/StatusBar.qml
    src/ui/components/PcapDropZone.qml
    src/ui/components/LoadingOverlay.qml
    src/ui/components/Spinner.qml
    src/ui/pages/PcapAnalysisPage.qml
    src/ui/pages/CapturePage.qml
    src/ui/pages/EditorPage.qml
    src/ui/pages/ParserPage.qml
)

# Achata o caminho de recurso para o basename, deixando todos os tipos QML
# no mesmo diretorio do modulo (qrc:/AtabaqueStudio/<Nome>.qml).
foreach(_qml IN LISTS ATABAQUE_QML_FILES)
    get_filename_component(_qml_name "${_qml}" NAME)
    set_source_files_properties("${_qml}" PROPERTIES QT_RESOURCE_ALIAS "${_qml_name}")
endforeach()

set_source_files_properties(src/ui/Theme.qml
    PROPERTIES
        QT_QML_SINGLETON_TYPE TRUE
)

qt_add_qml_module(atabaque-studio
    URI AtabaqueStudio
    VERSION 1.0
    QML_FILES ${ATABAQUE_QML_FILES}
)

qt_add_resources(atabaque-studio "atabaque_assets"
    PREFIX "/"
    FILES
        assets/atabaque-logo.png
        assets/atabaque-icon.png
        assets/icons/folder.svg
        assets/icons/antenna.svg
        assets/icons/edit.svg
        assets/icons/code.svg
        assets/icons/settings.svg
        assets/icons/file.svg
        assets/icons/xml.svg
        assets/icons/home.svg
        assets/icons/back.svg
        assets/icons/next.svg
        assets/icons/play.svg
        assets/icons/clear.svg
        assets/icons/check.svg
        assets/icons/warning.svg
        assets/icons/fallback.svg
        assets/icons/sun.svg
        assets/icons/moon.svg
        assets/icons/chevron.svg
        assets/icons/save.svg
        assets/icons/saveas.svg
        assets/icons/plus.svg
        assets/icons/trash.svg
        assets/icons/undo.svg
        assets/icons/redo.svg
        assets/icons/new.svg
        assets/icons/addchild.svg
        assets/icons/addsibling.svg
        assets/icons/import.svg
        assets/icons/mark.svg
        assets/icons/copy.svg
        assets/icons/wrap.svg
)

install(TARGETS atabaque-studio
    BUNDLE DESTINATION .
    RUNTIME DESTINATION bin
)
