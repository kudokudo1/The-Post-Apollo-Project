.pragma library
// Existing controlMenus actions only. Never a command, URL, message or
// protected operation. The receiver supplies the actual menu owner callbacks.
var actions=["todo","social","finance","notifications","apolloHub","clock","weatherStation","media","git","hospital"];
function allowed(action){return typeof action==="string"&&actions.includes(action);}
function dispatch(action,owners){
    if(!allowed(action)||!owners||typeof owners[action]!=="function")return false;
    owners[action]();return true;
}
