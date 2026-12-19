import Flutter
import UIKit
import UserNotifications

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
    let reminders = FlutterMethodChannel(
      name: "petal/reminders", binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    reminders.setMethodCallHandler { [weak self] call, result in
      let center = UNUserNotificationCenter.current()
      switch call.method {
      case "permission":
        center.requestAuthorization(options: [.alert, .sound]) { allowed, _ in
          center.getNotificationSettings { settings in
            DispatchQueue.main.async {
              result(allowed && settings.alertSetting == .enabled)
            }
          }
        }
      case "schedule":
        guard let self, let arguments = call.arguments as? [String: Any],
          let days = arguments["days"] as? [String], days.count <= 2
        else {
          result(FlutterError(code: "reminders", message: "Invalid reminders", details: nil))
          return
        }
        self.scheduleReminders(days, result: result)
      case "openSettings":
        guard let url = URL(string: UIApplication.openSettingsURLString) else {
          result(FlutterError(code: "reminders", message: "Settings unavailable", details: nil))
          return
        }
        UIApplication.shared.open(url) { opened in
          if opened {
            result(nil)
          } else {
            result(FlutterError(code: "reminders", message: "Settings unavailable", details: nil))
          }
        }
      default:
        result(FlutterMethodNotImplemented)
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

  private func scheduleReminders(_ days: [String], result: @escaping FlutterResult) {
    let center = UNUserNotificationCenter.current()
    let identifiers = ["petal-fertility-0", "petal-fertility-1"]
    center.removePendingNotificationRequests(withIdentifiers: identifiers)
    center.removeDeliveredNotifications(withIdentifiers: identifiers)
    if days.isEmpty {
      result(true)
      return
    }
    center.getNotificationSettings { settings in
      DispatchQueue.main.async {
        guard
          settings.authorizationStatus == .authorized
            || settings.authorizationStatus == .provisional,
          settings.alertSetting == .enabled
        else {
          result(false)
          return
        }
        let group = DispatchGroup()
        var failed = false
        for (index, day) in days.enumerated() {
          let parts = day.split(separator: "-").compactMap { Int($0) }
          guard parts.count == 3 else {
            failed = true
            continue
          }
          var components = DateComponents()
          components.calendar = Calendar(identifier: .gregorian)
          components.timeZone = .autoupdatingCurrent
          components.year = parts[0]
          components.month = parts[1]
          components.day = parts[2]
          components.hour = 9
          let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
          guard let next = trigger.nextTriggerDate(), next > Date() else { continue }
          let content = UNMutableNotificationContent()
          content.title = "Reminder"
          content.body = "Open Petal to view your latest estimate."
          content.sound = .default
          group.enter()
          center.add(
            UNNotificationRequest(
              identifier: identifiers[index], content: content, trigger: trigger
            )
          ) { error in
            DispatchQueue.main.async {
              if error != nil { failed = true }
              group.leave()
            }
          }
        }
        group.notify(queue: .main) {
          if failed {
            center.removePendingNotificationRequests(withIdentifiers: identifiers)
            result(
              FlutterError(code: "reminders", message: "Cannot schedule reminders", details: nil))
          } else {
            result(true)
          }
        }
      }
    }
  }
}
