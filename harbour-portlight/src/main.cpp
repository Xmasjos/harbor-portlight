#include <QGuiApplication>
#include <QLoggingCategory>
#include <QQmlContext>
#include <QQuickView>
#include <QScopedPointer>
#include <QtQml>

#include <sailfishapp.h>

#include "gifsource.h"
#include "vaultbackend.h"
#include "vaultindex.h"
#include "markdownDocument.h"
#include "markdownast.h"
#include "markdownparser.h"

Q_LOGGING_CATEGORY(lcApplication, "portlight.app")

int main(int argc, char *argv[])
{
    QScopedPointer<QGuiApplication> app(SailfishApp::application(argc, argv));
    app->setApplicationVersion(QStringLiteral(PORTLIGHT_BUILD_VERSION));
    if (!qEnvironmentVariableIsSet("QT_LOGGING_RULES")
            && !qEnvironmentVariableIsSet("QT_LOGGING_CONF")) {
#ifdef QT_NO_DEBUG
        QLoggingCategory::setFilterRules(QStringLiteral("*.debug=false\n*.info=false\n*.warning=false\n"
                                                        "portlight.preview.warning=true"));
#else
        QLoggingCategory::setFilterRules(QStringLiteral("*.debug=false\n*.info=true"));
#endif
    }

    qmlRegisterType<MarkdownDocument>("harbour.portlight", 1, 0, "MarkdownDocument");
    qmlRegisterType<GifSource>("harbour.portlight", 1, 0, "GifSource");
    qmlRegisterType<MarkdownParser>("harbour.portlight", 1, 0, "MarkdownParser");
    qmlRegisterUncreatableType<VaultIndex>("harbour.portlight", 1, 0, "VaultIndex",
                                           "Created by VaultBackend");
    qmlRegisterUncreatableType<MarkdownAst>("harbour.portlight", 1, 0, "MarkdownAst",
                                           "Created by MarkdownParser");
    qmlRegisterUncreatableType<MarkdownRegion>("harbour.portlight", 1, 0, "MarkdownRegion",
                                              "Created by MarkdownParser");

    QScopedPointer<QQuickView> view(SailfishApp::createView());
    VaultBackend vault;

    view->rootContext()->setContextProperty(QStringLiteral("vault"), &vault);
    view->rootContext()->setContextProperty(QStringLiteral("portlightBuildVersion"),
                                            app->applicationVersion());
    const QString settingsPath = QStringLiteral("/apps/") + QStringLiteral(PORTLIGHT_APPLICATION_ID);
    view->rootContext()->setContextProperty(QStringLiteral("portlightSettingsPath"), settingsPath);
    view->setSource(SailfishApp::pathTo(QStringLiteral("qml/harbour-portlight.qml")));
    view->show();
    qCDebug(lcApplication) << "Application started";

    const int result = app->exec();
    view.reset();
    return result;
}
