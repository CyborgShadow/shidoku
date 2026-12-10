# Releasing Shidoku

Shidoku ships in four places from this one repo:

| Where | What it is | Built with | How it updates |
|---|---|---|---|
| Web (free) | `index.html` + `sw.js` at the repo root, on GitHub Pages | nothing to build | push to `main` |
| Google Play ($0.99) | Android app | Capacitor 8 (`android/`) | upload a new `.aab` |
| Apple App Store ($0.99) | iPhone/iPad app | Capacitor 8 (`ios/`) | upload a new build, ~1 day review |
| Steam ($0.99) | Windows, Linux (Steam Deck) and Mac app | Electron (`electron/`) | upload with SteamPipe, no review for updates |

All four run the same `index.html`. `npm run build:web` copies the game into `www/`, which the store builds package. The store builds leave out `sw.js` because their store handles updates.

## One-time setup (Brandon's hands)

| Store | Sign up | Cost | Before a paid app can go live |
|---|---|---|---|
| Apple | developer.apple.com/programs | $99 a year | Sign the **Paid Apps agreement** and add tax and bank info in App Store Connect. Enroll in the **App Store Small Business Program** so Apple takes 15% instead of 30%. |
| Google Play | play.google.com/console | $25 once | Identity verification, then a **payments profile** (needed to charge money). New personal accounts must run a **closed test with at least 12 testers for 14 days in a row** before they can publish to production, so start this early. Google takes 15%. |
| Steam | partner.steamgames.com | $100 per game (Steam Direct fee, paid back once the game earns $1,000) | Tax and bank info, then **30 days** must pass after paying the fee before release, and the store page must show as "Coming soon" for at least 2 weeks. Valve reviews the store page and the first build (a few days each). Steam takes 30%. |

At $0.99 you keep roughly $0.84 a sale on Apple and Google (15% cut) and about $0.69 on Steam, before taxes.

**App ID:** `com.cyborgshadow.shidoku` (in `capacitor.config.json` and `package.json`). It can still be changed now, but it is permanent once the first build is uploaded to Apple or Google.

## Do I need a Mac?

Apple only accepts builds made with Xcode on macOS. Two ways around owning one:

1. **GitHub Actions (recommended).** The repo is public, so macOS build machines are free. The `Store builds` workflow already compiles the iOS app on one. Once the Apple account exists, add an App Store Connect API key as repo secrets and the workflow can sign and upload to TestFlight too (next step to build).
2. **Rent a Mac by the hour** (for example MacinCloud) for the first upload, if you would rather click through Xcode once.

Android and Steam builds work on Windows. You only need Android Studio if you want to run the app on a phone from your PC; the workflow builds the `.aab` without it.

## Store listing checklist

- **Icon:** `build/icon.png` (1024×1024). Android and iOS icons and splash screens are generated from `assets/` with `npx @capacitor/assets generate` and are already committed.
- **Privacy policy URL:** https://cyborgshadow.github.io/shidoku/privacy.html (also linked at the bottom of the in-game menu, which Apple requires).
- **Privacy answers:** Apple "Data Not Collected"; Google Data safety "No data collected or shared"; no ads.
- **Age rating:** fill in each questionnaire (Apple, Google's IARC, Steam content survey). Everything is "none", so it should come out as 4+ / Everyone.
- **Screenshots:**
  - Apple: iPhone 6.9" (1320×2868) and, if iPad stays enabled, iPad 13" (2064×2752).
  - Google: at least 2 phone screenshots, a 512×512 icon, and a 1024×500 feature graphic.
  - Steam: at least 5 screenshots at 1920×1080, plus capsule art (header 920×430, small 462×174, main 1232×706, vertical 748×896, library 600×900, library hero 3840×1240, logo). A short trailer helps but is optional.
- **Support URL:** https://github.com/CyborgShadow/shidoku/issues, or a dedicated email address if you would rather.
- **Description:** start from the README, in American English.

## Shipping an update

1. Change `index.html` and test it (`python3 tools/layout_test.py ...` must report 0 issues).
2. **Web:** bump `CACHE` in `sw.js` (e.g. `shidoku-v10` to `shidoku-v11`), commit, push to `main`. Players get the new version on their next normal load. Anyone with the game already open sees a "new version is ready, tap to update" button.
3. **Store builds:** bump the version in three places, then tag the commit `vX.Y.Z` to trigger the `Store builds` workflow:
   - `package.json` `version` (Steam builds)
   - `android/app/build.gradle` `versionCode` (+1 every upload) and `versionName`
   - Xcode: the App target's Version and Build (`MARKETING_VERSION`, `CURRENT_PROJECT_VERSION`)
4. **Google Play:** upload the signed `.aab` to a testing track, then promote to production. Usually live within hours.
5. **Apple:** upload the build to App Store Connect (Xcode Organizer or the workflow), submit for review. Usually live in about a day.
6. **Steam:** upload `dist/win-unpacked` (and the Linux and Mac folders) with SteamPipe (`steamcmd` + an app build script), then set the build live on the default branch in Steamworks. No review for updates.

## Local commands

```sh
npm ci                  # once
npm run desktop         # run the Steam/desktop version in a window
npm run dist:win        # Steam build folder for Windows in dist/win-unpacked
npm run android         # sync and open in Android Studio
npm run ios             # sync and open in Xcode (Mac only)
```
