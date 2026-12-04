import SwiftUI

@main
struct WindowMoewApp: App {
    var body: some Scene { WindowGroup { HomeView() } }
}
struct CatPreview: UIViewRepresentable {
    let lastKey: String
    let revision: Int
    func makeUIView(context: Context) -> MoewView { MoewView() }
    func updateUIView(_ view: MoewView, context: Context) { if revision > 0 { view.press(lastKey) } }
}
struct HomeView: View {
    @State private var text = ""
    @State private var lastKey = ""
    @State private var revision = 0
    @StateObject private var qwen = QwenDownloadController()
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text("A little company.\nEvery keystroke.")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                    Text("Meet Moew, your keyboard companion.")
                        .foregroundStyle(.secondary)
                    CatPreview(lastKey: lastKey, revision: revision)
                        .frame(maxWidth: .infinity).frame(height: 250)
                        .background(Color(red: 0.95, green: 0.93, blue: 0.88), in: RoundedRectangle(cornerRadius: 24))
                    TextField("Type something for Moew…", text: $text, axis: .vertical)
                        .textFieldStyle(.roundedBorder).lineLimit(3...5)
                        .onChange(of: text) { old, new in
                            lastKey = new.count < old.count ? "backspace" : String(new.last ?? " ")
                            revision += 1
                        }
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Invite Moew into your keyboard", systemImage: "keyboard")
                            .font(.headline)
                        Text("Open Settings → General → Keyboard → Keyboards → Add New Keyboard → Moew. Then hold the globe key while typing and choose Moew.")
                        Text("Typing and cat animations work without Full Access. This prototype does not save or send what you type.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    .padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
                    keyboardModels
                }.padding(24)
            }.navigationTitle("WindowMoew").navigationBarTitleDisplayMode(.inline)
    }.tint(Color(red: 0.35, green: 0.42, blue: 0.28))
    }

    private var keyboardModels: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Models for your keyboard", systemImage: "arrow.down.circle")
                .font(.headline)
            Text("Ask Moew uses the best downloaded model that fits the memory iOS gives the keyboard. SmolLM2 is the one that works when Qwen3 does not.")
                .font(.footnote).foregroundStyle(.secondary)
            ForEach([MoewModelStore.smol, MoewModelStore.qwen]) { model in
                VStack(alignment: .leading, spacing: 6) {
                    Text(model.title).font(.subheadline.weight(.semibold))
                    Text("\(model.summary) \(model.megabytes) MB.")
                        .font(.footnote).foregroundStyle(.secondary)
                    if qwen.downloadingId == model.id {
                        ProgressView(value: qwen.progress) {
                            Text("Downloading \(model.title)…")
                        } currentValueLabel: {
                            Text(qwen.progress, format: .percent.precision(.fractionLength(0)))
                        }
                        Button("Cancel download", role: .cancel) { qwen.cancel() }
                    } else if qwen.isReady(model) {
                        Label("Ready for Ask Moew", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .font(.footnote)
                        Button("Download again") { qwen.download(model) }
                            .disabled(qwen.downloadingId != nil)
                    } else {
                        Button("Download \(model.title) (\(model.megabytes) MB)") { qwen.download(model) }
                            .disabled(qwen.downloadingId != nil)
                    }
                }
            }
            if let error = qwen.error {
                Text(error).font(.footnote).foregroundStyle(.red)
            }
        }
        .padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .id(qwen.installedRevision)
    }
}
