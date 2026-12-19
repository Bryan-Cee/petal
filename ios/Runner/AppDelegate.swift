import Flutter
import UIKit

@main
@objc
class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate,
  UIDocumentPickerDelegate, UIAdaptivePresentationControllerDelegate
{
  private var exportResult: FlutterResult?
  private var exportDirectory: URL?
  private let exportRoot = FileManager.default.temporaryDirectory
    .appendingPathComponent("PetalExports", isDirectory: true)

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Remove temporary exports left by an interrupted picker.
    try? FileManager.default.removeItem(at: exportRoot)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let storage = FlutterMethodChannel(
      name: "petal/storage", binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    storage.setMethodCallHandler { [weak self] call, result in
      if call.method == "exportJournal" {
        guard let self else {
          result(FlutterError(code: "export", message: "Export unavailable", details: nil))
          return
        }
        self.startExport(call.arguments, result: result)
        return
      }
      guard call.method == "journalDirectory" else {
        result(FlutterMethodNotImplemented)
        return
      }
      do {
        let manager = FileManager.default
        let support = try manager.url(
          for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        var folder = support.appendingPathComponent("Journal", isDirectory: true)
        try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
        result(folder.path)
      } catch {
        result(FlutterError(code: "storage", message: "Journal unavailable", details: nil))
      }
    }
  }

  private func startExport(_ arguments: Any?, result: @escaping FlutterResult) {
    guard exportResult == nil else {
      result(FlutterError(code: "export", message: "Export already in progress", details: nil))
      return
    }
    guard let values = arguments as? [String: Any],
      let fileName = values["fileName"] as? String,
      fileName == (fileName as NSString).lastPathComponent,
      let bytes = values["bytes"] as? FlutterStandardTypedData,
      let scene = UIApplication.shared.connectedScenes
        .compactMap({ $0 as? UIWindowScene })
        .first(where: { $0.activationState == .foregroundActive }),
      var presenter = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController
    else {
      result(FlutterError(code: "export", message: "Export unavailable", details: nil))
      return
    }
    while let presented = presenter.presentedViewController {
      presenter = presented
    }
    exportResult = result
    do {
      let manager = FileManager.default
      var directory = exportRoot.appendingPathComponent(UUID().uuidString, isDirectory: true)
      exportDirectory = directory
      try manager.createDirectory(
        at: directory, withIntermediateDirectories: true,
        attributes: [.protectionKey: FileProtectionType.complete])
      var resources = URLResourceValues()
      resources.isExcludedFromBackup = true
      try directory.setResourceValues(resources)
      let file = directory.appendingPathComponent(fileName)
      try bytes.data.write(to: file, options: [.atomic, .completeFileProtection])
      let picker = UIDocumentPickerViewController(forExporting: [file], asCopy: true)
      picker.delegate = self
      presenter.present(picker, animated: true)
      picker.presentationController?.delegate = self
    } catch {
      finishExport(
        error: FlutterError(code: "export", message: "Cannot prepare export", details: nil))
    }
  }

  private func finishExport(saved: Bool = false, error: FlutterError? = nil) {
    let result = exportResult
    exportResult = nil
    if let directory = exportDirectory {
      try? FileManager.default.removeItem(at: directory)
    }
    exportDirectory = nil
    if let error {
      result?(error)
    } else {
      result?(saved)
    }
  }

  func documentPicker(
    _ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]
  ) {
    finishExport(saved: !urls.isEmpty)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    finishExport()
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    finishExport()
  }
}
