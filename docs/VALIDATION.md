# Validation

## Completed

- Inspected all core Electron source files from the supplied ZIP.
- Native demo and embedded keyboard: Xcode Simulator build succeeded for arm64 and x86_64, with code signing disabled.
- Installed and launched on iPhone 17 Pro Simulator, iOS 26.0.
- Enabled Moew in Simulator Settings; visually checked its alphabet and numeric layouts.
- Actual extension taps produced `G`, then `Gi`; backspace returned `G`; numeric input produced `G1`.
- Standalone Swift checks passed for original left/right mapping, uppercase normalization, space/both paws, repeat timing, and delete.
- PocketPal fork: TypeScript checking passed; Moew-specific lint checking passed.
- Nine Moew JSON response-validation tests passed. The focused Jest run uses `--coverage=false`; this does not represent a full upstream test-suite or coverage pass.

- Verified the Hermes packaging fix preserves all 109,225 English dictionary entries and six representative phonemizer outputs compared with the pristine dependency.

- Integrated PocketPal-based app and embedded MoewKeyboard: Xcode Debug Simulator build succeeded, including a bundled JavaScript payload.
- Local Simulator signing succeeded and resolved the keychain-entitlement errors seen in the unsigned build.
- Full app launches without a Metro development server; Moew screen and model manager render.

- Real local inference passed with official Qwen2.5-0.5B-Instruct Q4_K_M on the Simulator: input `I finished my project today.` produced mood `calm` and message `Great news! You've done it!`.
- Classic chat-template mode plus JSON-schema sampling avoids the experimental Jinja wrapper/parser failures observed with this dependency revision. Reactions remain strictly validated.
- Prompt stays visible above the custom keyboard; tapping Ask dismisses the keyboard.
- Temporary response logging was removed from the final source.

## Not yet verified

- Physical iPhone installation, provisioning, memory/thermal behavior, and Metal performance.
- Full upstream PocketPal regression suite, App Store readiness, accessibility audit, and all host-app keyboard combinations.
- App Group settings/statistics: not implemented yet.

Screenshots: `prototype.png`, `keyboard.png`, `local-ai.png`.

## Qwen3 keyboard addition (supersedes the Apple-model experiment)

- Native and integrated app Simulator builds succeeded with Qwen3 bundled in the keyboard.
- Pinned GGUF checksum verified; inference uses CPU with a 512-token context and 80-token output limit.
- Real Qwen3 response displayed inside the keyboard, inserted into a host text field, and a follow-up request cancelled.
- Sampled Simulator peak footprint: 171.0 MiB on the first successful run; 65.8 MiB after freeing the model. These numbers do not establish real-device feasibility.
- Physical iPhone validation remains outstanding. A device-only admission check may refuse generation due to the keyboard's memory allowance.
- The Apple Foundation Models dependency/code path has been removed. See `OFFLINE_KEYBOARD.md` and `qwen-keyboard.png`.

## Collapsible keyboard options

- Compact mode retains the centered animated cat, normal typing, Options, and Ask Qwen; expanded mode adds the reply, Insert reply, and Clear/Stop controls beside/below the cat.
- Simulator checks passed for collapse/expand and Ask Qwen automatically opening the panel and returning `Hello! Moew is here!`.
- Screenshots: `keyboard-collapsed.png`, `keyboard-expanded.png`.

- Follow-up: cat remains visible and centered with Options collapsed; expanded layout also visually checked. Both Simulator builds pass.

## Pet interaction

- Simulator tap checks passed for the native preview, collapsed keyboard cat, and main-app CSS cat. Happy expression and Purr/heart feedback appeared. Keyboard petting left the host text unchanged.
- Both Simulator builds and the changed TypeScript file's lint check pass.
- Native sideways-stroke handling, accessible activation, reduced-motion handling, bounded particles, and haptic requests are implemented. Physical haptic feedback remains unverified on Simulator.
- Screenshot: `pet-keyboard.png`.

## Original ZIP effects comparison

- Confirmed `main.js`, `preload.js`, and `index.html` in `desktop-reference` exactly match the user-provided ZIP.
- Native build passed after restoring the miniature key layout, paw rotation, random colorful notes, original blink schedule, and touch mouse indicators.
- Paw state checks passed for left/right/space/repeated taps/delete, return-to-enter normalization, and mouse feedback without changing the key highlight.
- Inspected the native layout in iPhone 17 Pro Simulator. Original desktop system-wide mouse hooks are represented by local touch controls on iOS.
- Full PocketPal build passed; Simulator visual check confirmed the three touch mouse indicators are visible after removing the prior hidden style. Physical-device behavior remains unverified.

## Mouse controls removed

Per the user’s follow-up, removed all three mouse indicators and their touch handlers from the native view and main-app HTML. The prior mouse-control checks above describe the earlier revision. Cat petting, typing effects, and collapsible Qwen options are retained. Native build and extracted HTML script syntax check passed.
Full app build also passed; both updated apps installed in Simulator.

## In-app Qwen download

- Both WindowMoew surfaces show a **Download Qwen (462 MB)** action, download progress, cancellation, and a ready state: the lightweight SwiftUI demo and the installable PocketPal-based app.
- Simulator checks confirmed real Hugging Face downloads begin and report progress in both surfaces. The tests were cancelled; no model was installed.
- The downloaded file is SHA-256 checked before it is atomically moved to the shared App Group model path. Both app and keyboard now declare `group.com.windowmoew.models`; enable that group for both targets with your own Apple development team before installing on a real iPhone.
- Native and full PocketPal Simulator builds succeeded after the shared-store change. Physical-device download and keyboard inference remain unverified.
