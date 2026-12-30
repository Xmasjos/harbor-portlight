PORTLIGHT_APPLICATION_ID = harbour-portlight-dev
include(harbour-portlight.pro)

TARGET = harbour-portlight-dev
licenses.path = /usr/share/$$TARGET/licenses

load(sailfishapp)
for(size, SAILFISHAPP_ICONS) {
    INSTALLS -= icon$$size
    devIconPath = /usr/share/icons/hicolor/$$size/apps
    devIconSource = $$PWD/icons/$$size/harbour-portlight.png
    devIconDestination = $(INSTALL_ROOT)$${devIconPath}/$${TARGET}.png
    devIcon$${size}.path = $$devIconPath
    devIcon$${size}.extra = $(MKDIR) $(INSTALL_ROOT)$$devIconPath && \
        $(INSTALL_FILE) $$shell_quote($$devIconSource) $$devIconDestination
    devIcon$${size}.uninstall = $(DEL_FILE) $$devIconDestination
    INSTALLS += devIcon$$size
}
