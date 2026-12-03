import Flutter
import UniformTypeIdentifiers
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, UIDocumentPickerDelegate {
  private let fileQueue = DispatchQueue(label: "fi.diabetesapp.files")
  private var pendingPick: FlutterResult?
  private let maxBytes = 16 * 1024 * 1024

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "DiaryFiles") else { return }
    let channel = FlutterMethodChannel(name: "fi.diabetesapp/files", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "load":
      perform(result) {
        let url = try self.journalURL()
        do {
          return try self.readText(url)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
          return nil
        }
      }
    case "save":
      guard let text = call.arguments as? String else { return result(fileError()) }
      perform(result) {
        try self.writeText(text, to: self.journalURL())
        return nil
      }
    case "pick":
      guard let parent = presenter(), pendingPick == nil else { return result(fileError()) }
      let csv = call.arguments as? Bool == true
      let types: [UTType] = csv ? [.commaSeparatedText, .plainText] : [.json, .plainText]
      let picker = UIDocumentPickerViewController(forOpeningContentTypes: types)
      pendingPick = result
      picker.delegate = self
      parent.present(picker, animated: true)
    case "share":
      guard let text = call.arguments as? String else { return result(fileError()) }
      share(text, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func presenter() -> UIViewController? {
    let active = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .first { $0.activationState == .foregroundActive }
    guard var controller = active?.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
      return nil
    }
    while let presented = controller.presentedViewController {
      controller = presented
    }
    return controller
  }

  private func journalURL() throws -> URL {
    let manager = FileManager.default
    let support = try manager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
    var directory = support.appendingPathComponent("Diabetespaivakirja", isDirectory: true)
    try manager.createDirectory(at: directory, withIntermediateDirectories: true)
    var settings = URLResourceValues()
    settings.isExcludedFromBackup = true
    try directory.setResourceValues(settings)
    return directory.appendingPathComponent("journal.json")
  }

  private func readText(_ url: URL) throws -> String {
    let file = try FileHandle(forReadingFrom: url)
    defer { try? file.close() }
    let data = try file.read(upToCount: maxBytes + 1) ?? Data()
    guard data.count <= maxBytes, let text = String(data: data, encoding: .utf8) else {
      throw CocoaError(.fileReadCorruptFile)
    }
    return text
  }

  private func writeText(_ text: String, to url: URL) throws {
    let data = Data(text.utf8)
    guard data.count <= maxBytes else { throw CocoaError(.fileWriteOutOfSpace) }
    try data.write(to: url, options: [.atomic, .completeFileProtection])
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let result = pendingPick else { return }
    pendingPick = nil
    guard let url = urls.first else { return result(nil) }
    perform(result) {
      let hasAccess = url.startAccessingSecurityScopedResource()
      defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
      var coordinationError: NSError?
      var readResult: Result<String, Error>?
      NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { readable in
        readResult = Result { try self.readText(readable) }
      }
      if let error = coordinationError { throw error }
      guard let readResult = readResult else { throw CocoaError(.fileReadUnknown) }
      return try readResult.get()
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    pendingPick?(nil)
    pendingPick = nil
  }

  private func share(_ text: String, result: @escaping FlutterResult) {
    fileQueue.async {
      let manager = FileManager.default
      let directory = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
      do {
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("diabetespaivakirja.json")
        try self.writeText(text, to: url)
        DispatchQueue.main.async {
          guard let parent = self.presenter() else {
            try? manager.removeItem(at: directory)
            return result(self.fileError())
          }
          let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
          sheet.popoverPresentationController?.sourceView = parent.view
          sheet.popoverPresentationController?.sourceRect = CGRect(
            x: parent.view.bounds.midX, y: parent.view.bounds.midY, width: 1, height: 1)
          sheet.completionWithItemsHandler = { _, _, _, error in
            try? manager.removeItem(at: directory)
            result(error == nil ? nil : self.fileError())
          }
          parent.present(sheet, animated: true)
        }
      } catch {
        try? manager.removeItem(at: directory)
        DispatchQueue.main.async { result(self.fileError()) }
      }
    }
  }

  private func perform(_ result: @escaping FlutterResult, action: @escaping () throws -> Any?) {
    fileQueue.async {
      do {
        let value = try action()
        DispatchQueue.main.async { result(value) }
      } catch {
        DispatchQueue.main.async { result(self.fileError()) }
      }
    }
  }

  private func fileError() -> FlutterError {
    FlutterError(code: "file_error", message: nil, details: nil)
  }
}
