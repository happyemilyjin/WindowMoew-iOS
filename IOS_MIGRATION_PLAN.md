# WindowMoew iOS migration plan

Status: development prototype implemented. Both iOS projects build for Simulator, the native keyboard accepts input, and the PocketPal-based app has generated a real local-model response. See `docs/VALIDATION.md` for verification and remaining device/release checks.

## Evidence

The actual ZIP was supplied at `/Users/yhr/Downloads/WindowMoew.zip`. Its root source files are preserved in `desktop-reference/`. The cat is CSS geometry, with 100 ms paw feedback and 120 ms key highlights. `preload.js` is 342 bytes, `main.js` is 10,103 bytes, and `index.html` is 19,453 bytes. The old conversation's approximate file sizes are superseded by this inventory. No audio playback exists in the inspected code.

See `docs/SOURCE_REVIEW.md` for the concrete migration map.

## Architecture and release roadmap

Use a PocketPal-derived React Native containing app for local AI, with a native UIKit keyboard extension. This follows the final direction in the linked conversation. The pinned revision and build requirements are recorded in README.md.

The keyboard owns input, cat animation, and lightweight behavior rules. The containing app owns model import/loading, inference, persona, settings, and an explicit writing workspace. A later shared App Group can store small preferences and opt-in aggregate statistics; this prototype does not implement it. It is storage, not a background inference service: the main app may be suspended or terminated.

Downloaded GGUF AI runs in the foreground containing app. An experimental offline keyboard path now runs Qwen3-0.6B directly using llama.cpp; see `docs/OFFLINE_KEYBOARD.md`. The app explicitly downloads, SHA-256 verifies, and stores that model in an App Group the keyboard can read. Do not promise automatic AI replies while typing in another app. Do not depend on launching the containing app from a keyboard or silently reading the host application's identity. Basic keyboard input and animation must work without Full Access. Do not persist typed text by default.

## Build sequence and acceptance criteria

1. **Inspect the Electron source.** Obtain the folder, repository, or ZIP. Read its instructions and package manifest; map actual input events, assets, animation states, sounds, settings, and licenses. Run its existing checks. Produce a file-by-file migration map without modifying synced reference files.
2. **Establish the iOS base.** Pin an upstream PocketPal revision, preserve required notices, and verify the unmodified iOS build. Add WindowMoew branding/persona and a native keyboard target. Configure matching bundle identifiers and App Group entitlements.
3. **Port the cat and keyboard.** Translate the original HTML/CSS geometry into native drawing/views, matching its proportions and colors after inspecting index.html. Preserve the reported left-hand mapping (1–5, q–t, a–g, z–v), 100 ms paw feedback, blinking, highlights, and music-note animation after source verification; adapt mouse interaction to touch. Implement alphabet/numeric layouts, shift, delete, space, return, and the system keyboard switch key. Test repeated input, Unicode deletion, appearance, rotation, and host field traits. Keep per-keystroke work bounded and independent of inference. Validate a standalone keyboard prototype before connecting AI.
4. **Add settings and onboarding.** Character preview, animation/sound controls, keyboard installation instructions, and a clear explanation of optional Full Access. Verify behavior with access both disabled and enabled. Avoid storing text in preferences, telemetry, or logs.
5. **Integrate foreground local AI.** Configure Moew's brief, supportive persona through the verified upstream APIs. Implement model selection/import, load/error states, cancellation, generation limits, and response-to-expression mapping. Test offline use and app lifecycle transitions. Do not label a canned response as AI.
6. **Validate and deliver.** Build the app and embedded extension for Simulator, test the keyboard in several host apps, and exercise a physical iPhone for memory, Metal inference, heat, and responsiveness. A signed device build requires the user's development team and provisioning. Record actual commands/results and distinguish compiled, simulated, and device-tested behavior.

## Migration mapping

| Desktop element | iOS destination |
|---|---|
| main.js window/tray management | Containing-app lifecycle and settings |
| uiohook-napi global input | Keyboard-owned taps via UIInputViewController |
| preload.js IPC | Native module/preferences interfaces where required |
| HTML/CSS renderer | Native keyboard pet geometry and React Native main-app character views |
| Animation state logic | Small native state machine |
| PNG/SVG/audio files | Converted/bundled assets after license and format checks |
| Always-on-top transparent window | Cat area inside the custom keyboard |

Defer Live Activities and speech. Embedded Qwen3 GGUF inference now works in the Simulator keyboard; its measured memory footprint still requires real-device feasibility testing. The Apple-model path has been removed.

## Primary references

- [Apple: Creating a custom keyboard](https://developer.apple.com/documentation/uikit/creating-a-custom-keyboard)
- [Apple: Configuring open access](https://developer.apple.com/documentation/uikit/configuring-open-access-for-a-custom-keyboard)
- [Apple: Extension shared containers and frameworks](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/ExtensionScenarios.html)
- [PocketPal source](https://github.com/a-ghorbani/pocketpal-ai)

The original source is now available. Remaining release work includes physical-device inference/performance tests, signing, App Group preferences, expanded keyboard behavior, and complete branding.
