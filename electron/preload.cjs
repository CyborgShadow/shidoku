// Tells the page it is running as the desktop app (so it skips the web service worker).
const {contextBridge} = require('electron');
contextBridge.exposeInMainWorld('shidokuNative', {platform: 'desktop'});
