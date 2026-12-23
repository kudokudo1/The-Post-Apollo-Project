#include <QGuiApplication>
#include <QQuickItem>
#include <QQuickWindow>
#include <QtQml>
#include <QQmlExtensionPlugin>
#include <QTest>

class Probe : public QObject {
 Q_OBJECT
public:
 using QObject::QObject;
 Q_INVOKABLE bool mouse(QQuickItem *item, int stage, int modifiers) {
  auto *w=item ? item->window() : nullptr;
  if (!w || !w->isExposed() || QGuiApplication::platformName()!="offscreen") return false;
  QPoint at=item->mapToScene({item->width()/2,item->height()/2}).toPoint();
  auto mods=Qt::KeyboardModifiers::fromInt(modifiers);
  if (stage==1) QTest::mousePress(w,Qt::LeftButton,mods,at);
  else if (stage==2) QTest::mouseRelease(w,Qt::LeftButton,mods,at);
  else QTest::mouseClick(w,Qt::LeftButton,mods,at);
  return true;
 }
 Q_INVOKABLE bool key(QQuickItem *item, int stage, int key, int modifiers) {
  auto *w=item ? item->window() : nullptr;
  if (!w || !w->isExposed() || QGuiApplication::platformName()!="offscreen") return false;
  auto k=static_cast<Qt::Key>(key); auto mods=Qt::KeyboardModifiers::fromInt(modifiers);
  if (stage==1) QTest::keyPress(w,k,mods);
  else if (stage==2) QTest::keyRelease(w,k,mods);
  else QTest::keyClick(w,k,mods);
  return true;
 }
};
class Plugin : public QQmlExtensionPlugin {
 Q_OBJECT
 Q_PLUGIN_METADATA(IID "org.qt-project.Qt.QQmlExtensionInterface")
 void registerTypes(const char *uri) override { qmlRegisterType<Probe>(uri,1,0,"Probe"); }
};
#include "Probe.moc"
