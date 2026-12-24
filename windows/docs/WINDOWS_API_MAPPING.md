# From macOS to Windows

What the [Mac version](REFERENCE_ANALYSIS.md) asks macOS for, what this one asks Windows for, and what Windows does not offer. Every interface in these tables is documented by Microsoft, except one that says so, and none needs administrator rights. The needs in parentheses only exist in this version.

## The window

| Need | macOS | Windows | Where |
| --- | --- | --- | --- |
| Float without taking the focus | `NSPanel` with `.nonactivatingPanel` | `WS_EX_NOACTIVATE`, and `SWP_NOACTIVATE` in every `SetWindowPos` | `WindowManager` |
| Stay out of the list of windows | `.ignoresCycle` | `WS_EX_TOOLWINDOW` | `WindowManager` |
| Stay above the others | `NSWindow.Level.statusBar` | `HWND_TOPMOST` | `WindowManager` |
| Transparent surroundings | `isOpaque = false` | A layered window (`AllowsTransparency` in WPF). Windows sends clicks on transparent pixels to whatever is behind | `IslandWindow` |
| A shadow that does not catch clicks | Not needed | A second window with `WS_EX_TRANSPARENT` | `ShadowWindow` |
| Keyboard, only when asked | `canBecomeKey` | `WS_EX_NOACTIVATE` is removed while the panel is open, and then the previous window gets the focus back. If it can no longer be used (it closed, or is hidden, minimized or disabled), the application in front gets it | `WindowManager.SetKeyboardAccess` |
| Pointer enters and leaves | `NSTrackingArea` | Mouse events of WPF, and `Mouse.Synchronize` when the island changes under a pointer that does not move | `IslandStage` |
| Position | Notch in `NSScreen.safeAreaInsets` | `EnumDisplayMonitors`, `GetMonitorInfo` (work area), `GetDpiForMonitor`, `QueryDisplayConfig` (a stable id and the name of the model) | `DisplayService` |
| (Be larger than the desktop) | | Very large text on a small screen needs it. Windows limits a window to the size of the desktop, unless it asks for more when it gets `WM_GETMINMAXINFO`. The property `NonRudeHWND` says that it is not in full screen, even if it covers the monitor | `WindowManager.OnOverlayMessage` |
| Screens change | `didChangeScreenParametersNotification` | `WM_DISPLAYCHANGE`, `WM_DPICHANGED`, `WM_SETTINGCHANGE` | `DisplayService` |
| All desktops | `.canJoinAllSpaces` | Virtual desktops do not manage tool windows, so they are visible in all of them | `WindowManager` |

## The system

| Need | macOS | Windows | Where |
| --- | --- | --- | --- |
| Volume | `AudioObjectAddPropertyListenerBlock` | `IAudioEndpointVolumeCallback`, `IMMNotificationClient` | `AudioService` |
| Battery | `IOPSNotificationCreateRunLoopSource` | `RegisterPowerSettingNotification`, `GetSystemPowerStatus` | `PowerService` |
| (Media) | | `GlobalSystemMediaTransportControlsSessionManager` | `MediaService` |
| (Bluetooth) | | `DeviceWatcher` over connected devices, and the GATT battery service, which is read again when the card is opened | `BluetoothService` |
| (Network) | | `NetworkInformation.NetworkStatusChanged` | `NetworkService` |
| (Performance) | | `GetSystemTimes`, `GlobalMemoryStatusEx`, and PDH counters for GPU, disk and network | `PerformanceService` |
| Sleep | `NSWorkspace.didWakeNotification` | `WM_POWERBROADCAST` | `SessionService` |
| Display off | `screensDidSleepNotification` | `GUID_CONSOLE_DISPLAY_STATE` | `SessionService` |
| Lock | Occlusion of the window | `WTSRegisterSessionNotification` | `SessionService` |
| Full screen | `.fullScreenNone` | There is no equivalent: `SetWinEventHook` out of context follows the active window, and its bounds are compared with those of the monitor. `SHQueryUserNotificationState` covers exclusive games and presentations | `FullscreenDetector` |
| Start with the session | `SMAppService` | The `Run` key of the current user. Task Manager writes in `Explorer\StartupApproved` what it has turned off. That format is not documented: PetNotch only reads whether it is off, and removes the value when the user turns the option on again | `StartupService` |
| Menu bar icon | `NSStatusItem` | `Shell_NotifyIcon`, added again when Explorer sends `TaskbarCreated`, and tried again when Explorer is too busy to answer. An icon that the user hides comes back for ten seconds with each message, because messages belong to an icon | `TrayIcon` |
| (Shortcuts) | | `RegisterHotKey`. It fails when another application has the combination, and that is how conflicts are found | `HotkeyService` |
| Reduce motion | `accessibilityDisplayShouldReduceMotion` | `UISettings.AnimationsEnabled` | `VisualPreferencesSource` |
| (Contrast themes) | | `SPI_GETHIGHCONTRAST`, and their colors with `GetSysColor` | `VisualPreferencesSource` |
| (Dark mode, accent, transparency, text size) | | `UISettings` | `VisualPreferencesSource` |
| One copy at a time | Launch Services | A mutex of the session, and a named pipe only for the current user | `SingleInstance` |

## Drawing

Core Animation moves layers in another process while the application sleeps. WPF has no such thing for transparent windows: they are composed by the application and handed to Windows as a bitmap. Two decisions come from this:

- **The window has a fixed size.** The island changes shape inside it, so growing it neither moves a window nor asks for a new surface.
- **There is one clock, and it stops.** `FrameAnimationService` listens to `CompositionTarget.Rendering` only while something moves. WPF raises it with the frames of the monitor, and not at regular moments, so `FramePacer` chooses which ones to draw to stay close to the limit of the user. The shadow is a dozen thin layers instead of a blur, which would have to be calculated again in every frame.

WinUI 3 and Windows.UI.Composition do animate outside the application, but they need the Windows App SDK beside the program, and their transparent, unfocusable windows need as much Win32 as WPF. The measurements in [PERFORMANCE.md](PERFORMANCE.md) did not justify it.

## What Windows does not offer

| Wanted | Situation |
| --- | --- |
| Battery of classic Bluetooth headphones | Windows Settings shows it, but only through an undocumented property. PetNotch shows the battery of Bluetooth LE devices with the standard service |
| Notifications of other applications | `UserNotificationListener` is documented, but needs an application with package identity and a permission of the user. PetNotch does not read them |
| Calls | There is no documented event for the calls of other applications |
| Players that do not use the media controls of Windows | They cannot be seen |
| Position over the lock screen | Not allowed, and not wanted: the island hides when the session is locked |
