const { app, BrowserWindow, Menu, Tray, screen, ipcMain, dialog, nativeImage } = require('electron');
let uiohook;
const path = require('path');
const fs = require('fs');

// 在创建任何窗口之前禁用硬件加速，避免 Windows 上透明窗口导致的 GPU 进程崩溃
app.disableHardwareAcceleration();
// 避免 GPU 磁盘缓存权限错误
app.commandLine.appendSwitch('disable-gpu-shader-disk-cache');
// 将 userData 重定向到应用目录下的本地可写路径
try {
    const userDataPath = path.join(__dirname, 'user-data');
    if (!fs.existsSync(userDataPath)) {
        fs.mkdirSync(userDataPath, { recursive: true });
    }
    app.setPath('userData', userDataPath);
} catch (e) {
    // 忽略 userData 目录创建失败
}

let mainWindow;
let tray;
let isAlwaysOnTop = true;
let opacity = 1.0;

function createWindow() {
    // 获取主显示器的工作区域
    const { width, height } = screen.getPrimaryDisplay().workAreaSize;
    
    // 创建透明窗口
    mainWindow = new BrowserWindow({
        width: 350,
        height: 300,
        x: width - 400,
        y: height - 350,
        frame: false,
        transparent: true,
        alwaysOnTop: true,
        skipTaskbar: false,
        resizable: false,
        movable: true,
        webPreferences: {
            nodeIntegration: false,
            contextIsolation: true,
            preload: path.join(__dirname, 'preload.js')
        },
        hasShadow: false,
        backgroundColor: '#00000000'
    });

    // 设置窗口为鼠标事件穿透（可选）
    // mainWindow.setIgnoreMouseEvents(true, { forward: true });
    
    // 加载页面
    mainWindow.loadFile('index.html');
    
    // 防止窗口关闭，只是隐藏
    mainWindow.on('close', (event) => {
        if (!app.isQuitting) {
            event.preventDefault();
            mainWindow.hide();
        }
    });

    // 创建系统托盘
    createTray();
    
    // 创建右键菜单
    createContextMenu();
}

function createTray() {
    // 创建系统托盘图标（需要准备一个 16x16 或 32x32 的图标）
    const iconPath = path.join(__dirname, 'icon.png');
    let trayImage;

    try {
        if (fs.existsSync(iconPath)) {
            const img = nativeImage.createFromPath(iconPath);
            if (!img.isEmpty()) {
                trayImage = img;
            }
        }
    } catch (e) {
        // 忽略读取图标异常，使用后备方案
    }

    if (!trayImage) {
        // 如果没有可用图标，则跳过托盘创建，避免应用崩溃
        console.warn('Tray icon not found or invalid, skipping tray creation.');
        return;
    }

    tray = new Tray(trayImage);
    
    const contextMenu = Menu.buildFromTemplate([
        {
            label: '显示/隐藏',
            click: () => {
                if (mainWindow.isVisible()) {
                    mainWindow.hide();
                } else {
                    mainWindow.show();
                }
            }
        },
        {
            label: '置顶',
            type: 'checkbox',
            checked: isAlwaysOnTop,
            click: (menuItem) => {
                isAlwaysOnTop = menuItem.checked;
                mainWindow.setAlwaysOnTop(isAlwaysOnTop);
            }
        },
        {
            type: 'separator'
        },
        {
            label: '透明度',
            submenu: [
                {
                    label: '100%',
                    click: () => setOpacity(1.0)
                },
                {
                    label: '80%',
                    click: () => setOpacity(0.8)
                },
                {
                    label: '60%',
                    click: () => setOpacity(0.6)
                },
                {
                    label: '40%',
                    click: () => setOpacity(0.4)
                }
            ]
        },
        {
            label: '大小',
            submenu: [
                {
                    label: '小',
                    click: () => setWindowSize(250, 200)
                },
                {
                    label: '中',
                    click: () => setWindowSize(350, 300)
                },
                {
                    label: '大',
                    click: () => setWindowSize(450, 400)
                }
            ]
        },
        {
            type: 'separator'
        },
        {
            label: '重置位置',
            click: () => {
                const { width, height } = screen.getPrimaryDisplay().workAreaSize;
                mainWindow.setPosition(width - 400, height - 350);
            }
        },
        {
            type: 'separator'
        },
        {
            label: '退出',
            click: () => {
                app.isQuitting = true;
                app.quit();
            }
        }
    ]);
    
    tray.setToolTip('Bongo Cat');
    tray.setContextMenu(contextMenu);
    
    // 双击托盘图标显示/隐藏窗口
    tray.on('double-click', () => {
        if (mainWindow.isVisible()) {
            mainWindow.hide();
        } else {
            mainWindow.show();
        }
    });
}

function createContextMenu() {
    const contextMenu = Menu.buildFromTemplate([
        {
            label: '置顶',
            type: 'checkbox',
            checked: isAlwaysOnTop,
            click: (menuItem) => {
                isAlwaysOnTop = menuItem.checked;
                mainWindow.setAlwaysOnTop(isAlwaysOnTop);
            }
        },
        {
            label: '鼠标穿透',
            type: 'checkbox',
            checked: false,
            click: (menuItem) => {
                if (menuItem.checked) {
                    mainWindow.setIgnoreMouseEvents(true, { forward: true });
                } else {
                    mainWindow.setIgnoreMouseEvents(false);
                }
            }
        },
        {
            type: 'separator'
        },
        {
            label: '隐藏',
            click: () => mainWindow.hide()
        }
    ]);
    
    mainWindow.webContents.on('context-menu', () => {
        contextMenu.popup();
    });
}

function setOpacity(value) {
    opacity = value;
    mainWindow.setOpacity(opacity);
}

function setWindowSize(width, height) {
    mainWindow.setSize(width, height);
}

// 启动全局输入监听（主进程）
function startGlobalHooks() {
    try {
        const { uIOhook, UiohookKey } = require('uiohook-napi');
        uiohook = uIOhook;

        const keyCodeMap = {
            // 数字与字母
            2:'1',3:'2',4:'3',5:'4',6:'5',7:'6',8:'7',9:'8',10:'9',11:'0',
            16:'q',17:'w',18:'e',19:'r',20:'t',21:'y',22:'u',23:'i',24:'o',25:'p',
            30:'a',31:'s',32:'d',33:'f',34:'g',35:'h',36:'j',37:'k',38:'l',
            44:'z',45:'x',46:'c',47:'v',48:'b',49:'n',50:'m',
            // 功能键与符号（uiohook-napi keycode 基于键位，以下常见映射）
            1:'esc',
            12:'-',13:'=',14:'backspace',
            15:'tab',
            26:'[',27:']',43:'\\',39:';',40:"'",
            41:'`',51:',',52:'.',53:'/',
            28:'enter',
            42:'shift',54:'rshift',
            29:'ctrl',56:'alt',219:'win',
            57:'space',3640:'altgr',
            3639:'menu',
            // 箭头
            57419:'arrow-left',57416:'arrow-up',57424:'arrow-down',57421:'arrow-right',
            // F 区
            59:'f1',60:'f2',61:'f3',62:'f4',63:'f5',64:'f6',65:'f7',66:'f8',67:'f9',68:'f10',87:'f11',88:'f12'
        };

        uiohook.on('keydown', (event) => {
            const key = keyCodeMap[event.keycode];
            if (key) {
                mainWindow && mainWindow.webContents.send('global-key', { key, type: 'down', keycode: event.keycode });
            }
        });

        uiohook.on('keyup', (event) => {
            const key = keyCodeMap[event.keycode];
            if (key) {
                mainWindow && mainWindow.webContents.send('global-key', { key, type: 'up', keycode: event.keycode });
            }
        });

        uiohook.on('mousedown', (event) => {
            mainWindow && mainWindow.webContents.send('global-key', { button: event.button, type: 'mousedown', x: event.x, y: event.y });
        });

        uiohook.start();
    } catch (error) {
        console.error('Failed to start global hooks in main process:', error);
        setTimeout(() => {
            dialog.showMessageBox({
                type: 'info',
                title: '需要辅助功能权限',
                message: '为了监听全局键盘事件，Bongo Cat 需要辅助功能权限。\n\n请以管理员身份运行此程序。',
                buttons: ['我知道了']
            });
        }, 500);
    }
}

// 请求权限提示
ipcMain.on('request-accessibility', () => {
    dialog.showMessageBox(mainWindow, {
        type: 'info',
        title: '需要辅助功能权限',
        message: '为了监听全局键盘事件，Bongo Cat 需要辅助功能权限。\n\n请在系统设置中授予权限。',
        detail: process.platform === 'darwin' 
            ? '请前往：系统偏好设置 > 安全性与隐私 > 隐私 > 辅助功能'
            : '请确保以管理员权限运行此程序。',
        buttons: ['我知道了']
    });
});

app.whenReady().then(() => {
    createWindow();
    startGlobalHooks();
    
    // macOS特殊处理
    app.on('activate', () => {
        if (BrowserWindow.getAllWindows().length === 0) {
            createWindow();
        }
    });
});

app.on('window-all-closed', () => {
    if (process.platform !== 'darwin') {
        try { uiohook && uiohook.stop(); } catch (_) {}
        app.quit();
    }
});

// 防止多开
const gotTheLock = app.requestSingleInstanceLock();
if (!gotTheLock) {
    app.quit();
} else {
    app.on('second-instance', () => {
        if (mainWindow) {
            if (!mainWindow.isVisible()) mainWindow.show();
            if (mainWindow.isMinimized()) mainWindow.restore();
            mainWindow.focus();
        }
    });
}