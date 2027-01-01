#include <QtGui/QTabletEvent>
#include <QtGui/QMouseEvent>
#include <QtGui/QPointingDevice>
#include <QtQuick/QQuickItem>
#include <QtQuick/QQuickWindow>
#include <QtCore/QCoreApplication>
#include <QtQml/QQmlExtensionPlugin>
#include <QtQml/qqml.h>

class TabletInput : public QObject {
    Q_OBJECT
public:
    TabletInput(QObject *parent=nullptr) : QObject(parent),
      device(new QPointingDevice("Synthetic pressure witness", 7312, QInputDevice::DeviceType::Stylus,
        QPointingDevice::PointerType::Pen, QInputDevice::Capability::Position|QInputDevice::Capability::Pressure,
        1, 3, QString(), QPointingDeviceUniqueId::fromNumericId(7312), this)) {}
    Q_INVOKABLE bool send(QQuickItem *item, int action, double x, double y, double pressure, int modifiers=0) {
        if(!item || !item->window() || action<0 || action>2 || pressure<0 || pressure>1) return false;
        auto *window=item->window();const QPointF pos=item->mapToScene(QPointF(x,y));
        const QPointF global=window->mapToGlobal(pos.toPoint())+(pos-pos.toPoint());
        const auto type=action==0?QEvent::TabletPress:action==1?QEvent::TabletMove:QEvent::TabletRelease;
        const auto button=action==1?Qt::NoButton:Qt::LeftButton;
        const auto buttons=action==2?Qt::NoButton:Qt::LeftButton;
        QTabletEvent event(type,device,pos,global,pressure,0,0,0,0,0,Qt::KeyboardModifiers(modifiers),button,buttons);
        event.setTimestamp(++tick);QCoreApplication::sendEvent(window,&event);
        return true;
    }
    // Explicitly model the companion pointer stream emitted by some
    // platform/tablet drivers. It carries no new document authority.
    Q_INVOKABLE bool sendMouse(QQuickItem *item, int action, double x, double y, bool synthesized=true) {
        if(!item || !item->window() || action<0 || action>2) return false;
        auto *window=item->window();const QPointF pos=item->mapToScene(QPointF(x,y));
        const QPointF global=window->mapToGlobal(pos.toPoint())+(pos-pos.toPoint());
        const auto type=action==0?QEvent::MouseButtonPress:action==1?QEvent::MouseMove:QEvent::MouseButtonRelease;
        const auto button=action==1?Qt::NoButton:Qt::LeftButton;
        const auto buttons=action==2?Qt::NoButton:Qt::LeftButton;
        QMouseEvent event(type,pos,pos,global,button,buttons,Qt::NoModifier,
            synthesized?Qt::MouseEventSynthesizedByQt:Qt::MouseEventNotSynthesized);
        event.setTimestamp(++tick);QCoreApplication::sendEvent(window,&event);
        return true;
    }
private:
    QPointingDevice *device;quint64 tick=100;
};
class TabletPlugin : public QQmlExtensionPlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "org.qt-project.Qt.QQmlExtensionInterface/1.0")
public:
    void registerTypes(const char *uri) override { qmlRegisterType<TabletInput>(uri,1,0,"TabletInput"); }
};
#include "witness.moc"
