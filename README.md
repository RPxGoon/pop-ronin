# Pop Ronin

A neon fox ronin, a sky full of bouncing slime orbs, and one rule: split them all.

Fire energy hooks straight up to pop orbs into smaller ones until the screen is clear. Twelve levels across six animated worlds, special orbs, power-ups, combos, a dash move and a boss fight with the Gloom King.

## Play it

Open the game page in any browser. It works with touch buttons on a phone or the keyboard on a computer (arrows or A/D to move, Space or W to fire, Shift to dash, P or Esc to pause).

## Install it on an iPhone

1. Open the game link in **Safari**.
2. Tap the **Share** button (the square with the arrow).
3. Scroll down and tap **Add to Home Screen**, then **Add**.
4. Open **Pop Ronin** from your home screen. It runs full screen and works offline after the first load.

Turn the phone sideways to play. On Android, open it in Chrome and tap **Install app** or **Add to Home screen** from the menu.

## Files

- `index.html` is the whole game: art, sound and music are all drawn and made in code.
- `manifest.webmanifest` and `icons/` make it installable with its own icon.
- `sw.js` saves the game on the device so it plays offline. Change `VERSION` in it whenever you update any file, so players get the new version.
- `fonts/` holds the Bungee and Rubik fonts, used under the SIL Open Font License (see the OFL files there).

## Host it on GitHub Pages

Settings > Pages > Build and deployment > Deploy from a branch > `main` / root. The game shows up at `https://<user>.github.io/<repo>/`.
