# WindowMoew for iPhone

The WindowMoew cat on iPhone. It lives in an app and inside its own keyboard: pick a coat, pet it, and then type anywhere while it types along with you. It can also talk back, using a small language model that runs on the phone itself.

![WindowMoew](docs/title.png)

The Mac version, which floats above every window, is here: [WindowMoew-desktop](https://github.com/happyemilyjin/WindowMoew-desktop).

<p>
  <img src="docs/pet-keyboard.png" width="260" alt="Petting the cat on the keyboard">
  <img src="docs/keyboard.png" width="260" alt="The Moew keyboard">
  <img src="docs/qwen-keyboard.png" width="260" alt="The cat replying inside the keyboard">
</p>

## What it does

- **A keyboard with a cat in it.** It has an English keyboard with letter, number and symbol layouts, shift, repeat-delete and the globe key. The cat taps the paw on the side of each key you press, and the matching mini key lights up.
- **Petting.** Tap or stroke the cat. Its eyes go happy, it blushes, hearts float up, and you feel a soft haptic purr. This needs no AI model.
- **Ten coats.** Black, White, Calico, Ragdoll, American Shorthair, Exotic Shorthair, Tonkinese, Cornish Rex, Siamese and Abyssinian. All are painted onto the same drawing in code, the same way the Mac app does it.
- **It talks back, offline.**
  - In the app, **Ask Moew** sends your draft to a local model through llama.rn and gets a short reply in the cat's voice.
  - Inside the keyboard, an experimental Qwen3-0.6B runtime can reply without leaving the keyboard.
  - The app downloads the model only when you tap its download button. The keyboard has no network access, does not ask for Full Access, and does not save what you type.

## Two ways to open it

| Project | Scheme | What it is |
| --- | --- | --- |
| `mobile/ios/PocketPal.xcworkspace` | **PocketPal** | The full app, installed as **WindowMoew**, with the Moew screen, local models and the keyboard |
| `ios/WindowMoew.xcodeproj` | **WindowMoew** | A lightweight app plus keyboard that builds without React Native. Its keyboard includes the experimental Qwen3 runtime |

Both share `ios/Shared/` and `ios/Keyboard/`, so keep the folder structure intact.

## Build on a Mac

**For the full app you need:**

- Xcode with the iOS SDK
- Node 22.21 or newer
- Yarn 1.22.22
- CocoaPods

XcodeGen is only needed if you regenerate the lightweight project from `ios/project.yml`.

```sh
git clone https://github.com/happyemilyjin/WindowMoew-iOS.git
cd WindowMoew-iOS/mobile
cp .env.windowmoew.example .env
cp ios/Config/Env.xcconfig.example ios/Config/Env.xcconfig
yarn install --frozen-lockfile
pod install --project-directory=ios
open ios/PocketPal.xcworkspace
```

If you installed dependencies with `--ignore-scripts`, run these before `pod install`:

```sh
node node_modules/llama.rn/install/download-native-artifacts.js
node node_modules/patch-package/index.js
node scripts/fix-phonemize-hermes.cjs
```

**For a Simulator build without Metro:**

```sh
xcodebuild -workspace ios/PocketPal.xcworkspace -scheme PocketPal \
  -configuration Debug -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath ios/build CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- FORCE_BUNDLING=1 build
```

**To install on your own iPhone:**

1. Choose your Apple development team for both the app target and the keyboard target, and use bundle IDs registered to that team.
2. In **Signing & Capabilities**, add **App Groups** to both targets and turn on `group.com.windowmoew.models`. This lets the app put the downloaded model where the keyboard can read it.

The model is not bundled. The app downloads and checks the pinned Qwen3 model itself. Run `python3 scripts/fetch-keyboard-model.py` from the repo root only if you want to build the model into the app.

## Turn on the keyboard

1. Open WindowMoew once. Pick a coat and pet the cat.
2. On the iPhone, go to **Settings → General → Keyboard → Keyboards → Add New Keyboard → WindowMoew**.
3. In any text field, hold the globe key and choose **Moew**.

Password fields and apps that don't allow custom keyboards will still use the system keyboard.

## Status

This is a development build. These are not done yet:

- Chinese/Pinyin input
- predictive text and swipe typing
- shared settings between the app and keyboard

Some screens still carry PocketPal branding. The keyboard model works in the Simulator, but it has not been fully tested on real devices. For details, see:

- [`docs/VALIDATION.md`](docs/VALIDATION.md): what has been tested
- [`docs/OFFLINE_KEYBOARD.md`](docs/OFFLINE_KEYBOARD.md): the keyboard model
- [`docs/SOURCE_REVIEW.md`](docs/SOURCE_REVIEW.md): the source map

## Credits

- **App base:** the full app is a fork of [PocketPal AI](https://github.com/a-ghorbani/pocketpal-ai) at commit `6cf3944a47a196d2a68b1ba05d2534bd0ec20dd5` (version 1.17.3). Its MIT licence is in `mobile/LICENSE`.
- **On-device AI:** llama.cpp, llama.rn and Qwen. Their licences are in `ios/Models/`. Model weights are not included in this repo.
- **Cat art:** the drawings were made with an AI image model.
- **Code:** most of it was written with Claude Code, an AI coding agent. The design and taste decisions are mine.

`desktop-reference/` keeps the original Electron files that the port started from.

Contact: happyemilyjin@gmail.com
