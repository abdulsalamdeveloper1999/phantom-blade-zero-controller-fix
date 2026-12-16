# Phantom Blade Zero PC controller fix (PS5 DualSense / PS4 DualShock 4)

Controls fix for **Phantom Blade Zero on PC** when a PS5 or PS4 controller is not working properly. It covers these problems when the controller is connected through [DS4Windows](https://github.com/schmaldeo/DS4Windows):

- **Touchpad does not open the map.** Pressing the touchpad does nothing, and the button prompt flickers between `M` and the touchpad icon.
- **Controller not working in menus or dialogue.** Menus and dialogue choices stop responding to the controller, so you have to pick with the mouse.
- **Button prompts keep switching** between keyboard/mouse icons and PlayStation icons.
- **Double input**: one press moves two steps in a menu.

This is a settings fix for DS4Windows and HidHide. It does not change any game files, so it works with any PC copy and any version of the game and will not be undone by a game update.

If you play through Steam with Steam Input handling the controller and DS4Windows is not running, this is not your problem and you don't need it.

## Why it happens

1. **DS4Windows treats the touchpad as a mouse by default.** Sliding a finger on it moves the Windows cursor, and pressing it sends a left or right mouse click instead of a touchpad press. The game sees mouse input, switches to keyboard-and-mouse mode, then sees the controller again and switches back. That is the flicker, and the touchpad press never reaches the game.
2. **The game sees two controllers.** DS4Windows creates a virtual controller, but the real one is still visible to the game, so every press arrives twice. Menus skip or stop reacting.

## Quick fix (script)

1. Connect the controller and have DS4Windows running.
2. Optional but recommended: install [HidHide](https://github.com/nefarius/HidHide/releases) and reboot. Without it the script only fixes the touchpad.
3. Download this repo (Code > Download ZIP) and unzip it.
4. Close the game.
5. Right-click `Apply-Fix.ps1` > **Run with PowerShell**, or from a PowerShell window:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\Apply-Fix.ps1
   ```

   To see what it would do without changing anything, add `-WhatIf`.

The script:

- sets **Touchpad output mode** to `Passthru` in your DS4Windows profiles,
- binds the four touchpad press zones to **Touchpad Click** (zones you already bound yourself are left alone),
- if HidHide is installed, hides the connected Sony controllers from games, lets DS4Windows still see them, and turns hiding on,
- restarts DS4Windows. This matters: DS4Windows does not re-read an edited profile while it is running, and re-selecting the profile is not enough.

Each profile it changes is backed up next to it as `<name>.xml.bak-before-touchpad-fix`.

Options: `-ProfileName Default` (only that profile), `-SkipHidHide`, `-NoRestart`, `-DS4WindowsExe "C:\path\DS4Windows.exe"`, `-ProfilesDir "C:\path\Profiles"`.

If the HidHide step reports an access error, run PowerShell as administrator and run the script again.

## Manual fix

In DS4Windows, edit the profile you use:

1. **Touchpad** tab: set **Output Mode** to **Passthru**.
2. **Controls** tab: for each touchpad zone (Left Touch, Right Touch, Upper Touch, Multitouch), assign **Touchpad Click**.
3. Save, then **exit DS4Windows completely** (tray icon > Exit) and start it again.

In the HidHide Configuration Client:

1. **Applications** tab: add `DS4Windows.exe`.
2. **Devices** tab: tick your real controller (not the virtual one DS4Windows creates) and tick **Enable device hiding**.
3. Restart DS4Windows.

## Undo

- Profiles: delete the changed `.xml` and rename its `.bak-before-touchpad-fix` copy back, then restart DS4Windows.
- HidHide: untick **Enable device hiding** in the HidHide client, or run `HidHideCLI.exe --cloak-off`.

Note: while hiding is on, the real controller is invisible to every game unless DS4Windows is running. If a game says "no controller", start DS4Windows.

## FAQ

**My PS5 controller is not detected at all in Phantom Blade Zero.**
Start DS4Windows and check the controller shows as connected there. If you use HidHide with hiding turned on, the game can only see the controller while DS4Windows is running.

**Does this work with a PS4 controller (DualShock 4)?**
Yes. The script hides any connected Sony controller and the profile change is the same.

**Does this work over Bluetooth and USB?**
Yes, both. Connect the controller the way you normally play before running the script, so it can find and hide it.

**The touchpad still does not open the map after the fix.**
DS4Windows was probably not fully restarted. Exit it from the tray icon and start it again. Also check the profile shown next to your controller in DS4Windows is one that was patched.

**Do I need to reinstall or patch the game?**
No. Nothing in the game folder is touched.

**Xbox controller?**
Not affected. This is only about PlayStation controllers used through DS4Windows.

## Tested with

- DS4Windows 3.3.3, virtual controller type DS4
- HidHide
- DualSense (PS5) over Bluetooth
- Windows 11

The fix was confirmed by reading the virtual controller's raw reports: before, a touchpad press produced a mouse click and no touchpad-click bit; after, it produces the touchpad-click bit and no mouse click, and the map opens.

## Not affiliated

This is a community fix. It is not affiliated with or endorsed by S-GAME, DS4Windows or Nefarius.
