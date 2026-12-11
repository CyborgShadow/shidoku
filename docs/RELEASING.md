# Releasing Shidoku: Shiba Puzzle

Shidoku: Shiba Puzzle is one Flutter app (in `app/`) that ships to four places:

| Where | Price | Built with | How it updates |
|---|---|---|---|
| Web, https://cyborgshadow.github.io/shidoku/ | free | `flutter build web` | automatic on every push to `main` |
| Google Play | $0.99 | `flutter build appbundle` | upload a new `.aab` |
| Apple App Store | $0.99 | `flutter build ios` / `ipa` | upload a new build, about a day of review |
| Steam (Windows, plus Linux/Steam Deck and Mac) | $0.99 | `flutter build windows` (and `linux`, `macos`) | upload with SteamPipe, no review for updates |

The puzzle engine is a line-for-line port of the original web game. `test/engine_parity_test.dart` checks 387 puzzles (120 levels and 267 daily puzzles) against the original, on both the native and web compilers, so levels and daily puzzles match everywhere. The web version reads and writes the same `shidoku.v2` save as the original page, so progress carries straight over.

Native touches: haptics on taps, shibas, mistakes and wins (iOS and Android; vibration on Android browsers), a Share button on the win screen, Android back button closes pop-ups, keyboard shortcuts on desktop (Z undo, H hint, Esc), and follows the system's dark mode and text size. Music and sound effects are synthesized in Dart, so there are no audio files and they sound the same on every platform.

## Switching the website to the Flutter version (one time)

1. Merge the PR.
2. In the repo, go to **Settings > Pages** and set **Source** to **GitHub Actions**.
3. Run the **Deploy web** workflow (Actions tab), or push anything to `main`.

Until step 2, the site keeps serving the original single-file game from the repo root, so nothing breaks in between. After the switch, the root `index.html`, `sw.js`, `manifest.webmanifest`, icons and `tools/layout_test.py` are only kept as the reference for the parity test and can be moved into a `legacy/` folder.

Players who have the old version open get the new one after one more reload.

## One-time store setup (Brandon's hands)

| Store | Sign up | Cost | Before a paid app can go live |
|---|---|---|---|
| Apple | developer.apple.com/programs | $99 a year | Sign the **Paid Apps agreement**, add tax and bank info, enroll in the **App Store Small Business Program** (15% instead of 30%). |
| Google Play | play.google.com/console | $25 once | Identity verification and a **payments profile**. New personal accounts must run a **closed test with at least 12 testers for 14 days in a row** before going public. Google takes 15%. |
| Steam | partner.steamgames.com | $100 per game, paid back after $1,000 in sales | Tax and bank info, then **30 days** after paying before release, and a "Coming soon" page for at least 2 weeks. Steam takes 30%. |

Also plan for:
- **EU trader status.** Apple and Google require anyone selling paid apps in the EU to show an address, phone and email on the store page. A PO box or virtual address works, or leave the EU out at launch.
- **Support contact.** A dedicated email address keeps your personal one private.
- **The name.** The product name is **"Shidoku: Shiba Puzzle"** everywhere it fits: store listings, the website title, desktop window titles and the share text. "Shidoku" on its own is already taken on the App Store and is a common term for 4×4 sudoku. Under the app icon (iPhone and Android home screens, browser installs) it shows as **"Shidoku"**, because labels there get cut off after about 12 characters. Enter the full name when creating each store listing.
- **App ID** `com.cyborgshadow.shidoku`. It's permanent once the first build is uploaded.

## Do I need a Mac?

No. Apple builds need macOS, but the repo is public, so GitHub's macOS machines are free. The **Build** workflow already compiles the iOS app on one. Once the Apple account exists, add an App Store Connect API key and signing certificate as repo secrets and the workflow can upload to TestFlight (next step to set up).

## Store listing checklist

- **Icons:** generated for every platform from `app/assets/icon/icon.png` (1024×1024).
- **Privacy policy:** https://cyborgshadow.github.io/shidoku/privacy.html
- **Terms of service:** https://cyborgshadow.github.io/shidoku/terms.html (both linked at the bottom of the in-game menu)
- **Privacy answers:** Apple "Data Not Collected"; Google Data safety "No data collected or shared"; no ads. The app makes no network requests at all; even the web version serves its own fonts and renderer.
- **Age rating:** all "none", which gives 4+ / Everyone.
- **Screenshots:** Apple iPhone 6.9" (1320×2868) and iPad 13" (2064×2752); Google at least 2 phone shots, a 512×512 icon and a 1024×500 feature graphic; Steam at least 5 at 1920×1080 plus capsule art (header 920×430, small 462×174, main 1232×706, vertical 748×896, library 600×900, library hero 3840×1240, logo).

## Shipping an update

1. Change the code in `app/lib/` and run the checks:
   ```sh
   cd app
   flutter analyze
   flutter test            # parity, layout on 11 screen sizes with text up to 200%, sounds
   SHOTS=1 flutter test test/layout_test.dart --update-goldens   # optional screenshots in test/goldens/
   ```
2. **Web:** merge to `main`. The **Deploy web** workflow publishes it, and anyone with the game open sees "A new version of Shidoku is ready. Tap to update."
3. **Stores:** bump `version:` in `app/pubspec.yaml` (for example `1.0.1+2`; the number after `+` must go up on every upload), then tag the commit `v1.0.1`. The **Build** workflow makes the Android bundle, iOS build and Steam folders.
4. **Google Play:** upload the signed `.aab` to a testing track, then promote to production.
5. **Apple:** upload the build to App Store Connect and submit for review.
6. **Steam:** upload the Windows folder (and Linux and Mac) with SteamPipe, then set the build live in Steamworks.

## Puzzle engine changes

If the engine ever changes on purpose, regenerate the fixture from the original web game with `node tool/make_parity_fixture.js ../index.html test/fixtures/parity_data.dart`, or, once the original is retired, accept that saved in-progress puzzles from older versions may not match.
