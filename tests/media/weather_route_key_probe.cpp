#include <QByteArray>
#include <QQuickItem>
#include <QQuickWindow>
#include <QQmlExtensionPlugin>
#include <QTest>
#include <QtQml>

// Dedicated fixture only: send Space to this disposable Deck's own window.
// TestCase's generic key helpers target the globally active window instead.
class RouteKeyProbe : public QObject {
    Q_OBJECT
public:
    using QObject::QObject;
    Q_INVOKABLE bool space(QQuickItem *key, bool down) {
        auto *window = key ? key->window() : nullptr;
        if (!window || !window->isExposed()
                || qgetenv("PA_WEATHER_ROUTE_TEST_DECK") != "1"
                || !qgetenv("XDG_RUNTIME_DIR").startsWith("/var/tmp/pa-weather-audio-test."))
            return false;
        if (down) {
            key->forceActiveFocus();
            QTest::keyPress(window, Qt::Key_Space);
        } else {
            QTest::keyRelease(window, Qt::Key_Space);
        }
        return true;
    }
};

class Plugin : public QQmlExtensionPlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "org.qt-project.Qt.QQmlExtensionInterface")
    void registerTypes(const char *uri) override {
        qmlRegisterType<RouteKeyProbe>(uri, 1, 0, "RouteKeyProbe");
    }
};
#include "RouteKeyProbe.moc"
