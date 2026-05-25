cmake_minimum_required(VERSION 3.21)

project(DuckPlayer
    VERSION 0.1.0
    DESCRIPTION "Desktop-first media player"
    LANGUAGES CXX
)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

find_package(Qt6 REQUIRED COMPONENTS Network Quick QuickControls2)

qt_standard_project_setup(REQUIRES 6.5)

if(COMMAND qt_policy)
    qt_policy(SET QTP0004 NEW)
endif()

configure_file(
    src/DuckPlayerVersion.h.in
    ${CMAKE_CURRENT_BINARY_DIR}/generated/DuckPlayerVersion.h
    @ONLY
)

qt_add_executable(duck-player
    src/main.cpp
)

if(WIN32)
    target_sources(duck-player PRIVATE
        resources/duck-player.rc
    )
endif()

qt_add_qml_module(duck-player
    URI DuckPlayer
    VERSION 1.0
    QML_FILES
        qml/Main.qml
    SOURCES
        src/history/HistoryModel.cpp
        src/history/HistoryModel.h
        src/player/IPlayerBackend.h
        src/player/MpvLibBackend.cpp
        src/player/MpvLibBackend.h
        src/player/MpvProcessBackend.cpp
        src/player/MpvProcessBackend.h
        src/player/MockPlayerBackend.cpp
        src/player/MockPlayerBackend.h
        src/player/PlayerController.cpp
        src/player/PlayerController.h
        src/playlist/PlaylistModel.cpp
        src/playlist/PlaylistModel.h
        src/ui/VideoSurfaceItem.cpp
        src/ui/VideoSurfaceItem.h
)

qt_add_resources(duck-player "app_assets"
    PREFIX "/"
    FILES
        logo2.png
)

target_link_libraries(duck-player
    PRIVATE
        Qt6::Quick
        Qt6::QuickControls2
        Qt6::Network
)

target_include_directories(duck-player
    PRIVATE
        ${CMAKE_CURRENT_BINARY_DIR}/generated
)

set_target_properties(duck-player PROPERTIES
    WIN32_EXECUTABLE TRUE
)
