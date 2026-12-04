# Qwen3 directly inside Moew Keyboard

The Apple Foundation Models implementation has been replaced by Qwen3-0.6B Q4_K_M, using the llama.cpp C API from the pinned llama.rn native framework. No React Native runtime is loaded in the extension. No Apple model, cloud API, background main-app service, or Full Access is used.

## Use and build

Open the WindowMoew screen in the PocketPal-based app and tap **Download Qwen (462 MB)**. The containing app downloads the pinned GGUF, shows progress, checks its SHA-256, and only then moves it into the `group.com.windowmoew.models` shared container. The keyboard reads that verified copy and does not make its own network request. The source ZIP excludes weights and dependencies. `scripts/fetch-keyboard-model.py` remains available for developers who prefer bundling the 484,220,320-byte file during a build. Model and runtime notices are in `ios/Models/`.

For a device build, enable the same App Group (`group.com.windowmoew.models`) for the app and `MoewKeyboard` in Xcode Signing & Capabilities. Without it, the app explains the configuration problem instead of installing an inaccessible model.

The keyboard starts compact: **Options ▸** and **Ask Qwen · offline** stay above the keys. The cat stays visible and animates in both states. Options expands/collapses only the Qwen reply, Insert reply, and Clear/Stop controls. With options collapsed, the cat is centered above the keys. Ask Qwen automatically expands the panel before generating. Collapsing during generation cancels it; completed replies remain available when reopened until the text context changes.

Install the keyboard in iPhone Settings. Type a question in a supported host field or select text, then tap **Ask Qwen · offline**. Read the response above the keys. **Insert reply** inserts at the unchanged cursor or replaces an unchanged selection; it never presses Send. **Clear/Stop** cancels and clears. Normal typing remains available when the model cannot run.

## Petting

Tap the cat or stroke it sideways to show happy eyes, a stronger blush, floating hearts, and a Purr label. A soft haptic is requested on supported hardware. Petting never inserts text or calls Qwen, and works with Options collapsed or expanded. Repeated gestures are throttled and heart particles are capped. Reduce Motion suppresses floating hearts while retaining the expression and label. The main-app CSS cat supports taps and accessible activation as well.

## Runtime bounds

- CPU only, two threads, memory-mapped weights, no tensor repacking or GPU offload.
- Fresh model/context per request, released after completion or cancellation; a serial queue prevents simultaneous model allocations.
- 512-token context, batches of 32, at most 384 input tokens and 80 output tokens.
- Selected text takes priority (first 300 characters), otherwise last 300 characters before the cursor. Inputs exceeding the token budget produce a short-input error. This is not access to an entire chat.
- Qwen3 non-thinking chat-template suffix. Replies may be cut short at the output limit.
- Cancellation on typing, host-context change, keyboard dismissal, memory warning, or Stop. Before inserting a response, the document identifier and cursor context must still match.
- No host text or generated text is saved or logged by the keyboard. Diagnostics contain memory numbers only.

## Actual test results

On iPhone 17 Pro **Simulator**, iOS 26.0, a real model request from the keyboard returned:

Input: `I finished my project today.`

Reply: `I'm glad to hear you finished your project today!`

The reply appeared inside the keyboard. Insert reply added it to the host text field. A subsequent cancellation returned to the ready state and discarded the pending reply. Screenshot: `qwen-keyboard.png`.

The first successful run sampled a peak process physical footprint of **171.0 MiB**, falling to **65.8 MiB** after releasing model/context. A warm run sampled **148.0 MiB**, falling to **65.1 MiB**. These are sampled Simulator process-footprint numbers, not continuous peak measurements, device measurements, or total resident mapped-weight size.

`os_proc_available_memory()` returned 0 on Simulator, so the admission check is skipped there. On real iPhones it remains enabled and refuses to load if reported remaining process memory is below **192 MiB**. This conservative threshold is an experimental guard, not a guarantee against OS termination. No physical iPhone has been tested. Many keyboard memory limits may make this model unusable; Simulator success does not establish device feasibility.

## Device acceptance check

Use a provisioned build on the actual iPhone. Keep Full Access disabled. In Airplane Mode, ask in Notes and another host app; record whether admission succeeds, responsiveness, process memory and any termination. Check selection replacement, Stop, field switching, and repeated requests. Do not disable the memory check to make a low-memory device appear supported.

Secure/password fields, some phone-number fields, and apps rejecting third-party keyboards remain excluded. Chinese text can be provided by a host field/selection, but this keyboard still lacks Pinyin composition.

## Sources

- [Qwen model and non-thinking mode](https://huggingface.co/Qwen/Qwen3-0.6B)
- [Quantized model](https://huggingface.co/bartowski/Qwen_Qwen3-0.6B-GGUF)
- [Apple keyboard memory guidance](https://developer.apple.com/documentation/uikit/creating-a-custom-keyboard)
