#include <QGuiApplication>
#include <QQuickItem>
#include <QQuickWindow>
#include <QtQml>
#include <QQmlExtensionPlugin>
#include <QTest>
#include <QtMath>
class Probe : public QObject {
 Q_OBJECT
public:
 using QObject::QObject;
 Q_INVOKABLE bool drag(QQuickItem *item, int from, int to) {
  auto *w=item ? item->window() : nullptr;
  if (!w || !w->isExposed() || QGuiApplication::platformName()!="offscreen") return false;
  QPoint a=item->mapToScene({qreal(from),item->height()/2}).toPoint();
  QPoint b=item->mapToScene({qreal(to),item->height()/2}).toPoint();
  QTest::mousePress(w,Qt::LeftButton,Qt::NoModifier,a);
  QTest::mouseMove(w,b,40);
  QTest::mouseRelease(w,Qt::LeftButton,Qt::NoModifier,b);
  return true;
 }
 Q_INVOKABLE bool capture(QQuickItem *item, const QString &path) {
  auto *w=item ? item->window() : nullptr;
  return w && QGuiApplication::platformName()=="offscreen" && w->grabWindow().save(path);
 }
 Q_INVOKABLE bool vertical(QQuickItem *item) {
  auto *w=item ? item->window() : nullptr;
  if (!w || QGuiApplication::platformName()!="offscreen") return false;
  const QPoint a=item->mapToScene({item->width()/2,item->height()-8}).toPoint();
  const QPoint b=item->mapToScene({item->width()/2,8}).toPoint();
  QTest::mousePress(w,Qt::LeftButton,Qt::NoModifier,a);
  QTest::mouseMove(w,b,40);
  QTest::mouseRelease(w,Qt::LeftButton,Qt::NoModifier,b);
  return true;
 }
 Q_INVOKABLE bool activate(QQuickItem *item, bool keyboard) {
  auto *window=item ? item->window() : nullptr;
  if (!window || QGuiApplication::platformName()!="offscreen") return false;
  if (keyboard) {
    item->forceActiveFocus();
    QTest::keyClick(window, Qt::Key_Return);
  } else {
    QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier,
                      item->mapToScene({item->width()/2,item->height()/2}).toPoint());
  }
  return true;
 }
 Q_INVOKABLE bool roundCapDepth(QQuickItem *cap) {
  auto *w=cap ? cap->window() : nullptr;
  if (!w || QGuiApplication::platformName()!="offscreen") return false;
  const QPoint top=cap->mapToScene({cap->width()*.73,cap->height()*.23}).toPoint();
  const QPoint bottom=cap->mapToScene({cap->width()*.73,cap->height()*.76}).toPoint();
  const QImage image=w->grabWindow();
  return image.valid(top) && image.valid(bottom)
      && image.pixelColor(top).lightness()>=image.pixelColor(bottom).lightness()+7;
 }
 Q_INVOKABLE bool roundKeyStage(QQuickItem *item, int stage) {
  auto *w=item ? item->window() : nullptr;
  if (!w || QGuiApplication::platformName()!="offscreen") return false;
  const QPoint center=item->mapToScene({item->width()/2,item->height()/2}).toPoint();
  if (stage==0) QTest::mouseMove(w,center);
  else if (stage==1) QTest::mousePress(w,Qt::LeftButton,Qt::NoModifier,center);
  else {
   const QPoint outside=item->mapToScene({-12,-12}).toPoint();
   QTest::mouseMove(w,outside);
   QTest::mouseRelease(w,Qt::LeftButton,Qt::NoModifier,outside);
  }
  return true;
 }
 Q_INVOKABLE bool clickAt(QQuickItem *item, qreal x, qreal y) {
  auto *w=item ? item->window() : nullptr;
  if (!w || QGuiApplication::platformName()!="offscreen") return false;
  QTest::mouseClick(w,Qt::LeftButton,Qt::NoModifier,item->mapToScene({x,y}).toPoint());
  return true;
 }
 Q_INVOKABLE bool typeSearch(QQuickItem *field) {
  auto *w=field ? field->window() : nullptr;
  if (!w || QGuiApplication::platformName()!="offscreen") return false;
  QTest::mouseClick(w,Qt::LeftButton,Qt::NoModifier,field->mapToScene({7,7}).toPoint());
  QTest::keyClick(w,Qt::Key_H);
  QTest::keyClick(w,Qt::Key_I);
  QTest::keyClick(w,Qt::Key_Return);
  return true;
 }
 Q_INVOKABLE bool keyStage(QQuickItem *item, int key, bool held) {
  if (!item || !item->window()) return false;
  auto *window=item->window();
  if (held) QTest::keyPress(window, static_cast<Qt::Key>(key));
  else QTest::keyRelease(window, static_cast<Qt::Key>(key));
  return true;
 }
 Q_INVOKABLE void right(QQuickItem *item) {
  if (item && item->window() && QGuiApplication::platformName()=="offscreen")
    QTest::keyClick(item->window(),Qt::Key_Right);
 }
 Q_INVOKABLE bool pixels(QQuickItem *thumb, const QColor &pigment) {
  if (!thumb || !thumb->window() || QGuiApplication::platformName()!="offscreen") return false;
  const auto p=thumb->mapToScene({3,3}).toPoint();
  auto im=thumb->window()->grabWindow();
  if (!im.valid(p) || !pigment.isValid()) return false;
  const QColor actual=im.pixelColor(p);
  return qAbs(actual.red()-pigment.red())<=8 && qAbs(actual.green()-pigment.green())<=8
      && qAbs(actual.blue()-pigment.blue())<=8;
 }
};
class Plugin : public QQmlExtensionPlugin {
 Q_OBJECT
 Q_PLUGIN_METADATA(IID "org.qt-project.Qt.QQmlExtensionInterface")
 void registerTypes(const char *uri) override {qmlRegisterType<Probe>(uri,1,0,"Probe");}
};
#include "Probe.moc"