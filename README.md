# WindowMoew for iOS

An iOS port of the supplied Electron cat, with a native custom keyboard and a PocketPal-based local AI app.

## Two install packs

These are separate. Install one, or both.

- **iOS:** `WindowMoew-iOS.zip`. Unzip it, then open `mobile/ios/PocketPal.xcworkspace` in Xcode. The build steps are in “Build on a Mac” below.
- **Electron:** `WindowMoew-Electron.zip`. On a Mac, double-click `Start WindowMoew.command` or `WindowPet Launcher.app`. On Windows, double-click `Start WindowMoew.bat`. That pack is the desktop app from the original zip, without saved user data.

## Open the project

- **Full app:** `mobile/ios/PocketPal.xcworkspace`, scheme **PocketPal**. The installed app is named **WindowMoew**. This includes the native MoewKeyboard target.
- **Lightweight keyboard demo:** `ios/WindowMoew.xcodeproj`, scheme **WindowMoew**. This builds independently of React Native; its keyboard includes the experimental Qwen3 CPU runtime.
- **Original source:** `desktop-reference/`, extracted unchanged from the supplied ZIP. Bundled desktop applications, node_modules, and user-data were not imported.

The workspace and the demo share `ios/Shared/` and `ios/Keyboard/`; keep the directory structure intact.

## Implemented

- Pet the cat by tapping: happy eyes, blush, hearts, and a Purr label. Native cats also support sideways strokes and soft haptic feedback. Petting works with keyboard Options collapsed and needs no AI model.
- Native cat geometry adapted from the original CSS, paw feedback, blinking, floating notes, and miniature key highlights.
- Collapsible keyboard options, with the animated cat and Ask Qwen button always visible; Ask Qwen expands the reply panel automatically.
- English keyboard with alphabet, numeric and symbol layouts, shift, space, return, repeat-delete, and system keyboard switching.
- No keyboard network access, Full Access request, or typed-text storage. The containing app may download Qwen when you explicitly tap its download button.
- A WindowMoew screen in PocketPal, preserving the original CSS character in an offline WebView.
- Explicit **Ask Moew** requests through PocketPal's loaded local llama.rn context, a short cat persona, constrained JSON reactions, response validation, expression mapping, cancellation, and app-background cancellation.
- Experimental offline Qwen3-0.6B replies directly inside the keyboard, with CPU inference, bounded context, cancellation, memory admission checks, and explicit insertion. WindowMoew can download the verified 462 MB model in-app into shared storage for the keyboard. Real-device feasibility is not established.
- Existing PocketPal model import/download/loading UI. No model is bundled in the app.

## Build on a Mac

Xcode with iOS SDK, Node 22.21+, Yarn 1.22.22, and CocoaPods are required for the full app. Both targets now use the llama.rn native framework; install the mobile dependencies first. XcodeGen is needed to regenerate the native demo project.

```sh
cd mobile
cp .env.windowmoew.example .env
cp ios/Config/Env.xcconfig.example ios/Config/Env.xcconfig
yarn install --frozen-lockfile
pod install --project-directory=ios
```

If dependencies were installed with `--ignore-scripts`, run the llama.rn native artifact downloader and patch-package before `pod install`:

```sh
node node_modules/llama.rn/install/download-native-artifacts.js
node node_modules/patch-package/index.js
node scripts/fix-phonemize-hermes.cjs
```

The app can download and verify the pinned Qwen3 model itself. `python3 scripts/fetch-keyboard-model.py` remains useful only when you want to bundle the 484 MB model while building.

The checked-in Xcode project already contains the keyboard target. `scripts/integrate_keyboard.rb` can recreate the integration using Ruby's `xcodeproj` gem. It is idempotent; run it after any operation that regenerates the upstream project.

For a standalone Simulator build (without a Metro server):

```sh
xcodebuild -workspace ios/PocketPal.xcworkspace -scheme PocketPal \
  -configuration Debug -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath ios/build CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- FORCE_BUNDLING=1 build
```

For device installation, select your Apple development team for both app and keyboard targets and use bundle IDs registered to that team. In **Signing & Capabilities**, add **App Groups** to both targets and enable `group.com.windowmoew.models`; it lets the app place a verified model where the keyboard can read it. The full app retains upstream memory capabilities; provisioning and real-device testing are still required.

## Use

1. Open WindowMoew. Finish or skip the upstream onboarding, then choose **WindowMoew** from the sidebar if necessary.
2. In **Models**, import/download a compatible GGUF and load it. Return to WindowMoew, enter a draft, and tap **Ask Moew**. The draft and response on this screen stay in memory and are not added to chat history.
3. In iPhone Settings, open General → Keyboard → Keyboards → Add New Keyboard → WindowMoew. Hold the globe button in a text field to select Moew.

PocketPal/GGUF AI runs in the foreground main app. The keyboard now runs an experimental Qwen3 model directly; see `docs/OFFLINE_KEYBOARD.md` for requirements and verification status. Password fields and apps that disallow custom keyboards use the system keyboard.

## Scope and remaining work

This is a development build. It does not implement Chinese/Pinyin composition, predictive text, swipe typing, shared App Group settings/statistics, Live Activities, or cat speech. Those remain separate follow-up stages. Some screens still carry upstream PocketPal branding and optional service features; the fork is not yet a release-ready reskin. Firebase setup is optional, and upstream private service credentials are not included.

See `docs/VALIDATION.md` for actual verification status and `docs/SOURCE_REVIEW.md` for the source migration map.

## Attribution

PocketPal is retained at commit `6cf3944a47a196d2a68b1ba05d2534bd0ec20dd5` (package version 1.17.3). Its MIT license remains at `mobile/LICENSE`. The supplied Electron package declares MIT; its original files and author metadata are preserved. Model weights have separate licenses and are not included in distributable source packages.
