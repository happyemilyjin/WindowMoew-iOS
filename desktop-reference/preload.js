const { contextBridge, ipcRenderer } = require('electron');

// 暴露最小 API 给渲染进程
contextBridge.exposeInMainWorld('electronAPI', {
    onGlobalKey: (callback) => {
        ipcRenderer.on('global-key', (event, data) => callback(data));
    },
    requestAccessibility: () => ipcRenderer.send('request-accessibility')
});