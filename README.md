<p align="center">
  <img src="docs/images/banner.png" alt="Nightforge – Your games on your Mac" width="820">
</p>

<h3 align="center">A free launcher for your Steam, Epic and GOG games on Apple silicon Macs</h3>

<p align="center">
  <a href="https://github.com/LordHayne/Nightforge/releases/latest"><b>Download</b></a> ·
  <a href="https://youtu.be/d4upCbONU_M">Teaser</a> ·
  <a href="#install">Install</a> ·
  <a href="#what-nightforge-does">What it does</a> ·
  <a href="#good-to-know">Good to know</a> ·
  <a href="https://lordhayne.github.io/Nightforge/faq/">Questions</a> ·
  <a href="#whats-next">What's next</a> ·
  <a href="#how-it-works">How it works</a>
  <br>
  <sub>Free · Apple silicon (M1 or newer) · macOS 26 (Tahoe) or later · English and German · GPL-3.0</sub>
</p>

<p align="center">
  <img src="site/img/shots/console-en-1920.webp" alt="Nightforge in console mode: Valheim in the big picture, the recently played games with their covers below" width="900">
</p>

Connect Steam, Epic Games or GOG, and your games show up in one library. If a game has a Mac version, Nightforge starts that one. If not, it runs the Windows version and picks the settings for it.

## What Nightforge does

### Nightforge Smart Start

Smart Start reads from a game's files which engine and which DirectX version it uses, and picks graphics and launch options before the first start. If a game ends right away, it looks for the reason in the log, takes the next way and remembers which one worked. A game database adds the community fixes behind Proton and our own profiles tested on Macs, rebuilt every night.

### VR on the Meta Quest (in the works)

In the prototype, the first VR game from a Steam library runs on a Quest 3, over a cable or Wi-Fi and without a Windows PC. It builds on [TrailBridge-VR](https://github.com/abgitdev/TrailBridge-VR) and [ALVR](https://github.com/alvr-org/ALVR), and isn't part of the current version yet.

### Mac versions first

When a game also comes for the Mac, Nightforge plays the Mac version. GOG's Mac versions come straight from GOG; for Steam, Nightforge sets up Valve's Steam for Mac once. A small **MAC** tag shows which games run that way. If a Mac version fails, the Windows version takes over at once, and your saves come along.

### Picture and frame rate

Most Windows games get Apple's MetalFX upscaling to full Retina sharpness, and games get an even frame rate that fits your display – 60 FPS on a 120 Hz screen, since 0.3.5 on D3DMetal too. Each game's options offer Automatic and Fastest, with more under Advanced. DirectX 10 and 11 go straight to Metal through DXMT, DirectX 12 through Apple's D3DMetal (once you agree), DirectX 9 through Wine's own WineD3D.

| Measured on an M5 with Nightforge 0.2 | DXMT (Nightforge) | Vulkan route |
|---|---:|---:|
| OxyRail | ~75 FPS | 45–50 FPS |
| 7 Days to Die | ~63 FPS | ~30 FPS |

DirectX 12 through D3DMetal: the Black Myth: Wukong Benchmark Tool averages 68 FPS (Low, FSR, 1512×982, M5, Nightforge 0.3).

<p align="center">
  <img src="site/img/shots/options-en-1040.webp" alt="It Takes Two's options: Automatic (recommended) and Fastest, more under Advanced" width="420">
</p>

### Steam, Epic and GOG in one library

Your Steam, Epic and GOG games show up together. Nightforge downloads and starts Epic and GOG games itself – no Epic launcher, no GOG Galaxy – through [legendary](https://github.com/derrod/legendary) and [gogdl](https://github.com/Heroic-Games-Launcher/heroic-gogdl). You sign in in each store's own window; Nightforge never sees your login. GOG's games are DRM-free, so they play without internet and without signing in. Games you own in more than one store show up once, and you choose which store starts them.

<p align="center">
  <img src="site/img/shots/library-en-1400.webp" alt="The library in console mode: fourteen installed games with their covers" width="820">
</p>

### From the couch

Playing, downloading, options and settings work with a controller, L1/R1 switch between Home and the library, and you see the battery of every connected controller. For searching, Y opens an on-screen keyboard (while updates are open, Y shows their list instead, and A on the search field opens the keyboard), and a DualSense's touchpad moves the pointer; signing in still needs a keyboard for some stores. On a DualSense you type with both thumbs on the touchpad. PlayStation and Xbox controllers are recognised by themselves, the hints switch to your controller's own buttons, and a badge on every cover shows which games play with one. When you connect a controller, Nightforge asks once about console mode: it then fills the screen, a TV too, and the Dock stays away while you play. [Console mode on YouTube](https://youtu.be/vPWtgvRoPjY) shows it in 26 seconds. On a TV, games start full screen at its resolution, sound goes over HDMI, and when a game ends you're back in Nightforge. Full screen needs no Space of its own, so nothing slides aside at the start or the end, and while a game loads, a light runs along the seam in the Nightforge logo. Keyboard and trackpad work everywhere too.

**Nightforge's own controller menu.** Press both sticks (L3 + R3) and hold them for two seconds, and a menu comes up over the game: keep playing, quit the game (even when it hangs) or go back to Nightforge.

<p align="center">
  <img src="site/img/shots/controller-en-1100.webp" alt="Settings › Controller: Console mode, Automatic on a TV, Sound from the TV and Controller as a mouse" width="420">
</p>

### After a game

After every game Nightforge shows how long you played and asks how it ran. It remembers that for the next start and for how it rates the game on your Mac – the answer stays on your Mac. A game's page shows what you said, what Nightforge starts it with, where its settings come from and whether it starts without internet – along with the game's description, screenshots and game modes.

<p align="center">
  <img src="site/img/shots/detail-en-1400.webp" alt="God of War Ragnarök's page: You said it runs well, and the This game card with store, version and graphics" width="820">
</p>

### Other features

- **Continue playing.** Home puts your pinned games first, then what you played lately.
- **External drives.** Install games straight onto an external SSD, or move them there later.
- **macOS Game Mode.** Games get priority on the CPU and graphics, and controllers and headphones get half the Bluetooth latency.
- **Dock and notifications.** Right-click the Dock icon to start your last five games. A notification tells you when a download is done, and downloads keep your Mac awake.
- **Charger and battery.** A charger too weak for games shows at the top before the battery runs low; on battery, games can be capped at 30 FPS.
- **Launcher menu.** Four cards show where you're signed in at Steam, Epic, GOG and Battle.net, and you sign in right from the card. Battle.net games for Mac start from Nightforge; those from the Windows client you still start in Battle.net.
- **Store search.** Search also finds games in the Steam and GOG stores, in one list; a game both sell is one card. Steam's come with price and Metascore; you buy in your browser, and they appear in your library. Free games you add right away with **Add for Free** – Steam asks once in its own window.
- **Restart Nightforge.** In the power menu at the top right: it ends Steam, Wine and everything in the background and opens Nightforge again, for when something hangs.
- **Big screen.** Plug in a monitor or TV, and Nightforge and your games move over to it automatically.
- **Larger text and less motion.** One switch makes all of Nightforge's text a step larger; another replaces zooming and sliding with cross-fades.
- **No account and no telemetry.** No Nightforge service runs in the background. A problem report opens on GitHub filled in with the game and its settings, and is public only once you submit it; error lines stay on your clipboard until you paste them.

### Settings

Move to a setting, and the line at the bottom says what it does.

<table>
  <tr>
    <td width="50%"><img src="site/img/shots/settings-en-1100.webp" alt="General settings: launchers, the rows on Home, Keep games up to date and Save battery"></td>
    <td width="50%"><img src="site/img/shots/storage-en-1100.webp" alt="Storage settings: how much games and Nightforge take up, and the list of installed games"></td>
  </tr>
</table>

- **General:** your launchers, the rows on Home, keep games up to date, save battery, language, open at login, reduce motion and larger text.
- **Controller:** pair a controller, set up console mode, send the sound to the TV and use the controller as a mouse.
- **Storage:** what games and Nightforge take up; move or uninstall games.
- **Advanced:** DirectX 12, Game Mode, performance HUD, keep the Mac awake, notifications, button labels, CrossOver and Whisky bottles or your own Wine, caches, or remove Nightforge completely (saves that are only on your Mac are copied to Documents first).
- **Per game (O):** Automatic or Fastest. Most compatible, the frame limit and launch options are under Advanced.

## Tested on a Mac

A few of the games we've seen running. **[See them all](https://lordhayne.github.io/Nightforge/geprueft/)**, with search and filters.

<!-- tested: written by scripts/site-games.py from site/geprueft/spiele.json -->
| Game | Store | Way | Mac | Result | Tested |
|---|---|---|---|---|---|
| God of War Ragnarök | Steam | Windows · D3DMetal | M5 Pro | 60 FPS. On a TV at 1920 × 1080: Ultra, tessellation Low, TAA Balanced, with surround sound | Dec 2026 |
| Black Myth: Wukong Benchmark Tool | Steam | Windows · D3DMetal | M5, M5 Pro | 68 FPS on M5. Low, FSR, 1512 × 982 | Dec 2026 |
| GTFO | Steam | Windows · DXMT | M5 Pro | 60 FPS | Dec 2026 |
| OxyRail | Steam | Windows · DXMT | M5, M5 Pro | 60 FPS on M5. Steady, with MetalFX | Dec 2026 |
| Overcooked! 2 | Steam | Windows · DXMT | M5 | 60 FPS. On the TV too | Nov 2026 |
| The Forest | Steam | Windows · DXVK | M5 | 60 FPS | Nov 2026 |
| Hogwarts Legacy | Epic | Windows · D3DMetal | M5, M5 Pro | Runs. The first start takes about a minute and a half | Nov 2026 |
| Overwatch | Steam | Windows · DXMT | M5, M5 Pro | Runs. Sets up Apple’s D3DMetal once, on its first start | Nov 2026 |
| No Man’s Sky | Steam | Mac version | M5 | Runs | Nov 2026 |
| Control | Epic | Windows · D3DMetal | M5 | Runs | Nov 2026 |
| It Takes Two | Steam | Windows · D3DMetal | M5 | Runs | Nov 2026 |
| Valheim | Steam | Mac version | M5, M5 Pro | Runs | Dec 2026 |
| REANIMAL | Steam | Windows · DXMT | M5, M5 Pro | Runs | Dec 2026 |
<!-- /tested -->

A frame rate is only given where we saw it in the game itself.

Everything else: try it. Nightforge picks the way from a game's files and moves on to the next one by itself if a game doesn't start. Online games with anti-cheat are the exception (see Good to know).

## What's next

Sorted into soon and later, without dates.

**Coming soon**, with one of the next updates:

- **More games right at the first start.** More rules that lead from what a game's files show to the way that works.
- **Games stay up to date.** Updates download in the background while Nightforge is open.
- **Download queue.** Set the order, pause and resume, and download only at night if you like.

**Planned** for later:

- **VR games on the Meta Quest.** They run on the Mac, without a Windows PC. There is a prototype, but no date yet.
- **Save conflicts.** When the save on your Mac and the one in the cloud differ, Nightforge asks before the start which one goes on, and backs up the other.
- **Faster for DirectX 9.** More speed for older DirectX 9 games through KosmicKrisp, a new Vulkan driver for the Mac.

## Install

You need a Mac with Apple silicon (M1 or newer) and macOS 26 (Tahoe) or later – the Windows engine is built for it. Open **Terminal** and paste:

```bash
curl -fsSL https://raw.githubusercontent.com/LordHayne/Nightforge/main/scripts/install.sh | bash
```

That installs the newest version into Applications and opens it.

On macOS 26.4 or later, Terminal may stop the paste with a warning. macOS shows it to anyone who rarely uses Terminal, because pasted commands are a common trick: it can't know what a pasted line does, so it asks you to make sure it comes from a source you trust. This line only downloads Nightforge from this repository, puts it in Applications and opens it – you can [read the script](scripts/install.sh) first. If you're fine with that, choose **Paste Anyway**. Nightforge updates itself from then on: when a new release is out, an **Update** button appears at the top – one click, and it restarts with the new version.

Or download the DMG from the [latest release](https://github.com/LordHayne/Nightforge/releases/latest), open it and drag Nightforge onto the Applications folder. Nightforge is free and not registered with Apple, so on first launch macOS says it can't verify it: open **System Settings → Privacy & Security**, scroll down and click **Open Anyway**. The Terminal line skips this step.

<p align="center">
  <img src="docs/images/dmg.jpg" alt="The DMG window: drag Nightforge onto Applications" width="560">
</p>

On the first start Nightforge sets up the game engine, a Windows environment and Steam. You only sign in, in Steam's own window – while it installs, you can try out your controller. After that, Steam starts in the background as soon as Nightforge is open.

## Controls

| Action | Keyboard | Controller |
|---|---|---|
| Choose a game | ← → (↑ ↓ in the library, Home / End to jump) | D-pad or left stick; LB/RB jump 5, LT/RT to the first / last |
| Play (on Home and a game's page), open (in the library) | Return | A |
| A game's page | I | X |
| Game options | O | Y |
| Home ↔ whole library | L | Menu, or down from Home |
| Search | ⌘F or / | Up to the top bar, then A on the search field |
| Downloads | D | |
| Hide / pin a game (on its page) | H / P | The buttons next to Play |
| Uninstall | ⌘⌫ | The trash button next to Play |
| Back, close, clear a search, cancel a start Steam hasn't begun | Esc | B |
| Rescan library | ⌘R | |
| Settings | ⌘, | |

On a trackpad, two fingers sideways go back, and pinching in the library makes the covers bigger or smaller.

## Good to know

- **Online games with anti-cheat** (Easy Anti-Cheat, BattlEye) can't run on a Mac in their Windows versions – though some have a Mac version with anti-cheat. Nightforge says so before you download and offers **GeForce Now** when the game is there – with your copy from Steam or, where GeForce Now supports it, from Epic. When Steam offers a way to start a game without anti-cheat, Nightforge takes it. Single player and servers without anti-cheat work.
- **DirectX 10 and 11** are well covered. **DirectX 9** runs through WineD3D, often slower and without MetalFX; KosmicKrisp should make it faster (see What's next). **DirectX 12** runs through Apple's D3DMetal, which Nightforge sets up the first time a DirectX 12 game needs it, and only once you agree – Apple's licence allows it only for developing, testing and evaluating games. The driver warning Unreal games show on D3DMetal can still appear, but no longer holds up the start. Some DirectX 12 games don't run yet.
- **VR-only games** are marked as such; Nightforge can't use a VR headset yet. We're working on it (see above).
- **Around the loading screen** there are still small display glitches, like a pointer that flashes up briefly or a window that shows up just before it. They don't affect playing. We'll fix them in the coming versions.
- Steam syncs the saves in its **Steam Cloud**.

## How it works

- **Engine:** a free Wine build with CodeWeavers' CrossOver changes ([winecx-gptk](https://github.com/dappermint/winecx-gptk), LGPL) runs Steam and the games in one Windows environment in `~/Library/Application Support/Nightforge`. DirectX 10/11 goes through [DXMT](https://github.com/3Shain/dxmt) (patched for Wine 11, built by `.github/workflows/graphics.yml`), DirectX 9 through Wine's own WineD3D (OpenGL; [DXVK-macOS](https://github.com/Gcenx/DXVK-macOS) with [MoltenVK](https://github.com/KhronosGroup/MoltenVK) only on the fallback engine), DirectX 12 through Apple's D3DMetal from the [Game Porting Toolkit](https://developer.apple.com/games/game-porting-toolkit/) – the only way DirectX 12 runs on a Mac, and the reason for the CrossOver-based engine: D3DMetal only runs on one. Nightforge sets up D3DMetal only after you agree (see Licence). Nightforge picks the layer from what a game's files show, and moves on to the next one by itself if a game doesn't start. Games that use Vulkan themselves go to MoltenVK through a small layer (`wrapper/nightforge-vulkan-layer.c`) that leaves out what Metal can't do instead of letting the game stop at start.
- **Components:** `components/sources.json` lists what's used; a nightly workflow pins the newest releases with checksums in `components/manifest.json`, which the app downloads and verifies.
- **Steam in the background:** Steam's browser runs through a small wrapper (`wrapper/`) so it draws under Wine, and a tiny library keeps its windows out of the Dock. Games are started with Steam's own `-applaunch`, so licences, cloud saves and updates work as usual.
- **Epic Games:** [legendary](https://github.com/derrod/legendary) (GPL-3.0) signs in through Epic's own page, downloads Epic games and starts them directly in the same Windows environment – no Epic launcher.
- **GOG:** [gogdl](https://github.com/Heroic-Games-Launcher/heroic-gogdl) (GPL-3.0, Heroic's GOG downloader) handles sign-in tokens, downloads with resume and updates, and cloud saves; the library comes straight from GOG's API. Windows games get the Windows parts and install scripts GOG Galaxy would set up; Mac versions run as they are, outside Wine.
- **Game Mode:** macOS only grants it to app bundles marked as games, so Wine's loader runs from a small "Nightforge Game" bundle.
- **Mac versions:** the Windows Steam can't download macOS builds, so games that run their Mac version go through Valve's own Steam for Mac. Nightforge installs it from Valve's `steam.dmg` (checking Valve's signature) the first time it's needed, starts it hidden, asks it for downloads the same way as the Windows Steam (an app manifest it picks up at start, so there's no install dialog), shows their progress from what Steam has received over the network (Steam for Mac reserves a game's whole size on disk up front) and starts games with `steam://run`. Steam's catalog says which Mac builds are 64-bit (`osextended` "macos64", or a depot's `osarch`); 32-bit ones no longer run on macOS and stay on Windows. A Mac version that fails – Steam can't start it, or it crashes in its first seconds (macOS writes a crash report) – hands over to the best alternative at once: Nightforge starts the Windows version, or downloads it first. Saves come along: before a game's other version starts for the first time, its empty save folders get the saves of the version played before – from the folders Steam Cloud uses for the game, so nothing is guessed and a folder with saves in it is never touched. A Steam account can be signed in on one Steam client at a time, so Play signs in the Steam the game needs. Steam for Mac shows its icon in the Dock while it runs and is closed with Nightforge, like the Windows one, when Nightforge started it.
- **Game profiles:** `profiles/profiles.json` is built every night (`.github/workflows/profiles.yml`) from [umu-protonfixes](https://github.com/Open-Wine-Components/umu-protonfixes) plus our Mac-tested profiles in `profiles/mac.json`, which win. `scripts/build-profiles.py` reads the upstream fixes as syntax trees without running them and leaves out what only matters on Linux or would change every game in the shared environment. Profiles set the graphics layer, launch arguments, DLL overrides, Windows version, registry entries and runtimes installed with [winetricks](https://github.com/Winetricks/winetricks).
- **CrossOver and Whisky:** existing bottles are picked up too. Enter the bottles folder and, for anything but CrossOver, the path to `wine` in Settings.

## Contribute a profile

If a game runs better with a specific setting, add it to `profiles/mac.json` with a short note on what you measured, and open a pull request:

```json
"251570": {
  "name": "7 Days to Die",
  "graphics": "dxmt",
  "note": "M5: ~63 FPS with DXMT, ~30 with DXVK."
}
```

Common fields are `graphics` (`dxmt`, `dxvk`, `wined3d` or `d3dmetal`), `arguments`, `metalFX`, `frameLimit` and `saves`. Every field, the keys for Epic and GOG games, what the automatic check rejects and how to test a profile first: [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md).

## Build from source

Needs Xcode or the Command Line Tools (`xcode-select --install`). Without Xcode, `build.sh` builds against the macOS 26.5 SDK the Command Line Tools include.

```bash
git clone https://github.com/LordHayne/Nightforge.git
cd Nightforge
./build.sh --install
```

The app ends up in `~/Applications/Nightforge.app` and starts right away. To publish a release, push a tag such as `v0.1.0`: `.github/workflows/release.yml` builds the app and attaches the zip (used by the installer) and the DMG. The logo and app icon are drawn by `scripts/render-brand.swift`. A static page about Nightforge lives in `site/` (no build step); `.github/workflows/pages.yml` puts it on [GitHub Pages](https://lordhayne.github.io/Nightforge/) whenever it changes on main.

## Licence

Nightforge is free software under the [GNU General Public License v3.0](LICENSE): you may use, share and change it, and anything built from it that you pass on stays open under the same licence. The game fixes in `profiles/profiles.json` are derived from umu-protonfixes and keep their [BSD-2-Clause notice](profiles/LICENSE-umu-protonfixes); the anti-cheat status comes from AreWeAntiCheatYet ([MIT](profiles/LICENSE-areweanticheatyet)), and the anti-cheat and launcher rules in `profiles/file-detection.json` from SteamDB's FileDetectionRuleSets ([MIT](profiles/LICENSE-filedetectionrulesets)). These licence files ship inside the app, together with [THIRD_PARTY_NOTICES.txt](Resources/THIRD_PARTY_NOTICES.txt): the Vulkan headers in the Vulkan layer, the mingw-w64 runtime in the Steam browser wrapper, and the licences of everything Nightforge downloads.

D3DMetal is Apple's software, not part of Nightforge and not under the GPL. Nightforge doesn't download it on its own: the first time a DirectX 12 game needs it (or in Settings › General), Nightforge shows Apple's licence and asks. The licence ships inside the app – [`Resources/Apple-GPTK-License.rtf`](Resources/Apple-GPTK-License.rtf), byte for byte the `License.rtf` of Apple's Game Porting Toolkit 3.0, shown only when its checksum matches. You download the Game Porting Toolkit from Apple with your Apple Account, and Nightforge imports D3DMetal from it unchanged, checking Apple's signature; or, when Nightforge has one ready, it loads an unmodified copy, signed by Apple, from Nightforge (`scripts/package-d3dmetal.sh` packs it, with Apple's `License.rtf` beside it). Apple's licence allows passing it on for non-commercial purposes only, on Apple hardware – which is another reason why Nightforge is free, without ads or donations. And it allows using D3DMetal only for developing, testing and evaluating games.

## Credits

Nightforge is built on [Wine](https://www.winehq.org), CodeWeavers' CrossOver changes ([winecx-gptk](https://github.com/dappermint/winecx-gptk)), [Gcenx's Wine builds and DXVK-macOS](https://github.com/Gcenx), [DXMT](https://github.com/3Shain/dxmt), [MoltenVK](https://github.com/KhronosGroup/MoltenVK), Apple's [D3DMetal](https://developer.apple.com/games/game-porting-toolkit/), [legendary](https://github.com/derrod/legendary), [gogdl](https://github.com/Heroic-Games-Launcher/heroic-gogdl), [winetricks](https://github.com/Winetricks/winetricks), [cabextract](https://www.cabextract.org.uk), [umu-protonfixes](https://github.com/Open-Wine-Components/umu-protonfixes), [AreWeAntiCheatYet](https://github.com/AreWeAntiCheatYet/AreWeAntiCheatYet) and SteamDB's [FileDetectionRuleSets](https://github.com/SteamDatabase/FileDetectionRuleSets). Their licences apply to the components Nightforge downloads.

**Support CrossOver.** CodeWeavers pays for a large part of Wine's development, and Nightforge's engine is built from the Wine changes they publish with [CrossOver](https://www.codeweavers.com/crossover) – without them, no D3DMetal and no DirectX 12 in Nightforge. Nightforge takes no money; if you'd like to support the people behind this work, buy CrossOver. It's also the right choice if you want more control over Windows programs on your Mac and support from people who know Wine.

Nightforge is not affiliated with Valve, Epic Games, GOG, NVIDIA, CodeWeavers or Apple. Steam is a trademark of Valve Corporation, Epic Games a trademark of Epic Games, Inc., GOG a trademark of GOG sp. z o.o., GeForce NOW a trademark of NVIDIA, CrossOver a trademark of CodeWeavers, Inc.; Mac and macOS are trademarks of Apple Inc. Screenshots show the maintainer's own library with the game covers left out; game artwork belongs to its publishers.
