# NOTICE:
#
# Application name defined in TARGET has a corresponding QML filename.
# If name defined in TARGET is changed, the following needs to be done
# to match new name:
#   - corresponding QML filename must be changed
#   - desktop icon filename must be changed
#   - desktop filename must be changed
#   - icon definition filename in desktop file must be changed
#   - translation filenames have to be changed

# The name of your application
TARGET = harbour-portlight

CONFIG += sailfishapp

CODEMIRROR_BUNDLE = qml/editor/assets/codemirror.bundle.js
!exists($$CODEMIRROR_BUNDLE): error("Missing $$CODEMIRROR_BUNDLE. Run npm ci && npm run build from ../portlight-codemirror-editor.")

SOURCES += src/main.cpp \
    src/vaultbackend.cpp \
    src/vaultsearch.cpp \
    src/vaultstore.cpp \
    src/vaultwatchcontroller.cpp

HEADERS += src/vaultbackend.h \
    src/vaultfileutils.h \
    src/vaultsearch.h \
    src/vaultstore.h \
    src/vaultwatchcontroller.h

DISTFILES += qml/harbour-portlight.qml \
    qml/cover/CoverPage.qml \
    qml/components/VaultEntryDelegate.qml \
    qml/components/RichTextArea.qml \
    qml/components/PreviewNoteEditor.qml \
    qml/components/PreviewSourceMapper.js \
    qml/components/SourceNoteEditor.qml \
    qml/pages/VaultBrowserPage.qml \
    qml/pages/VaultsPage.qml \
    qml/pages/NotePage.qml \
    qml/pages/ImagePage.qml \
    qml/pages/SettingsPage.qml \
    qml/pages/QuickCaptureErrorPage.qml \
    qml/editor/index.html \
    qml/editor/frame.js \
    $$CODEMIRROR_BUNDLE \
    qml/editor/assets/codemirror.LICENSE.txt \
    rpm/harbour-portlight.changes.in \
    rpm/harbour-portlight.changes.run.in \
    rpm/harbour-portlight.spec \
    translations/*.ts \
    assets/portlight.svg \
    assets/openharbor/portlight.png \
    harbour-portlight.desktop

SAILFISHAPP_ICONS = 86x86 108x108 128x128 172x172

# to disable building translations every time, comment out the
# following CONFIG line
CONFIG += sailfishapp_i18n

PKGCONFIG += qt5embedwidget
QT += concurrent

# German translation is enabled as an example. If you aren't
# planning to localize your app, remember to comment out the
# following TRANSLATIONS line. And also do not forget to
# modify the localized app name in the the .desktop file.
TRANSLATIONS += translations/harbour-portlight-de.ts
