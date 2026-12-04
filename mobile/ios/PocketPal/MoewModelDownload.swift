import Foundation
import React

@objc(MoewModelDownload)
final class MoewModelDownload: RCTEventEmitter, URLSessionDownloadDelegate {
  private var session: URLSession!
  private var task: URLSessionDownloadTask?
  private var activeModel: KeyboardModel?

  override init() {
    super.init()
    session = URLSession(configuration: .default, delegate: self, delegateQueue: .main)
  }

  override class func requiresMainQueueSetup() -> Bool { false }
  override func supportedEvents() -> [String]! { ["MoewQwenDownload"] }

  @objc(begin:rejecter:)
  func begin(_ resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
    beginModel(MoewModelStore.qwen.id, resolve: resolve, rejecter: reject)
  }

  @objc(beginModel:resolve:rejecter:)
  func beginModel(_ modelId: String, resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
    guard let model = MoewModelStore.model(id: modelId) else {
      reject("unknown_model", "That keyboard model is not available.", nil)
      return
    }
    guard task == nil else { resolve(nil); return }
    activeModel = model
    task = session.downloadTask(with: model.sourceURL)
    task?.resume()
    resolve(nil)
  }

  @objc(status:rejecter:)
  func status(_ resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
    var ready: [String: Bool] = [:]
    for model in MoewModelStore.catalog {
      ready[model.id] = MoewModelStore.installedURL(for: model) != nil
    }
    resolve(ready)
  }

  /// Shares the cat look chosen in the app with the keyboard through the app group.
  @objc(setLook:head:eyes:)
  func setLook(_ skin: String, head: Double, eyes: Double) {
    guard let shared = UserDefaults(suiteName: MoewModelStore.appGroup) else { return }
    // "black", "white" or a breed id; the keyboard falls back to black for anything else.
    let ok = skin.range(of: "^[a-z]{3,16}$", options: .regularExpression) != nil
    shared.set(ok ? skin : "black", forKey: MoewModelStore.lookSkinKey)
    shared.set(head, forKey: MoewModelStore.lookHeadKey)
    shared.set(eyes, forKey: MoewModelStore.lookEyesKey)
  }

  /// Shares the app language with the keyboard so both speak the same one.
  @objc(setLanguage:)
  func setLanguage(_ code: String) {
    UserDefaults(suiteName: MoewModelStore.appGroup)?.set(code, forKey: MoewModelStore.languageKey)
  }

  @objc func cancel() {
    let modelId = activeModel?.id ?? ""
    task?.cancel()
    task = nil
    activeModel = nil
    sendEvent(withName: "MoewQwenDownload", body: ["state": "idle", "modelId": modelId])
  }

  private func event(_ state: String, progress: Double? = nil, message: String? = nil) -> [String: Any] {
    var body: [String: Any] = ["state": state, "modelId": activeModel?.id ?? ""]
    if let progress { body["progress"] = progress }
    if let message { body["message"] = message }
    return body
  }

  func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
    let progress = totalBytesExpectedToWrite > 0 ? Double(totalBytesWritten) / Double(totalBytesExpectedToWrite) : 0
    sendEvent(withName: "MoewQwenDownload", body: event("downloading", progress: progress))
  }

  func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
    do {
      guard let model = activeModel else {
        task = nil
        return
      }
      let directory = try MoewModelStore.prepareDirectory()
      let temporary = directory.appendingPathComponent(model.fileName + ".part")
      let destination = directory.appendingPathComponent(model.fileName)
      try? FileManager.default.removeItem(at: temporary)
      try FileManager.default.copyItem(at: location, to: temporary)
      try MoewModelStore.validate(temporary, expectedSHA256: model.expectedSHA256)
      try? FileManager.default.removeItem(at: destination)
      try FileManager.default.moveItem(at: temporary, to: destination)
      sendEvent(withName: "MoewQwenDownload", body: event("ready", progress: 1))
    } catch {
      sendEvent(withName: "MoewQwenDownload", body: event("failed", message: error.localizedDescription))
    }
    task = nil
    activeModel = nil
  }

  func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
    guard let error, (error as NSError).code != NSURLErrorCancelled else { return }
    sendEvent(withName: "MoewQwenDownload", body: event("failed", message: error.localizedDescription))
    self.task = nil
    self.activeModel = nil
  }
}
