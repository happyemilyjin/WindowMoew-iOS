import CryptoKit
import Foundation

struct KeyboardModel: Identifiable, Equatable {
    let id: String
    let title: String
    let fileName: String
    let sourceURL: URL
    let expectedSHA256: String
    let megabytes: Int
    /// Minimum `os_proc_available_memory()` before the keyboard will load this file.
    let memoryFloor: UInt64
    /// "qwen3" uses the non-thinking Qwen3 suffix. "chatml" is SmolLM2.
    let template: String
    let contextTokens: Int32
    let summary: String
}

enum MoewModelStore {
    static let appGroup = "group.com.windowmoew.models"
    static let languageKey = "moew.language"
    /// The cat look chosen in the app (skin, head size, eye size), read by the keyboard.
    static let lookSkinKey = "moew.look.skin"
    static let lookHeadKey = "moew.look.head"
    static let lookEyesKey = "moew.look.eyes"
    static let qwen = KeyboardModel(
        id: "qwen3-0.6b",
        title: "Qwen3 0.6B",
        fileName: "Qwen_Qwen3-0.6B-Q4_K_M.gguf",
        sourceURL: URL(string: "https://huggingface.co/bartowski/Qwen_Qwen3-0.6B-GGUF/resolve/60b85c0e3d8fe0f6474f406922a26d12aca4550d/Qwen_Qwen3-0.6B-Q4_K_M.gguf")!,
        expectedSHA256: "9acfc1e001311f34b4252001b626f2e466d592a42065f66571bff3790d4e1b14",
        megabytes: 462,
        memoryFloor: 192 * 1024 * 1024,
        template: "qwen3",
        contextTokens: 512,
        summary: "Clearer replies when iOS gives the keyboard enough memory."
    )
    static let smol = KeyboardModel(
        id: "smollm2-135m",
        title: "SmolLM2 135M",
        fileName: "SmolLM2-135M-Instruct-Q4_0.gguf",
        sourceURL: URL(string: "https://huggingface.co/bartowski/SmolLM2-135M-Instruct-GGUF/resolve/09816acd5d99df7be770d85ea30822623dab342c/SmolLM2-135M-Instruct-Q4_0.gguf")!,
        expectedSHA256: "bcc3af2849ad6095af57e9b5cd43775256efdc66e306acb529172f92d0c04b03",
        megabytes: 88,
        memoryFloor: 72 * 1024 * 1024,
        template: "chatml",
        contextTokens: 256,
        summary: "Fits keyboards that do not have enough memory for Qwen3."
    )
    /// Highest quality first. The keyboard skips a model that does not fit.
    static let catalog = [qwen, smol]
    static let fileName = qwen.fileName
    static let sourceURL = qwen.sourceURL
    static let expectedSHA256 = qwen.expectedSHA256

    static func model(id: String) -> KeyboardModel? {
        catalog.first { $0.id == id }
    }

    static var directory: URL? {
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?.appendingPathComponent("Models", isDirectory: true)
    }

    static var downloadedModel: URL? { installedURL(for: qwen) }

    static func installedURL(for model: KeyboardModel) -> URL? {
        guard let directory else { return nil }
        let url = directory.appendingPathComponent(model.fileName)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    static func prepareDirectory() throws -> URL {
        guard let directory else {
            throw ModelStoreError.appGroupUnavailable
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    static func validate(_ url: URL, expectedSHA256: String = MoewModelStore.expectedSHA256) throws {
        let digest = SHA256.hash(data: try Data(contentsOf: url))
        let actual = digest.map { String(format: "%02x", $0) }.joined()
        guard actual == expectedSHA256 else { throw ModelStoreError.integrityCheckFailed }
    }

    enum ModelStoreError: LocalizedError {
        case appGroupUnavailable, integrityCheckFailed

        var errorDescription: String? {
            switch self {
            case .appGroupUnavailable:
                return "Shared model storage is not enabled. In Xcode, add App Groups to WindowMoew and MoewKeyboard, then enable group.com.windowmoew.models for both."
            case .integrityCheckFailed:
                return "The download did not pass its integrity check. It was not installed."
            }
        }
    }
}

@MainActor
final class QwenDownloadController: NSObject, ObservableObject, URLSessionDownloadDelegate {
    @Published private(set) var progress: Double = 0
    @Published private(set) var downloadingId: String?
    @Published private(set) var error: String?
    @Published private(set) var installedRevision = 0
    private var session: URLSession!
    private var task: URLSessionDownloadTask?
    private var activeModel: KeyboardModel?

    override init() {
        super.init()
        session = URLSession(configuration: .default, delegate: self, delegateQueue: .main)
    }

    func isReady(_ model: KeyboardModel) -> Bool {
        MoewModelStore.installedURL(for: model) != nil
    }

    func download(_ model: KeyboardModel) {
        guard downloadingId == nil else { return }
        error = nil
        progress = 0
        activeModel = model
        downloadingId = model.id
        task = session.downloadTask(with: model.sourceURL)
        task?.resume()
    }

    func cancel() {
        task?.cancel()
        task = nil
        activeModel = nil
        downloadingId = nil
        progress = 0
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        let value = totalBytesExpectedToWrite > 0 ? Double(totalBytesWritten) / Double(totalBytesExpectedToWrite) : 0
        Task { @MainActor in self.progress = value }
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        Task { @MainActor in
            do {
                guard let model = self.activeModel else {
                    self.task = nil
                    self.downloadingId = nil
                    return
                }
                let directory = try MoewModelStore.prepareDirectory()
                let destination = directory.appendingPathComponent(model.fileName)
                let temporary = directory.appendingPathComponent(model.fileName + ".part")
                try? FileManager.default.removeItem(at: temporary)
                try FileManager.default.copyItem(at: location, to: temporary)
                try MoewModelStore.validate(temporary, expectedSHA256: model.expectedSHA256)
                try? FileManager.default.removeItem(at: destination)
                try FileManager.default.moveItem(at: temporary, to: destination)
                self.progress = 1
                self.installedRevision += 1
                self.downloadingId = nil
                self.activeModel = nil
            } catch {
                self.error = error.localizedDescription
                self.downloadingId = nil
                self.activeModel = nil
            }
            self.task = nil
        }
    }

    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error else { return }
        Task { @MainActor in
            if (error as NSError).code == NSURLErrorCancelled { return }
            self.error = error.localizedDescription
            self.downloadingId = nil
            self.activeModel = nil
            self.task = nil
        }
    }
}
