# WILD FRAME: Game Launch Guide

This guide takes you from **downloading the project from GitHub** to **playing WILD FRAME on your PC**. It is written mainly for **Windows 10/11**, with notes for Linux and macOS.

WILD FRAME is a **Godot project**, not a ready-made `.exe`. You have three ways to play:

| Way | What it is | Effort | Best for |
| :--- | :--- | :--- | :--- |
| **A. Play inside the Godot editor** | Open the project in Godot and press ▶ Play | Easiest | Playing and testing right now |
| **B. Launch from a shortcut/command line** | Run Godot with the project path; the game window opens with no editor | Easy (after doing A once) | Quick launches |
| **C. Export a standalone `.exe`** | Build `WildFrame.exe` that runs without Godot | Medium (one-time ~1.3 GB template download) | A "real game" build, sharing with friends |

Every way needs **Part 1 → Part 4** below. Do those once, then pick A, B or C.

---

## Part 0: Check your PC

| Item | Minimum | Recommended |
| :--- | :--- | :--- |
| OS | Windows 10 64-bit | Windows 11 64-bit |
| GPU | Vulkan-capable (GTX 1050 / RX 560 / Intel Iris Xe) | GTX 1660 / RTX 2060 / RX 6600 or better |
| RAM | 8 GB | 16 GB |
| Free disk space | **~8 GB** (shallow download) | ~12 GB (full history + exports) |
| Internet | To download ~3–6 GB | |

> The game uses Godot's **Forward+** renderer (Vulkan, or Direct3D 12 on Windows), a 4 × 4 km terrain, 18 animated species and photoreal trees. **Update your graphics driver first** (NVIDIA GeForce Experience / AMD Adrenalin / Intel Arc Control). Old drivers are the #1 cause of crashes and black screens.

---

## Part 1: Make sure the latest version is on GitHub (Stage 7)

Stage 7 (the photoreal trees, 18 species and safari cruiser) is currently in **Pull Request #10** and is **not yet merged into `main`**. Pick one:

- **Option 1 (recommended): merge it first.**
  1. Open https://github.com/lord007bit/Wild-Frame-02/pull/10
  2. Click **Merge pull request**, then **Confirm merge**.
  3. Now `main` has everything, and you can download `main` below.
- **Option 2: download the branch directly** without merging. The branch is `arena/77fe31a4-wild-frame-02`. The commands below show how.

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

If you did **not** merge PR #10, clone the Stage 7 branch instead:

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
4. If you didn't merge PR #10: click **Current branch** at the top and choose `arena/77fe31a4-wild-frame-02`.

### Method 2C: Download ZIP (simplest, but slow and no easy updates)

1. Open https://github.com/lord007bit/Wild-Frame-02
2. If you didn't merge PR #10: use the branch dropdown (shows `main`) and select `arena/77fe31a4-wild-frame-02`.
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

## Part 4: Add the Windows/macOS addon files (⚠️ required on Windows and macOS)

The game uses two native addons:
- **Terrain3D v1.1.0**: the 4 × 4 km terrain and all trees and rocks
- **LimboAI v1.8.1**: the animal behaviour AI

The repository only includes their **Linux** library files, because the game was built and tested on Linux. **On Windows or macOS you must add your platform's files once**. If you skip this, Godot shows errors like `Can't open dynamic library ... libterrain.windows.debug.x86_64.dll` or `Could not find type "Terrain3D"`, and the game won't start.

> **Linux users:** playing in the editor (Way A/B) already works, so skip to Part 5. You still need these files for Way C (exporting).

### 4.1 Terrain3D

1. Open https://github.com/TokisanGames/Terrain3D/releases/tag/v1.1.0-stable
2. Download **`Terrain3D_v1.1.0-stable.zip`** (~45 MB).
3. Extract it anywhere (e.g. your Downloads folder).
4. Inside the extracted files, find the folder **`addons\terrain_3d\bin\`**.
5. Copy **all files** from that `bin` folder into:
   `C:\Games\WildFrame\addons\terrain_3d\bin\`
   If Windows asks, choose **Replace the files in the destination**.
6. Check: `C:\Games\WildFrame\addons\terrain_3d\bin\` must now contain
   - `libterrain.windows.debug.x86_64.dll`, used when playing in the editor
   - `libterrain.windows.release.x86_64.dll`, used by an exported `.exe`

### 4.2 LimboAI

1. Open https://github.com/limbonaut/limboai/releases/tag/v1.8.1
2. Download **`limboai+v1.8.1.gdextension-4.6.zip`** (~32 MB).
   - Use the **gdextension** zip only. Do **not** download the huge "godot-4.7.2.editor" or "export-templates" files from that page; those are a different custom engine.
   - "4.6" in the name means "works with Godot 4.6 and newer", so it is correct for 4.7.2.
3. Extract it.
4. Find the folder **`addons\limboai\bin\`** inside.
5. Copy **all files** from it into `C:\Games\WildFrame\addons\limboai\bin\` (choose **Replace**).
6. Check: `C:\Games\WildFrame\addons\limboai\bin\` must now contain
   - `liblimboai.windows.editor.x86_64.dll`, used in the editor
   - `liblimboai.windows.template_release.x86_64.dll`, used by an exported `.exe`

**macOS:** the same zips contain `.framework` folders (`libterrain.macos.*.framework`, `liblimboai.macos.*.framework`). Copy them the same way.

---

## Part 5: Open the project for the first time (one-time import)

1. Double-click `Godot_v4.7.2-stable_win64.exe`. The **Project Manager** window opens.
2. Click **Import**, then browse to `C:\Games\WildFrame\project.godot`, then click **Open**, then **Import** (or **Import & Edit**).
3. **Wait.** On the first open Godot imports every model, texture and sound into a hidden `.godot` cache folder.
   - This can take **5–20 minutes** depending on your CPU and disk; an SSD helps a lot.
   - The progress bar may seem stuck on large files (wildlife models, HDRI skies). That's normal; don't close it.
   - This only happens once. Later opens take seconds.
4. When the editor finishes loading, look at the **Output** panel at the bottom. There should be **no red errors** about `Terrain3D`, `LimboAI`, `.dll` or `.gdextension`. If there are, recheck Part 4 and restart Godot.
5. Optional, recommended after Part 4: **Project → Reload Current Project** once, so the addons load cleanly.

---

## Way A: Play inside the Godot editor (easiest)

1. With the project open, press **F5**, or click the **▶ Run Project** button at the top-right.
2. The main scene `res://core/bootstrap/stage7_visual_main.tscn` starts. The first launch takes a little longer because shaders compile.
3. **Click inside the game window** to capture the mouse. Now you can look around.
4. Press **Esc** to release the mouse. Close the game window (or press **F8** in the editor) to stop.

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
2. Make sure **Part 4** is done: the `*.release.*` / `*.template_release.*` DLLs must be in the `bin` folders.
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
- Do Part 4 with the `.framework` folders.
- Import the project (Part 5), then press **⌘B** or the ▶ button to play.
- If macOS blocks the addon frameworks, allow them in **System Settings → Privacy & Security**.

---

## Controls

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
| Interact (signs, stations, clues, jeep, telescopes) | **E** |
| Release / recapture mouse | **Esc** / click |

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
| Deploy / pick up tripod | **T** |
| Shutter speed slower / faster | **[** / **]** (camera raised) |
| Aperture wider / narrower | **;** / **'** (camera raised) |
| ISO down / up | **,** / **.** (camera raised) |
| Exposure compensation − / + | **-** / **=** (camera raised) |
| Cycle white balance | **K** (camera raised) |

### Fieldcraft, menus and saving

| Action | Key |
| :--- | :--- |
| GPS map | **M** |
| Photo gallery | **G** |
| Field Guide (species, assignments, gear and log) | **J** |
| Deploy / pack portable pop-up blind | **P** |
| Use wildlife call | **K** (camera lowered) |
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
6. Discover a second landmark (watch the map **M**). Then walk to the jeep's **driver door** and press **E**. It drives you to the next discovered landmark, but the trip costs in-game time and the engine startles nearby animals.
7. Press **E** at the jeep's **rear step** to climb onto the **spotting deck**. Animals ignore you while you stand there, so it works as a mobile hide.
8. On towers and the eagle cliff, press **E** on the **spotting telescope** to scan the area and log every species within 320 m.
9. Press **F5** often to save.

**Where saves and photos are stored**
- **Windows:** `%APPDATA%\Godot\app_userdata\WILD FRAME\` (`saves\` and `gallery\`)
- **Linux:** `~/.local/share/godot/app_userdata/WILD FRAME/`
- **macOS:** `~/Library/Application Support/Godot/app_userdata/WILD FRAME/`

---

## Troubleshooting

| Problem | Fix |
| :--- | :--- |
| `Can't open dynamic library ... .dll`, `Could not find type "Terrain3D"`, `BTPlayer`/`LimboHSM` not found, or the terrain is missing | Part 4 was skipped or files went to the wrong folder. The DLLs must be directly inside `addons\terrain_3d\bin\` and `addons\limboai\bin\`. Restart Godot afterwards. |
| Clone fails with "Filename too long" | Run `git config --global core.longpaths true`, delete the partial folder, and clone again into a short path like `C:\Games\WildFrame`. |
| ZIP extraction errors | Use 7-Zip and extract to `C:\Games\`. |
| Import seems stuck for minutes | Normal on the first open (large models and HDRIs). Wait up to ~20 min. Don't close Godot. |
| Black screen, crash on start, or "Vulkan not supported" | Update your GPU driver. Then try `--rendering-driver d3d12` (Way B). On laptops, force the **dedicated GPU** (NVIDIA Control Panel / Windows Graphics settings → High performance for `Godot...exe`). |
| Mouse doesn't move the view | Click inside the game window. Esc releases the mouse. |
| Low FPS | Close other apps, use a smaller window (`--resolution 1280x720`), plug in your laptop charger, and use an exported release build (Way C), which is faster than the editor. |
| Project opens with "upgrade project" warning | You're using a different Godot version. Cancel and use **4.7.2-stable**. |
| Exported `.exe` closes immediately | The `.pck` or the two DLLs aren't next to the `.exe`, or the release DLLs from Part 4 are missing. Re-export after doing Part 4. |
| Want to see logs | Run `Godot_v4.7.2-stable_win64_console.exe --path C:\Games\WildFrame` to see errors in the console window. |
| Want a clean re-import | Close Godot, delete the hidden `C:\Games\WildFrame\.godot\` folder, and reopen. The import runs again. |

---

## Summary checklist

- [ ] PR #10 merged (or branch `arena/77fe31a4-wild-frame-02` downloaded)
- [ ] Project in a short path, e.g. `C:\Games\WildFrame`
- [ ] Godot **4.7.2-stable** (standard, not .NET) downloaded and extracted
- [ ] Terrain3D v1.1.0 + LimboAI v1.8.1 **Windows DLLs** copied into `addons/*/bin/`
- [ ] Project imported once in Godot (wait for the import to finish)
- [ ] Play: **F5 in the editor** (Way A), **shortcut / `--path`** (Way B), or **exported `WildFrame.exe`** (Way C)

Enjoy the reserve. 📷🦌
