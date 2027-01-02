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

isEmpty(PORTLIGHT_APPLICATION_ID): PORTLIGHT_APPLICATION_ID = $$TARGET
DEFINES += PORTLIGHT_APPLICATION_ID=\\\"$$PORTLIGHT_APPLICATION_ID\\\"

isEmpty(PORTLIGHT_BUILD_VERSION): PORTLIGHT_BUILD_VERSION = $$(PORTLIGHT_BUILD_VERSION)
isEmpty(PORTLIGHT_BUILD_VERSION):exists($$PWD/../.git) {
    GITVERSION_COMMAND =
    system(command -v gitversion >/dev/null 2>&1): GITVERSION_COMMAND = gitversion
    isEmpty(GITVERSION_COMMAND):system(command -v dotnet-gitversion >/dev/null 2>&1): GITVERSION_COMMAND = dotnet-gitversion
    !isEmpty(GITVERSION_COMMAND) {
        PORTLIGHT_BUILD_VERSION = $$system($$GITVERSION_COMMAND $$system_quote($$PWD/..) -output json -showvariable MajorMinorPatch -nocache 2>/dev/null, lines)
        !contains(PORTLIGHT_BUILD_VERSION, ^[0-9]+[.][0-9]+[.][0-9]+$) {
            warning(GitVersion could not calculate the local version; using local)
            PORTLIGHT_BUILD_VERSION =
        }
    }
}
isEmpty(PORTLIGHT_BUILD_VERSION): PORTLIGHT_BUILD_VERSION = local
!contains(PORTLIGHT_BUILD_VERSION, ^[0-9A-Za-z][0-9A-Za-z._+-]*$): error(Invalid PORTLIGHT_BUILD_VERSION)
DEFINES += PORTLIGHT_BUILD_VERSION=\\\"$$PORTLIGHT_BUILD_VERSION\\\"

CONFIG += sailfishapp
QT += network

INCLUDEPATH += ../md4c/src

SOURCES += src/main.cpp \
    src/gifsource.cpp \
    src/markdownast.cpp \
    src/markdownparser.cpp \
    src/markdownDocument.cpp \
    src/markdownFileWorker.cpp \
    src/vaultbackend.cpp \
    src/vaultindex.cpp \
    src/vaultsearch.cpp \
    src/vaultstore.cpp \
    src/vaultwatchcontroller.cpp \
    ../md4c/src/md4c.c

HEADERS += src/vaultbackend.h \
    src/gifsource.h \
    src/vaultindex.h \
    src/markdownast.h \
    src/markdownparser.h \
    src/markdownDocument.h \
    src/markdownFileWorker.h \
    src/vaultfileutils.h \
    src/vaultsearch.h \
    src/vaultstore.h \
    src/vaultwatchcontroller.h \
    ../md4c/src/md4c.h

DISTFILES += qml/harbour-portlight.qml \
    qml/cover/CoverPage.qml \
    qml/components/VaultEntryDelegate.qml \
    qml/components/RichTextArea.qml \
    qml/components/SourceEditor.qml \
    qml/components/NoteTemplates.js \
    qml/components/TemplateAvailability.qml \
    qml/components/PreviewEditor.qml \
    qml/components/ImageSizeEditor.qml \
    qml/components/ImageInversion.qml \
    qml/components/MarkdownKeyboardToolbar.qml \
    qml/pages/VaultBrowserPage.qml \
    qml/pages/VaultsPage.qml \
    qml/pages/NotePage.qml \
    qml/pages/AttachUrlDialog.qml \
    qml/pages/ResizeImageDialog.qml \
    qml/pages/ImagePage.qml \
    qml/pages/AboutPage.qml \
    qml/pages/SettingsPage.qml \
    qml/pages/VaultSettingsPage.qml \
    qml/pages/TemplatePickerPage.qml \
    qml/pages/QuickCaptureErrorPage.qml \
    rpm/harbour-portlight.changes.in \
    rpm/harbour-portlight.changes.run.in \
    rpm/harbour-portlight.spec \
    ../md4c/src/md4c.c \
    ../md4c/src/md4c.h \
    ../md4c/LICENSE.md \
    ../THIRD-PARTY-NOTICES.md \
    translations/*.ts \
    assets/openharbor/portlight.png \
    harbour-portlight.desktop

RESOURCES += assets.qrc

SAILFISHAPP_ICONS = 86x86 108x108 128x128 172x172

licenses.files = \
    $$PWD/../THIRD-PARTY-NOTICES.md \
    $$PWD/../LICENSE
licenses.path = /usr/share/$$PORTLIGHT_APPLICATION_ID/licenses
md4cLicense.files = $$PWD/../md4c/LICENSE.md
md4cLicense.path = $$licenses.path/md4c
INSTALLS += licenses md4cLicense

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
