#!/usr/bin/env python3
"""Native Qt witness of the actual stored-observation Weather icon; no service or network."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication, QColor
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickWindow,QQuickItem
from PySide6.QtTest import QTest
repo=Path(__file__).resolve().parents[2]
app=QGuiApplication([]);engine=QQmlEngine();component=QQmlComponent(engine)
component.setData(b'''
import QtQuick
import QtQuick.Window
import "../../components"
Window {
    width:500;height:750;visible:true;color:"#110b19"
    NotificationSemanticIcon{id:rain;objectName:"rain";x:4;y:4;width:64;height:64;role:"weather-condition"
        weatherSnapshot:({kind:"weather",weatherCode:296,condition:"Light rain",temperatureF:60,solar:"day"})}
    NotificationSemanticIcon{id:legacy;objectName:"legacy";x:78;y:4;width:64;height:64;role:"weather-condition"
        weatherSnapshot:({kind:"weather",weatherCode:null,condition:"Clear",temperatureF:60,solar:"day"})}
    NotificationSemanticIcon{id:unknown;objectName:"unknown";x:152;y:4;width:64;height:64;role:"weather-condition"
        weatherSnapshot:({kind:"weather",weatherCode:399,condition:"UNKNOWN",temperatureF:60,solar:"unknown"})}
    WeatherNotificationDeck {
        id:deck;objectName:"unknownDeck";x:4;y:80;width:440;compact:true
        snapshot:({kind:"weather",condition:"UNKNOWN",weatherCode:null,temperatureF:60,feelsLikeF:59,
            solar:"unknown",moonPhase:"unknown",cloudCover:null,uvIndex:null,
            humidity:50,wind:8,direction:"NW",aqi:null,aqiLabel:"",pm25:null,pm10:null,
            ozone:null,nitrogenDioxide:null,carbonMonoxide:null,dust:null,observedAt:"2026-12-30T12:00:00Z",
            forecasts:[{date:"2026-12-30",time:"15:00",condition:"UNKNOWN",weatherCode:null,temperatureF:61,
              rainChance:null,humidity:null,aqi:null,solar:"unknown",moonPhase:"unknown"}]})
    }
}
''',QUrl.fromLocalFile(str(repo/"tests/fixtures/WeatherNotificationIconTest.qml")))
assert component.isReady(),component.errorString()
w=component.create();assert w;QTest.qWait(700)
def named(parent,name):
    if parent.objectName()==name:return parent
    if hasattr(parent,"childItems"):
        for child in parent.childItems():
            found=named(child,name)
            if found:return found
def find(parent,name):
    result=named(parent,name);assert result,name;return result
root=w.contentItem()
rain,legacy,unknown=[find(root,n) for n in ("rain","legacy","unknown")]
for owner,candidate in [(rain,"rain-light"),(legacy,"sun-uv-low")]:
    art=find(owner,"notificationCurrentWeatherArtwork")
    assert art.property("available"),owner.objectName()
    if owner is rain:assert art.property("candidate")==candidate
    else:assert art.property("candidate").startswith("sun"),art.property("candidate")
    loader=find(owner,"notificationUnknownWeatherInstrument")
    assert not loader.property("active")
u=find(unknown,"notificationCurrentWeatherGlyph")
state=u.property("conditionState").toVariant()
assert state["label"]=="UNKNOWN CONDITION"
fallback=find(unknown,"notificationUnknownWeatherInstrument")
assert fallback.property("active")
art=fallback.property("item")
assert art.property("available") and art.property("fahrenheit")==60
deck=find(root,"unknownDeck")
for name,expected in [("weatherNotificationUnknownCondition",60),("weatherForecastUnknownCondition_0",61)]:
    slot=find(deck,name)
    assert slot.property("active"),name
    needle=slot.property("item")
    assert needle.property("available") and needle.property("fahrenheit")==expected,name
# Check the actual unknown icon has real rendered non-background pixels.
img=w.grabWindow();bg=QColor("#110b19")
assert sum(img.pixelColor(x,y)!=bg for x in range(152,216) for y in range(4,68))>20
if os.environ.get("PA_WEATHER_ICON_CAPTURE"):
    img.copy(0,0,220,72).save(os.environ["PA_WEATHER_ICON_CAPTURE"])
    img.save(os.environ["PA_WEATHER_ICON_CAPTURE"]+".deck.png")
w.close();print("WEATHER_NOTIFICATION_ICON_NATIVE_PASS known, legacy typed text, unknown measured instrument")
