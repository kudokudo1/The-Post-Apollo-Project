#!/usr/bin/env node
"use strict";
// Execute the exact onClicked QML JavaScript against isolated StatusNotifier
// doubles. This never creates a menu, clicks the desktop or changes app data.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const source = fs.readFileSync(
    path.resolve(__dirname, "../../modules/Tray.qml"), "utf8"
);
const start = "onClicked: function (mouse) {";
const end = "\n                    }\n\n                    onWheel:";
assert.equal(source.split(start).length - 1, 1);
const body = source.split(start, 2)[1].split(end, 1)[0];
assert.ok(body.includes("trayNativeMenu.open();"));
// Execute the real QML Lutris identity predicate as JavaScript. An exact
// registered app identity may use a Desktop ID or AppIndicator service ID.
const lutrisStart = "function isLutrisTrayItem(item) {";
assert.equal(source.split(lutrisStart).length - 1, 1);
const lutrisBody = source.split(lutrisStart, 2)[1].split(
    "\n    }\n\n    function openZoomFromTray(item)", 1
)[0];
const isLutrisTrayItem = vm.runInNewContext(
    "(function(item) {" + lutrisBody + "\n})"
);
for (const id of ["lutris", "net.lutris.Lutris",
                  "net_lutris_Lutris", "net.lutris.Lutris.desktop"])
    assert.equal(isLutrisTrayItem({id}), true, id);
assert.equal(isLutrisTrayItem({title:"Lutris"}), true);
for (const id of ["vesktop", "org.kde.LutrisHelper", "fake-lutris-app"])
    assert.equal(isLutrisTrayItem({id}), false, id);

const context = {
    Qt: { LeftButton: 1, RightButton: 2 },
    trayButton: { modelData: {} },
    trayDock: {
        isDiscordTrayItem: () => false, isLutrisTrayItem, tryVerifiedChatGptFocus:()=>false,
        openDiscordFromTray: () => {}, openZoomFromTray: () => false
    },
    trayNativeMenu: { open: () => {} },
};
const clicked = vm.runInNewContext("(function(mouse) {" + body + "\n})", context);
function click(button, settings) {
    let opens = 0, activates = 0, discord = 0, zoom = 0;
    context.trayButton.modelData = {
        id: settings.id ?? "", title: settings.title ?? "",
        hasMenu: !!settings.hasMenu,
        onlyMenu: !!settings.onlyMenu,
        menu: settings.menu ?? null,
        activate: () => activates++
    };
    context.trayDock.isDiscordTrayItem = () => !!settings.discord;
    context.trayDock.openDiscordFromTray = () => discord++;
    context.trayDock.openZoomFromTray = () => { if(!settings.zoom) return false; zoom++; return true; };
    context.trayNativeMenu.open = () => opens++;
    context.trayDock.tryVerifiedChatGptFocus=()=>!!settings.verifiedFocus;
    clicked({button});
    return {opens, activates, discord, zoom};
}
assert.deepEqual(click(2, {hasMenu:true,menu:{}}),
    {opens:1,activates:0,discord:0,zoom:0}, "right-click opens app-supplied menu");
assert.deepEqual(click(2, {hasMenu:false,menu:null}),
    {opens:0,activates:0,discord:0,zoom:0}, "no fabricated context action");
assert.deepEqual(click(2, {hasMenu:true,menu:null}),
    {opens:0,activates:0,discord:0,zoom:0}, "null menu is not opened");
assert.deepEqual(click(1, {hasMenu:true,menu:{},onlyMenu:true}),
    {opens:1,activates:0,discord:0,zoom:0}, "menu-only left click");
assert.deepEqual(click(1, {hasMenu:false,menu:null,onlyMenu:false}),
    {opens:0,activates:1,discord:0,zoom:0}, "normal app left activation");
assert.deepEqual(click(1, {hasMenu:true,menu:{},discord:true}),
    {opens:0,activates:0,discord:1,zoom:0}, "existing Vesktop bridge retained");
assert.deepEqual(click(1, {id:"net.lutris.Lutris",hasMenu:true,menu:{}}),
    {opens:1,activates:0,discord:0,zoom:0},
    "Lutris left-click opens its own advertised menu when Activate may do nothing");
assert.deepEqual(click(1, {id:"lutris",hasMenu:false,menu:null}),
    {opens:0,activates:1,discord:0,zoom:0},
    "Lutris without a native menu retains normal activation fallback");
assert.deepEqual(click(1, {id:"another-app",hasMenu:true,menu:{}}),
    {opens:0,activates:1,discord:0,zoom:0},
    "another application's left-click activation is not replaced");
assert.deepEqual(click(2, {hasMenu:true,menu:{},discord:true}),
    {opens:1,activates:0,discord:0,zoom:0}, "right-click Discord remains native");

// The optional native identity route never runs for right clicks.
assert.deepEqual(click(1,{id:"chrome_status_icon_1",verifiedFocus:true}),{opens:0,activates:0,discord:0,zoom:0});
assert.deepEqual(click(2,{id:"chrome_status_icon_1",verifiedFocus:true,hasMenu:true,menu:{}}),{opens:1,activates:0,discord:0,zoom:0});
// Exercise the exact delegate's admission and exit JavaScript, rather than
// granting authority from generic app-provided Id in the fixture.
const routeBody=source.split("function tryVerifiedChatGptFocus(delegate) {",2)[1].split("\n    }\n    Process",1)[0];
const routeCtx={trayButton:{modelData:null},focusIntent:null,trayFocus:{running:false},Quickshell:{shellPath:x=>x}};
routeCtx.trayDock={};
Object.defineProperty(routeCtx.trayDock,"focusIntent",{get:()=>routeCtx.focusIntent,set:v=>routeCtx.focusIntent=v});
const routeNative=vm.runInNewContext("(function(delegate){"+routeBody+"\n})",routeCtx);
const replyBody=source.split("onExited:function(code,status) {",2)[1].split("\n        }",1)[0];
const reply=vm.runInNewContext("(function(code,status){"+replyBody+"\n})",routeCtx);
routeCtx.trayButton.modelData={id:"chrome_status_icon_1"};
assert.equal(routeNative(routeCtx.trayButton),false,"stock Quickshell unchanged");
let activated=0;
let exact={id:"chrome_status_icon_1",registrationAddress:":1.4/StatusNotifierItem",registrationService:":1.4",registrationObjectPath:"/StatusNotifierItem",activate:()=>activated++};
routeCtx.trayButton.modelData=exact;
assert.equal(routeNative(routeCtx.trayButton),true);assert.equal(routeNative(routeCtx.trayButton),true,"one pending intent");
assert.equal(routeCtx.trayFocus.command[2],exact.registrationAddress);
reply(0,0); assert.equal(activated,0);
assert.equal(routeNative(routeCtx.trayButton),true); reply(10,0);assert.equal(activated,1);
assert.equal(routeNative(routeCtx.trayButton),true);reply(11,0);assert.equal(activated,1);
assert.equal(routeNative(routeCtx.trayButton),true);routeCtx.trayButton.modelData={...exact};reply(10,0);assert.equal(activated,1,"stale delegate refusal");

// Exact bridge predicate stays independently tested against the actual QML.
const zoomBody = source.split("function openZoomFromTray(item) {",2)[1].split("\n    }\n\n    function openDiscordFromTray()",1)[0];
const zoomReadback=[];
const openZoom=vm.runInNewContext("(function(item) {"+zoomBody+"\n})",{
    ZoomNavigationBridge:{requestDesktop:(id,reason)=>{zoomReadback.push([id,reason]);return id==="us.zoom.Zoom";}}
});
assert.equal(openZoom(null),false);
assert.equal(openZoom({id:"us.zoom.Zoom"}),true);
assert.equal(openZoom({id:"unrelated"}),false);
assert.deepEqual(zoomReadback,[["us.zoom.Zoom","tray"],["unrelated","tray"]]);
assert.deepEqual(click(1,{id:"us.zoom.Zoom",hasMenu:true,menu:{},zoom:true}),{opens:0,activates:0,discord:0,zoom:1},"admitted Zoom opens Camera instead of duplicate activation");
assert.deepEqual(click(2,{id:"us.zoom.Zoom",hasMenu:true,menu:{},zoom:true}),{opens:1,activates:0,discord:0,zoom:0},"Zoom right click still opens native app menu");

// The whole tray shares one computed accent regardless of what icon is under
// the mouse. This is the actual QML expression, not a reimplementation.
const colorStart = "readonly property color accentColor:";
assert.equal(source.split(colorStart).length - 1, 1);
const expression = source.split(colorStart,2)[1].split("\n\n",1)[0];
const Colors = {cyan:"#00ffff",magenta:"#ff00ff",orange:"#ff9900",white:"#ffffff"};
function accent(pressed, hovered, menuOpen) {
    return vm.runInNewContext("(" + expression + ")", {
        trayButtonPressed:pressed, trayButtonHovered:hovered,
        trayMenuOpen:menuOpen, Colors
    });
}
assert.equal(accent(false,false,false),Colors.cyan,"idle tray cyan");
assert.equal(accent(false,true,false),Colors.orange,"hovered tray orange");
assert.equal(accent(true,false,false),Colors.orange,"pressed tray orange");
assert.equal(accent(false,false,true),Colors.magenta,"native menu open magenta");
assert.equal(accent(true,true,true),Colors.magenta,"open beats hovering and press");

const iconColorStart = "readonly property color iconAccentColor:";
assert.equal(source.split(iconColorStart).length - 1,1);
const iconExpression = source.split(iconColorStart,2)[1].split("\n\n",1)[0];
function iconAccent(onDesktop, hovered, pressed) {
    return vm.runInNewContext("(" + iconExpression + ")", {
        trayButton:{appOnDesktop:onDesktop},
        trayButtonMouse:{containsMouse:hovered,pressed:pressed},
        Colors
    });
}
assert.equal(iconAccent(true,false,false),Colors.magenta,
    "visible desktop application stays magenta without hover");
assert.equal(iconAccent(true,true,true),Colors.magenta,
    "visible app state takes priority over pointer state");
assert.equal(iconAccent(false,false,false),Colors.cyan,
    "background registered app has idle cyan");
assert.equal(iconAccent(false,true,false),Colors.orange,
    "background registered app turns orange on hover");
assert.equal(iconAccent(false,false,true),Colors.orange,
    "background registered app turns orange when pressed");

// Evaluate the actual *base* SafeDropShadow color expression, not merely
// the extra active halo. A fixed cyan base + magenta second halo can
// visually combine to pale white even when the open accent is magenta.
const baseIconGlow = source.split("id: trayIconGlow", 2)[1]
    .split("id: trayActiveIconGlow", 1)[0];
assert.ok(baseIconGlow, "base glow is present before the active glow");
const baseColorMatch = baseIconGlow.match(
    /color:\s*(trayButton\.appOnDesktop\s*\?\s*Colors\.magenta\s*:\s*Colors\.cyan)/
);
assert.ok(baseColorMatch, "base icon halo switches cyan to magenta on visible window");
function baseIconGlowColor(onDesktop) {
    return vm.runInNewContext("(" + baseColorMatch[1] + ")", {
        trayButton: {appOnDesktop: onDesktop}, Colors
    });
}
assert.equal(baseIconGlowColor(true), Colors.magenta, "visible base halo magenta");
assert.equal(baseIconGlowColor(false), Colors.cyan, "hidden base halo cyan");
const activeIconGlow = source.split("id: trayActiveIconGlow", 2)[1]
    .split("QsMenuAnchor {", 1)[0];
assert.match(activeIconGlow, /visible:\s*trayButton\.appOnDesktop/);
assert.match(activeIconGlow, /color:\s*trayButton\.iconAccentColor/);
assert.equal(iconAccent(true,false,false),baseIconGlowColor(true),
    "visible app base and active sampled icon glows must match magenta");


// Execute the actual QML desktop visibility binding using isolated Sway
// policy values, without inventing a click-driven active flag.
const desktopStart = "readonly property bool appOnDesktop:";
assert.equal(source.split(desktopStart).length - 1, 1);
const desktopExpr = source.split(desktopStart,2)[1].split("\n\n",1)[0];
function appOnDesktop(modelData, visibleKeys) {
    return vm.runInNewContext("(" + desktopExpr + ")", {
        trayButton:{modelData},
        trayDock:{visibleDesktopKeys:visibleKeys},
        DesktopVisibility:{hasVisibleDesktopWindow: (item, keys) =>
            !!item && keys.includes(item.id)}
    });
}
assert.equal(appOnDesktop({id:"vesktop"},["vesktop"]),true);
assert.equal(appOnDesktop({id:"vesktop"},[]),false);
assert.match(source,/readonly property bool cardEmphasized:\s*trayButton\.appOnDesktop/);
assert.match(source,/visible:\s*trayButton\.appOnDesktop/);
assert.doesNotMatch(source,/readonly property bool cardEmphasized:\s*trayButton\.appRegistered/);
assert.match(source,/trayMenuOpen \? 0\.72/);
assert.match(source,/trayMenuOpen \? 0\.18/);
assert.match(source,/onOpened: trayDock\.openMenuAnchor = trayNativeMenu/);
assert.match(source,/onClosed:\s*\{\s*if \(trayDock\.openMenuAnchor === trayNativeMenu\)/);
assert.match(source,/Component\.onDestruction:\s*\{\s*if \(trayDock\.openMenuAnchor === trayNativeMenu\)/);
// Evaluate the actual outer border independently from the halo accent.
const borderMatch = source.match(/^    border\.color:\s*([^\n]+)$/m);
assert.ok(borderMatch, "outer tray border binding");
function outerBorder(pressed, hovered, menuOpen) {
    return vm.runInNewContext("(" + borderMatch[1] + ")", {
        trayButtonPressed:pressed, trayButtonHovered:hovered,
        trayMenuOpen:menuOpen, Colors
    });
}
assert.equal(outerBorder(false,false,false),Colors.white,"idle border white");
assert.equal(outerBorder(false,true,false),Colors.orange,"hover border orange");
assert.equal(outerBorder(true,false,false),Colors.orange,"pressed border orange");
assert.equal(outerBorder(false,false,true),Colors.magenta,"open border magenta");
assert.equal(outerBorder(true,true,true),Colors.magenta,"open border precedence");
const perimeter = source.split("DockPerimeterGlow {",2)[1].split("\n    }",1)[0];
assert.match(perimeter,/glowColor:\s*trayDock\.accentColor/);
assert.match(perimeter,/lineThickness:\s*trayDock\.border\.width/);
assert.match(perimeter,/z:\s*3/);
assert.equal((source.match(/color: trayDock\.accentColor/g)||[]).length,4);
assert.match(source,/HoverHandler\s*\{\s*id:\s*trayHoverHandler\s*blocking:\s*false/);
assert.match(source,/readonly property bool trayButtonHovered:\s*trayHoverHandler\.hovered/);
assert.doesNotMatch(source,/trayDock\.trayButtonHovered\s*=/);
assert.match(source,/text:\s*"TRAY"[\s\S]*?color:\s*trayDock\.accentColor/);
assert.match(source,/QsMenuAnchor\s*\{[\s\S]*?menu:\s*trayButton\.modelData\.menu/);
assert.match(source,/anchor\.item:\s*trayButton/);
assert.match(source,/anchor\.edges:\s*Edges\.Top/);
assert.match(source,/anchor\.gravity:\s*Edges\.Top/);
console.log("Tray native clicks, outer accent and persistent registered-app magenta/card: PASS");
