# WILD FRAME: Game Launch Guide

This guide takes you from **downloading the project from GitHub** to **playing WILD FRAME on your PC**. It is written mainly for **Windows 10/11**, with notes for Linux and macOS.

## ⭐ Easiest way: download the ready-to-play release (no Godot needed)

1. Open **https://github.com/lord007bit/Wild-Frame-02/releases** and click the latest release (e.g. **v0.11.0**).
2. Under **Assets**, download:
   - **Windows:** `WildFrame-v0.11.0-windows-x86_64.zip`
   - **Linux:** `WildFrame-v0.11.0-linux-x86_64.tar.gz`
3. **Windows:**
   1. Right-click the zip, choose **Extract All…**, and extract to e.g. `C:\Games\WildFrame`.
   2. Double-click **`WildFrame.exe`**.
      - If SmartScreen appears, click **More info → Run anyway**. The exe is unsigned, which is normal for indie builds.
   3. Keep every file from the zip together in the same folder: `WildFrame.exe`, `WildFrame.console.exe`, `WildFrame.pck`, the two `.dll` files and `WildFrame (Safe Mode).cmd`.
   4. **Older or integrated graphics (for example AMD Vega or Intel UHD):** if the Vulkan driver fails, the game switches itself to the OpenGL renderer and restarts once. You can also double-click **`WildFrame (Safe Mode).cmd`**, or pick Settings › Graphics › Renderer › *Safe (OpenGL)*. Logs for bug reports are in `%APPDATA%\Godot\app_userdata\WILD FRAME\logs\` (`wildframe_trace.log` and `godot.log`).
4. **Linux:** extract it, then run `chmod +x WildFrame.x86_64 && ./WildFrame.x86_64`.
5. The game opens on the splash and title screens (press any key), then the **main menu** (**W / S** or the arrow keys to select, **Enter** to open, **Esc** to go back):
   - **Continue**: resumes your most recent journal (autosave, quicksave or a named journal). The note under it shows where you were and how long ago.
   - **Explore reserve**: start a new expedition (dawn at the ranger camp with the starter kit), or open or delete any saved field journal. Delete asks you to confirm.
   - **Photography**: your rank, credits and every photo assignment, with the ones you've completed ticked off.
   - **Field guide**: all 18 species, which ones you've logged, your best stars and how many photos you have of each.
   - **Photo album**: your newest prints from the gallery.
   - **Equipment**: every camera body, lens and piece of field gear, what you own and what it costs (buy gear in the field guide's Gear tab, **J**).
   - **Controls**: a field card of every key, in tabs (← / → or Q / E to switch).
   - **Settings**: 28 options in five tabs (Audio, Display, Graphics, Camera & controls, Accessibility). Changes apply immediately and are remembered.
   - **Exit**: leave the game.
6. In the reserve, click in the window to capture the mouse. **Esc** opens the pause menu. The controls are listed further down this guide.

Optional: check your download against `SHA256SUMS.txt` (also on the release page).

That's it. **Everything below is only needed if you want to run the game from the source project** in the Godot editor: to tinker, mod, or build your own `.exe`.

---

## Playing from the source project

The repository itself is a **Godot project**, not a ready-made `.exe`. From the source you have three ways to play:

| Way | What it is | Effort | Best for |
| :--- | :--- | :--- | :--- |
| **A. Play inside the Godot editor** | Open the project in Godot and press ▶ Play | Easiest | Playing and testing right now |
| **B. Launch from a shortcut/command line** | Run Godot with the project path; the game window opens with no editor | Easy (after doing A once) | Quick launches |
| **C. Export a standalone `.exe`** | Build `WildFrame.exe` that runs without Godot | Medium (one-time ~1.3 GB template download) | A "real game" build, sharing with friends |

Every way needs **Part 1 → Part 5** below. Do those once, then pick A, B or C.

> ✅ **Good news:** the Windows, macOS and Linux files for the game's two native addons (Terrain3D + LimboAI) are **already included in the repo**. You only need to **download the repo → unzip → install Godot 4.7.2 → open → play**. Godot itself can't be stored in the repo (its `.exe` is larger than GitHub's 100 MB file limit), so you download it once from the official site (Part 3).

---

## Part 0: Check your PC

| Item | Minimum | Recommended |
| :--- | :--- | :--- |
| OS | Windows 10 64-bit | Windows 11 64-bit |
| GPU | Vulkan-capable (GTX 1050 / RX 560 / Intel Iris Xe) | GTX 1660 / RTX 2060 / RX 6600 or better |
| RAM | 8 GB | 16 GB |
| Free disk space | **~8 GB** (shallow download) | ~12 GB (full history + exports) |
| Internet | To download ~3–6 GB (source) or a single zip (release) | |

> The game uses Godot's **Forward+** renderer (Vulkan, or Direct3D 12 on Windows), a 4 × 4 km terrain, 18 animated species and photoreal trees. **Update your graphics driver first** (NVIDIA GeForce Experience / AMD Adrenalin / Intel Arc Control). Old drivers are the #1 cause of crashes and black screens.

---

## Part 1: Which version to download

Stage 7 (PR #10: photoreal trees, 18 species, safari cruiser) is **merged into `main`**, so just download **`main`**, the default branch.

> Stage 8 (front-end menus, the drivable jeep, rare encounters and secrets) arrives in `main` with the **Stage 8 pull request**. If it isn't merged yet when you read this, download the branch `arena/77fe31a4-wild-frame-02` instead. The commands below show how.

---

## Part 2: Download the project from GitHub

The repository is large: about **3 GB of files**, plus about **2.9 GB of Git history** if you download everything. Choose **one** of these methods.

> ⚠️ **Windows path-length tip:** Some asset files have very long names. Put the project in a **short folder path**, e.g. `C:\Games\WildFrame`. Do **not** use `C:\Users\YourName\Documents\Projects\...`, which is too deep and makes some files fail to extract or clone.

### Method 2A: Git command line (recommended: fastest and smallest)

1. Install **Git for Windows**: https://git-scm.com/download/win. Accept the defaults.
2. Open **Git Bash** or **PowerShell** and run:

```bash
# Allow long file paths on Windows (one-time)
git config --global core.longpaths true

# Make a short folder and go there
mkdir C:/Games
cd C:/Games

# Shallow clone = only the latest version, skips the 2.9 GB history
git clone --depth 1 https://github.com/lord007bit/Wild-Frame-02.git WildFrame
```

If the Stage 8 pull request is **not merged yet**, clone the branch instead:

```bash
git clone --depth 1 --branch arena/77fe31a4-wild-frame-02 https://github.com/lord007bit/Wild-Frame-02.git WildFrame
```

3. Wait until the download finishes. You now have `C:\Games\WildFrame` with `project.godot` inside.

To get future updates later:

```bash
cd C:/Games/WildFrame
git pull
```

### Method 2B: GitHub Desktop (no commands)

1. Install **GitHub Desktop**: https://desktop.github.com and sign in.
2. **File → Clone repository → URL**, then paste `https://github.com/lord007bit/Wild-Frame-02`.
3. **Local path:** `C:\Games\WildFrame`, then click **Clone**. This downloads the full history, about 6 GB in total.
4. Only if the Stage 8 pull request isn't merged yet: click **Current branch** at the top and choose `arena/77fe31a4-wild-frame-02`.

### Method 2C: Download ZIP (simplest, but slow and no easy updates)

1. Open https://github.com/lord007bit/Wild-Frame-02
2. Only if the Stage 8 pull request isn't merged yet: use the branch dropdown (shows `main`) and select `arena/77fe31a4-wild-frame-02`.
3. Click the green **Code** button, then **Download ZIP**. It is about 3 GB and can take a while.
4. Right-click the ZIP, choose **Extract All…**, and extract to `C:\Games\`.
5. Rename the extracted folder (e.g. `Wild-Frame-02-main`) to `WildFrame`. Make sure `C:\Games\WildFrame\project.godot` exists, not `C:\Games\WildFrame\Wild-Frame-02-main\project.godot`.

> If Windows' built-in extractor complains about long paths, use **7-Zip** (https://7-zip.org) instead.

---

## Part 3: Install Godot 4.7.2 (the exact version)

The project is pinned to **Godot `4.7.2-stable`**, the **standard** build, not ".NET/Mono".

1. Go to the official release page: https://github.com/godotengine/godot/releases/tag/4.7.2-stable
   (or https://godotengine.org/download/archive/ and pick **4.7.2-stable**).
2. Download the file for your system:

| Your PC | File to download |
| :--- | :--- |
| Windows 64-bit (almost everyone) | `Godot_v4.7.2-stable_win64.exe.zip` |
| Windows on ARM | `Godot_v4.7.2-stable_windows_arm64.exe.zip` |
| Linux 64-bit | `Godot_v4.7.2-stable_linux.x86_64.zip` |
| macOS | `Godot_v4.7.2-stable_macos.universal.zip` |

3. Extract it to e.g. `C:\Games\Godot\`. Godot needs **no installer**; the `.exe` *is* the program.
   - You'll get `Godot_v4.7.2-stable_win64.exe` and `Godot_v4.7.2-stable_win64_console.exe`. The console version also shows a log window, which is useful for troubleshooting.

> ❌ Don't open the project with Godot 4.6 or older (it won't load properly) or with a newer version like 4.8 (it will offer to "upgrade" the project files). Use exactly **4.7.2**.

---

## Part 4: Addon files (already included: just double-check)

The game uses two native addons:
- **Terrain3D v1.1.0**: the 4 × 4 km terrain and all trees and rocks
- **LimboAI v1.8.1**: the animal behaviour AI

Their library files for **Windows, macOS and Linux** are **already in the repo**. They were copied unmodified from the official GitHub releases; see `addons/VENDORED_BINARIES.md` for the exact sources and SHA-256 checksums. **You don't need to download anything here.**

Quick check: these files should exist in your downloaded project.

**`WildFrame\addons\terrain_3d\bin\`**

| File | Used for |
| :--- | :--- |
| `libterrain.windows.debug.x86_64.dll` | Windows: playing in the Godot editor (Ways A/B) |
| `libterrain.windows.release.x86_64.dll` | Windows: exported `WildFrame.exe` (Way C) |
| `libterrain.linux.debug.x86_64.so` / `libterrain.linux.release.x86_64.so` | Linux editor / export |
| `libterrain.macos.debug.framework` / `libterrain.macos.release.framework` | macOS editor / export |

**`WildFrame\addons\limboai\bin\`**

| File | Used for |
| :--- | :--- |
| `liblimboai.windows.editor.x86_64.dll` | Windows: playing in the Godot editor (Ways A/B) |
| `liblimboai.windows.template_release.x86_64.dll` | Windows: exported `WildFrame.exe` (Way C) |
| `liblimboai.linux.editor.x86_64.so` / `liblimboai.linux.template_release.x86_64.so` | Linux editor / export |
| `liblimboai.macos.editor.framework` / `liblimboai.macos.template_release.framework` | macOS editor / export |

### If a file is ever missing (manual fallback)

This only applies if you somehow got an older copy without these files:
1. **Terrain3D:** download `Terrain3D_v1.1.0-stable.zip` from https://github.com/TokisanGames/Terrain3D/releases/tag/v1.1.0-stable, extract it, and copy every file from its `addons/terrain_3d/bin/` folder into **`WildFrame/addons/terrain_3d/bin/`**.
2. **LimboAI:** download `limboai+v1.8.1.gdextension-4.6.zip` from https://github.com/limbonaut/limboai/releases/tag/v1.8.1, extract it, and copy every file from its `addons/limboai/bin/` folder into **`WildFrame/addons/limboai/bin/`**.
   - Use the gdextension zip, *not* the large "godot-4.7.2.editor" downloads. "4.6" means "4.6 and newer".
3. Choose **Replace** if Windows asks, then restart Godot.

---

## Part 5: Open the project for the first time (one-time import)

1. Double-click `Godot_v4.7.2-stable_win64.exe`. The **Project Manager** window opens.
2. Click **Import**, then browse to `C:\Games\WildFrame\project.godot`, then click **Open**, then **Import** (or **Import & Edit**).
3. **Wait.** On the first open Godot imports every model, texture and sound into a hidden `.godot` cache folder.
   - This can take **5–20 minutes** depending on your CPU and disk; an SSD helps a lot.
   - The progress bar may seem stuck on large files (wildlife models, HDRI skies). That's normal; don't close it.
   - This only happens once. Later opens take seconds.
4. When the editor finishes loading, look at the **Output** panel at the bottom. There should be **no red errors** about `Terrain3D`, `LimboAI`, `.dll` or `.gdextension`. If there are, check the file list in Part 4 and restart Godot.
5. Optional: **Project → Reload Current Project** once after the first import, so everything loads cleanly.

---

## Way A: Play inside the Godot editor (easiest from source)

1. With the project open, press **F5**, or click the **▶ Run Project** button at the top-right.
2. The main scene `res://core/bootstrap/frontend_main.tscn` starts: splash, title, then the main menu. Choose **Continue**, or **Explore reserve** → **Begin a new expedition**. The loading screen holds until the reserve is ready. The first launch takes a little longer because shaders compile.
   - To skip the menus while tinkering, open `res://core/bootstrap/stage8_content_main.tscn` and press **F6** (Run Current Scene). That starts the reserve directly.
3. **Click inside the game window** to capture the mouse. Now you can look around.
4. Press **Esc** for the pause menu (resume, write a journal, settings, return to the menu, quit). Close the game window (or press **F8** in the editor) to stop.

> Note: in the editor, F5 starts the game. *Inside* the running game, F5 is quicksave. Different windows, no conflict.

Running from the editor uses the **debug** build, which is slightly slower than an exported game (Way C).

---

## Way B: Launch the game directly (no editor window)

After the import in Part 5 has run once, you can start the game straight from a command. Open **PowerShell** and run:

```powershell
cd C:\Games\WildFrame
C:\Games\Godot\Godot_v4.7.2-stable_win64.exe --path .
```

The game opens directly; the editor does not appear.

Useful extra options:

```powershell
# Fullscreen
C:\Games\Godot\Godot_v4.7.2-stable_win64.exe --path . --fullscreen

# Use Direct3D 12 instead of Vulkan (try this if you get a black screen or Vulkan error)
C:\Games\Godot\Godot_v4.7.2-stable_win64.exe --path . --rendering-driver d3d12

# Specific window size
C:\Games\Godot\Godot_v4.7.2-stable_win64.exe --path . --resolution 1600x900
```

### Make a desktop shortcut (double-click to play)

1. Right-click the desktop, then **New → Shortcut**.
2. Location:
   `"C:\Games\Godot\Godot_v4.7.2-stable_win64.exe" --path "C:\Games\WildFrame"`
3. Name it **WILD FRAME**, then click **Finish**.
4. Optional: right-click the shortcut, then **Properties → Change Icon**, and pick any `.ico` file.

---

## Way C: Export a standalone `WildFrame.exe`

This builds a normal game folder that runs **without Godot installed**, which is ideal for sharing. The project already has **Windows Desktop** and **Linux** export presets.

1. **Install export templates (one-time, ~1.3 GB):**
   In the Godot editor, go to **Editor → Manage Export Templates… → Download and Install**. Wait until it shows "installed".
   - Alternative: download `Godot_v4.7.2-stable_export_templates.tpz` from the 4.7.2 release page, then use **Manage Export Templates → Install from File**.
2. The release DLLs (`*.release.*` / `*.template_release.*`) are already in the `bin` folders (Part 4). Godot copies them next to the exported `.exe` automatically.
3. Go to **Project → Export…**
4. Select the **Windows Desktop** preset (already configured: x86_64, output `export/windows/WildFrame.exe`).
5. Click **Export Project…**
   - Choose the folder `C:\Games\WildFrame\export\windows\`, with file name `WildFrame.exe`.
   - **Uncheck "Export With Debug"** to get the faster release build.
   - Click **Save**. Exporting takes a few minutes.
6. Open `C:\Games\WildFrame\export\windows\`. You'll see:
   - `WildFrame.exe`, the game
   - `WildFrame.pck`, all game data (large)
   - `libterrain.windows.release.x86_64.dll` and `liblimboai.windows.template_release.x86_64.dll`
7. **Double-click `WildFrame.exe` to play.**
   - Keep all these files **together in the same folder**. To share the game, zip the whole folder.
   - Windows SmartScreen may say "Windows protected your PC" because the exe is unsigned. Click **More info → Run anyway**.

**Linux export:** choose the **Linux** preset instead. The output is `export/linux/WildFrame.x86_64`; run `chmod +x WildFrame.x86_64` and then `./WildFrame.x86_64`.

---

## Linux and macOS quick notes

**Linux (Ubuntu, Fedora, etc.)**

```bash
git config --global core.longpaths true   # harmless on Linux
git clone --depth 1 https://github.com/lord007bit/Wild-Frame-02.git ~/Games/WildFrame
cd ~/Games/WildFrame
# Godot: download Godot_v4.7.2-stable_linux.x86_64.zip, unzip, then:
chmod +x ~/Games/Godot/Godot_v4.7.2-stable_linux.x86_64
~/Games/Godot/Godot_v4.7.2-stable_linux.x86_64 --path . --editor   # first time: imports assets; press F5 to play
~/Games/Godot/Godot_v4.7.2-stable_linux.x86_64 --path .            # later: launch the game directly
```

The repo also includes `./scripts/ensure_godot.sh` (fetches the pinned Godot) and `./scripts/run_tests.sh` (runs the full automated test suite). These are optional.

**macOS**
- Download `Godot_v4.7.2-stable_macos.universal.zip`, unzip, and move `Godot.app` to Applications.
- The first time, right-click `Godot.app` and choose **Open** (Gatekeeper warning).
- The macOS addon `.framework` files are already included (Part 4).
- Import the project (Part 5), then press **⌘B** or the ▶ button to play.
- If macOS blocks the addon frameworks, allow them in **System Settings → Privacy & Security**.

---

## Controls

The same list is in the game: **Controls** on the main menu or in the **Esc** pause menu.

### Moving around

| Action | Key |
| :--- | :--- |
| Move | **W A S D** |
| Look | **Mouse** (click the game window first to capture the mouse) |
| Sprint | **Left Shift** |
| Crouch | **C** |
| Careful / silent step | **Left Alt** |
| Jump / mantle | **Space** |
| Lean left / right | **Q** / **Z** |
| Interact (signs, stations, clues, doors, seats, pickups, jeep, telescopes) | **E** |
| Pause menu (also releases the mouse) / recapture mouse | **Esc** / click |

### Driving the Safari Cruiser

| Action | Key |
| :--- | :--- |
| Take the wheel | **E** at the jeep's **driver door** (left side) |
| Throttle / brake & reverse | **W** / **S** |
| Steer | **A** / **D** |
| Handbrake | **Space** |
| Camera view: cabin, chase, trackside | **C** |
| Step out (when slowed below ~5 km/h; you step out on the other side or behind when the driver door is blocked) | **E** |
| Fast travel to the next discovered landmark | **E** at the **route board** (right side) |

The jeep stops at the reserve fence, deep water (over ~45 cm), very steep slopes and solid obstacles, and the HUD tells you why. Its engine can be heard by wildlife: the faster you drive, the further it carries. Your speed shows at the bottom of the screen.

### Camera and optics

| Action | Key |
| :--- | :--- |
| Raise camera (viewfinder) | **Right Mouse** |
| Take photo (shutter) | **Left Mouse** (while camera is raised) |
| Zoom (focal length) | **Mouse Wheel** (camera raised) |
| Manual focus distance | **Shift + Mouse Wheel** (or wheel in MF mode) |
| Autofocus | **F** |
| Cycle AF mode (AF-S / AF-C / MF) | **X** |
| Burst mode on/off | **V** |
| Histogram on/off | **H** |
| Switch lens | **L** |
| Hold breath (steady shot) | **Left Ctrl** |
| Binoculars | **B** |
| Plant the tripod and mount the camera / pack it up | **T** (move or **E** steps off; **E** on it remounts) |
| Shutter speed slower / faster | **[** / **]** (camera raised) |
| Aperture wider / narrower | **;** / **'** (camera raised) |
| ISO down / up | **,** / **.** (camera raised) |
| Exposure compensation − / + | **-** / **=** (camera raised) |
| Cycle white balance | **N** (camera raised) |

### Fieldcraft, menus and saving

| Action | Key |
| :--- | :--- |
| GPS map | **M** |
| Photo gallery | **G** |
| Field Guide (species, assignments, gear and log) | **J** |
| Pitch pop-up blind ahead of you / pack it (when near) | **P** |
| Sit in the pop-up blind, on a bench or at a viewing port / stand up | **E** |
| Flashlight on / off | **R** |
| Use wildlife call | **K** (a hand whistle when no call is equipped) |
| Quicksave / Quickload | **F5** / **F9** |
| Rest 3 in-game hours | **F6** |
| Cycle weather | **F7** |

---

## Your first 10 minutes (quick tips)

1. You start at the **Central Ranger Camp**. The **Safari Cruiser jeep** is parked beside the camp.
2. Press **J** to open the **Field Guide**, then the **Assignments** tab to see photo contracts that earn credits and reputation.
3. Walk out slowly (**Alt** or **C**). Animals hear footsteps, see movement and smell you downwind.
4. Look for **tracks on the ground** and press **E** on them to learn which species passed and in which direction.
5. Raise the camera (**Right Mouse**), autofocus (**F**), hold your breath (**Ctrl**), and shoot (**Left Mouse**). Check your score and tips in the gallery (**G**).
6. **Drive yourself:** press **E** at the jeep's **driver door**, drive with **W A S D** (Space is the handbrake), and press **E** to step out when stopped. Or discover a second landmark (watch the map **M**) and press **E** at the **route board** on the other side to fast-travel. An en-route card shows the trip, which costs in-game time, and the engine startles nearby animals.
7. Press **E** at the jeep's **rear step** to climb onto the **spotting deck**. Animals ignore you while you stand there, so it works as a mobile hide.
8. On towers and the eagle cliff, press **E** on the **spotting telescope** to look through its eyepiece (mouse wheel zooms 4–24×, **E** steps back). Every species within 320 m is logged.
9. Some meetings only happen in particular light and weather: a monarch stag at dawn, a lynx at twilight, an owl on a clear night. Others are places: **seven secret sites** hide off the trails, and your journal notes when you are close. Both pay bonuses.
10. Press **F5** to quicksave. The game also autosaves every 5 minutes and whenever you return to the menu. **Esc → Write journal** saves to one of three named journals.

**Where saves and photos are stored**
- **Windows:** `%APPDATA%\Godot\app_userdata\WILD FRAME\` (`saves\` and `gallery\`)
- **Linux:** `~/.local/share/godot/app_userdata/WILD FRAME/`
- **macOS:** `~/Library/Application Support/Godot/app_userdata/WILD FRAME/`

---

## Troubleshooting

| Problem | Fix |
| :--- | :--- |
| `Can't open dynamic library ... .dll`, `Could not find type "Terrain3D"`, `BTPlayer`/`LimboHSM` not found, or the terrain is missing | An addon file is missing (old download?). Check the list in Part 4; use the manual fallback there if needed. Files must be directly inside `addons\terrain_3d\bin\` and `addons\limboai\bin\`. Restart Godot. |
| Clone fails with "Filename too long" | Run `git config --global core.longpaths true`, delete the partial folder, and clone again into a short path like `C:\Games\WildFrame`. |
| ZIP extraction errors | Use 7-Zip and extract to `C:\Games\`. |
| Import seems stuck for minutes | Normal on the first open (large models and HDRIs). Wait up to ~20 min. Don't close Godot. |
| Black screen, crash on start, or "Vulkan not supported" | Update your GPU driver. Then try `--rendering-driver d3d12` (Way B). On laptops, force the **dedicated GPU** (NVIDIA Control Panel / Windows Graphics settings → High performance for `Godot...exe`). |
| Mouse doesn't move the view | Click inside the game window. Esc opens the pause menu and releases the mouse; Resume (or Esc again) recaptures it. |
| Want to change settings outside the game | Settings live in `settings.cfg` next to your saves (see below). Delete it to restore defaults. |
| Low FPS | Close other apps, use a smaller window (`--resolution 1280x720`), plug in your laptop charger, and use an exported release build (Way C), which is faster than the editor. |
| Project opens with "upgrade project" warning | You're using a different Godot version. Cancel and use **4.7.2-stable**. |
| Exported `.exe` closes immediately | The `.pck` or the two DLLs aren't next to the `.exe`. Keep the whole export folder together, or re-export. |
| Want to see logs | Run `Godot_v4.7.2-stable_win64_console.exe --path C:\Games\WildFrame` to see errors in the console window. |
| Want a clean re-import | Close Godot, delete the hidden `C:\Games\WildFrame\.godot\` folder, and reopen. The import runs again. |

---

## Summary checklist

- [ ] **Just want to play?** Download the release zip → extract → `WildFrame.exe`. Done! (The steps below are for the source project.)
- [ ] Downloaded `main` (or branch `arena/77fe31a4-wild-frame-02` if the Stage 8 pull request isn't merged yet)
- [ ] Project in a short path, e.g. `C:\Games\WildFrame`
- [ ] Godot **4.7.2-stable** (standard, not .NET) downloaded and extracted
- [ ] Addon files present in `addons/terrain_3d/bin/` and `addons/limboai/bin/` (already included; just check)
- [ ] Project imported once in Godot (wait for the import to finish)
- [ ] Play: **F5 in the editor** (Way A), **shortcut / `--path`** (Way B), or **exported `WildFrame.exe`** (Way C)

Enjoy the reserve. 📷🦌
