# Source inspection and migration

Inspected the actual `/Users/yhr/Downloads/WindowMoew.zip`, not only the previous conversation. Seven root files were extracted to `desktop-reference/` without executing the included desktop binaries or dependencies.

| Original | Finding | iOS implementation |
|---|---|---|
| `main.js` (10,103 bytes) | Electron window, tray, opacity/resize, global keyboard/mouse via uiohook-napi | Native keyboard target; desktop window/tray APIs omitted from mobile |
| `preload.js` (342 bytes) | Two exposed IPC helpers | Direct UIKit input through UITextDocumentProxy |
| `index.html` (19,453 bytes) | CSS cat/desk/keys/mouse, blink, 100 ms paws, 120 ms highlights | `ios/Shared/MoewView.swift`, `PawState.swift`; original CSS adapted for main app in `mobile/src/moew/catHtml.ts` |
| `package.json` | Electron 27; active uiohook-napi plus obsolete iohook dependency/rebuild command | Separate iOS dependencies; desktop reference preserved |
| `icon.png`, `iconL.png` | App/tray images, not cat sprites | Preserved as reference; not mistaken for animation frames |

The desktop project has no audio playback code. Floating musical notes are visual effects. Left-paw keys are `12345qwertasdfgzxcv`; B is a right-paw key, and space presses both paws. The native state machine keeps this mapping and extends its deadline on repeated taps to avoid stale timer resets.

The native drawing follows the original proportions but is an adaptation, not a pixel-identical HTML renderer. The main app retains the original CSS geometry in a local WebView with desktop IPC removed and a restrictive content security policy.

PocketPal's existing React Native model management and llama.rn context are reused. Moew doesn't contact a separately installed PocketPal app. A validated JSON mood selects a bounded visual reaction; generated text never executes as code. The containing app supports PocketPal models; the keyboard now also has experimental bundled Qwen3 inference. No typed-text queue is persisted by the keyboard.

## Original effects restored on mobile

Rechecked the ZIP against the preserved desktop sources byte-for-byte. Native keyboard feedback now includes the original seven-row miniature layout (including delete/return), ±20° paw rotation with 10-point movement, 100 ms paw/120 ms key timing, six randomly colored rotating musical-note symbols, and a 20% blink chance every three seconds. The native view retains bounded particle counts and respects Reduce Motion for rotating/floating effects.

Mouse indicators and touch mouse controls are omitted from both mobile renderers at the user’s request. Hearts and “Purr” remain an additional petting interaction, not a feature found in the original ZIP. Musical notes remain visual, with no sound recording added.
