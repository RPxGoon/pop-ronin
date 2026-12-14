# Pop Ronin

A neon fox ronin, a sky full of bouncing slime orbs, and one rule: split them all.

Fire hooks straight up to pop orbs into smaller ones until the screen is clear. 40 levels over 8 seasons, 8 bosses,
5 kinds of orbs, 5 weapons, power-ups, combos, a dash, wide levels that scroll, Endless mode and the Dojo,
where coins buy new fur, coats, scarves, hats and starting weapons.

The real game is the **Godot project in `godot/`**. It builds into a native iPhone app (landscape, up to 120 fps)
and into the **browser version** in the root of this repo, which is the same game with every level and feature
(see "Play it in a browser" below).

## Run it on your PC (Arch Linux)

1. Install Godot **4.8 or newer** (the normal one, not the .NET/Mono one):
   `sudo pacman -S godot`
   If pacman gives you an older 4.x, download "Godot Engine - Linux" from https://godotengine.org/download/linux/ instead, unzip it and run the file inside.
2. Open Godot. In the Project Manager press **Import**, pick `godot/project.godot` from this repo, then **Import & Edit**.
   The first open takes a minute while it imports the art.
3. Press **F5** (or the ▶ button at the top right) to play.

Keyboard: A/D or arrows to move, Space/W/Up to fire, Shift/S/Down to dash, Esc or P to pause.
A game controller works too. To try the touch buttons on a PC, set Options > Touch controls to ON.

## Where things live

Everything is plain GDScript in `godot/scripts/`. You edit it in Godot's script editor (or any text editor) and press F5 to try it.

| File | What it holds |
|---|---|
| `config.gd` | **All the game data.** Levels and seasons, bosses, orb sizes and speeds, weapons, power-up odds, Dojo items and prices. Most changes start here. |
| `game.gd` | The gameplay: hero movement, orbs, hooks, power-ups, bosses, storms, scoring, particles, the demo on the title screen. |
| `ui.gd` | Every menu: title, seasons, levels, Dojo, options, pause and the result screens. `ui_kit.gd` has the button and panel styles. |
| `hud.gd` | Score, lives, timer, weapon, combo and boss bar during play. |
| `touch.gd` | The on-screen buttons for phones. |
| `hero_draw.gd` | How the fox is drawn, including every outfit and hat. |
| `world_bg.gd` | The animated backgrounds: rain, petals, lava, lightning and the rest. |
| `save.gd` | Saved progress, coins, unlocks and options. |
| `sound.gd` | Sound effects, music and vibration. |
| `main.gd` | Ties it all together and holds the keyboard/controller keys. |

The pictures and sounds are made by the Python scripts in `tools/` (`make_art.py`, `make_audio.py`, `make_thumbs.py`).
You only need those to redraw a world or change a sound. They need `python-cairocffi`, `python-numpy`, `python-pillow` and `ffmpeg`.

### Adding a level

Open `config.gd`, find the season under `SEASONS` and add a line to its `levels` list, for example:

```gdscript
{"n": "My Level", "t": 100, "o": [[300, 3, "n", 1], [700, 2, "a", -1]], "p": [[380, 300, 200, 22]]},
```

`n` is the name, `t` the seconds on the clock, `o` the orbs as `[x, size 0-4, type, direction]`
(types: `n` normal, `a` armored, `t` triple, `v` volatile, `g` ghost) and `p` the ledges as `[x, y, width, height]`.
Add `"wide": 1600` for a scrolling level, `"ice": true` for a slippery floor, `"storm": true` for lightning or `"boss": 3` for a boss.
The comment above `SEASONS` explains every field.

### Automatic test

This makes the computer play every level and Endless in god mode, prints a line per level and quits.
It's a quick way to check that a change didn't break anything:

```
godot --headless --path godot --fixed-fps 60 -- --bot
```

It ends with `0 failed` when all is well. It resets your saved progress when it starts and when it ends,
so don't run it on a copy you're actually playing. Add `--shots` (without `--headless`) to also save screenshots of levels and menus,
or `--menus` for just the menu screenshots.

## Putting it on your iPhone (TestFlight, then the App Store)

Building an iPhone app needs a Mac. You don't need to own one: **Codemagic** builds it on theirs and sends it to TestFlight.
The setup in `codemagic.yaml` is ready; it needs your Apple details.

1. **Join the Apple Developer Program** ($99 a year) at https://developer.apple.com/programs/ with your Apple ID. Approval can take a day or two.
2. **Make the app's ID.** In https://developer.apple.com/account go to Certificates, Identifiers & Profiles > Identifiers > **+** > App IDs > App.
   Pick a bundle ID like `com.goon.popronin`. Also note your **Team ID** (on the Membership details page, 10 characters).
3. **Make the app in App Store Connect.** https://appstoreconnect.apple.com > Apps > **+** > New App. Platform iOS, name Pop Ronin, pick the bundle ID from step 2.
4. **Make an API key.** App Store Connect > Users and Access > Integrations > App Store Connect API > **+**. Give it the App Manager role.
   Download the `.p8` file (you only get one chance) and note the **Key ID** and the **Issuer ID** shown above the key list.
5. **Set up Codemagic.** Sign up at https://codemagic.io with your GitHub account and add the `pop-ronin` repo.
   In Team settings > Integrations > **Developer Portal**, add the key: give it a name (for example `Pop Ronin key`), and enter the Issuer ID, Key ID and the `.p8` file.
6. **Fill in the placeholders** at the top of `codemagic.yaml`: `YOUR_BUNDLE_ID` (twice), `YOUR_TEAM_ID` and `YOUR_ASC_KEY_NAME` (the name from step 5). Commit and push.
7. **Build.** In Codemagic, start the `iOS to TestFlight` workflow on the `godot` branch (it also runs by itself on every push to that branch).
   When it finishes, the build shows up in App Store Connect under TestFlight.
8. **Play it.** Install the **TestFlight** app on your iPhone, add yourself as an internal tester in App Store Connect > TestFlight, and install Pop Ronin from there.

When you're ready for the App Store, fill in the store page in App Store Connect (screenshots, description, age rating, privacy answers), pick a TestFlight build and press **Submit for Review**.

## Play it in a browser (no App Store needed)

The root of the repo holds the browser build of the same Godot game: `index.html` plus `index.js`, `index.wasm.gz`
(the engine), `index.zip` (the game: art, sound, levels) and two audio helper scripts. It runs in Safari on iPhone and in
any recent Chrome, Edge or Firefox. Your progress is saved in the browser.

**Play it from GitHub Pages:** Pages only works on a public repo with a free account. Once the repo is public, turn on
Settings > Pages > Deploy from a branch > `main`, folder `/ (root)`, and the game is at https://rpxgoon.github.io/pop-ronin/.
On the iPhone, open that link in Safari, then Share > **Add to Home Screen**: it opens full screen like an app and keeps
working offline (`sw.js` keeps a copy on the phone).

**Play it on your PC:** browsers won't run it straight from the file, so serve the folder:
`python -m http.server 8000` in the repo folder, then open http://localhost:8000.

**After changing the game, rebuild the browser version:** install the Web export templates once
(Godot > Editor > Manage Export Templates > Download and Install), then from the repo folder run
`tools/build_web.sh`. It rewrites the files above and gives `sw.js` a new version so phones pick up the update.
The loading screen around the game is `godot/web/shell.html`.

The fonts in `fonts/` and `godot/fonts/` are Bungee and Rubik, used under the SIL Open Font License (see the OFL files).
The first, single-file version of the game is in this repo's history (commit 5fbcba5).
