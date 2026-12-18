#include <QGuiApplication>
#include <QQuickItem>
#include <QQuickWindow>
#include <QQmlExtensionPlugin>
#include <qqml.h>
#include <QTest>
class Probe : public QObject {
 Q_OBJECT
public:
 using QObject::QObject;
 Q_INVOKABLE void send(QQuickItem *item, int stage) {
  if (!item || !item->window() || QGuiApplication::platformName()!="offscreen") return;
  auto *w=item->window();
  const QPoint p=item->mapToScene({item->width()/2,item->height()/2}).toPoint();
  if(stage==0) QTest::mouseMove(w,p);
  if(stage==1) QTest::mousePress(w,Qt::LeftButton,Qt::NoModifier,p);
  if(stage==2) QTest::mouseMove(w,p+QPoint(6,6));
  if(stage==3) QTest::mouseRelease(w,Qt::LeftButton,Qt::NoModifier,p);
  if(stage==4) QTest::mouseMove(w,{500,320});
 }
};
class Plugin: public QQmlExtensionPlugin {
 Q_OBJECT
 Q_PLUGIN_METADATA(IID "org.qt-project.Qt.QQmlExtensionInterface")
 void registerTypes(const char *uri) override { qmlRegisterType<Probe>(uri,1,0,"Probe"); }
};
#include "Probe.moc"
