#include <QGuiApplication>
#include <QLoggingCategory>
#include <QQmlContext>
#include <QQuickView>
#include <QScopedPointer>
#include <QtQml>

#include <sailfishapp.h>

#include "vaultbackend.h"
#include "markdownDocument.h"
//#include "markdownparser.h"

Q_LOGGING_CATEGORY(lcApplication, "portlight.app")

int main(int argc, char *argv[])
{
    QScopedPointer<QGuiApplication> app(SailfishApp::application(argc, argv));
    if (!qEnvironmentVariableIsSet("QT_LOGGING_RULES")
            && !qEnvironmentVariableIsSet("QT_LOGGING_CONF")) {
#ifdef QT_NO_DEBUG
        QLoggingCategory::setFilterRules(QStringLiteral("*.debug=false\n*.info=false\n*.warning=false"));
#else
        QLoggingCategory::setFilterRules(QStringLiteral("*.debug=false\n*.info=true"));
#endif
    }

//    const char* appName = "harbour.portlight";

//    qmlRegisterType<MarkdownDocument>(appName, 1, 0, "MarkdownDocument");
    qmlRegisterType<MarkdownDocument>("harbour.portlight", 1, 0, "MarkdownDocument");
//    qmlRegisterType<MarkdownParser>(appName, 1, 0, "MarkdownParser");

    QScopedPointer<QQuickView> view(SailfishApp::createView());
    VaultBackend vault;

    view->rootContext()->setContextProperty(QStringLiteral("vault"), &vault);
    view->setSource(SailfishApp::pathTo(QStringLiteral("qml/harbour-portlight.qml")));
    view->show();
    qCDebug(lcApplication) << "Application started";

    return app->exec();
}
