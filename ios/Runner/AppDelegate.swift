import Flutter
import UIKit
import UserNotifications
import PhotosUI

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, PHPickerViewControllerDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let center = UNUserNotificationCenter.current()
    center.delegate = self
    let action = UNNotificationAction(identifier: "45lb.log", title: "记下一组", options: [])
    center.setNotificationCategories([UNNotificationCategory(identifier: "45lb.set", actions: [action], intentIdentifiers: [])])
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let workout = FlutterMethodChannel(name: "45lb/workout", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    workout.setMethodCallHandler { [weak self] call, result in self?.handleWorkout(call, result: result) }
    let channel = FlutterMethodChannel(name: "45lb/storage", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "directory" else { result(FlutterMethodNotImplemented); return }
      do {
        let url = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        result(url.path)
      } catch {
        result(FlutterError(code: "storage", message: error.localizedDescription, details: nil))
      }
    }
  }

  private var photoResult: FlutterResult?
  private var presenter: UIViewController? {
    UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }.first
  }

  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    let callback = photoResult
    photoResult = nil
    picker.dismiss(animated: true)
    guard let item = results.first?.itemProvider else { callback?(nil); return }
    item.loadObject(ofClass: UIImage.self) { object, _ in
      guard let image = object as? UIImage else {
        DispatchQueue.main.async { callback?(FlutterError(code:"photo",message:"无法读取照片",details:nil)) }; return
      }
      let ratio = min(1, 1200 / max(image.size.width,image.size.height))
      let size = CGSize(width:image.size.width*ratio,height:image.size.height*ratio)
      let format = UIGraphicsImageRendererFormat();format.scale = 1
      let bytes = UIGraphicsImageRenderer(size:size,format:format).jpegData(withCompressionQuality:0.82) { _ in image.draw(in:CGRect(origin:.zero,size:size)) }
      DispatchQueue.main.async { callback?(FlutterStandardTypedData(bytes:bytes)) }
    }
  }

  private let lockKey = "45lb.lock-set"
  private let notificationID = "45lb.current-set"
  private func clearLock() {
    UserDefaults.standard.removeObject(forKey: lockKey)
    let center = UNUserNotificationCenter.current()
    center.removePendingNotificationRequests(withIdentifiers: [notificationID])
    center.removeDeliveredNotifications(withIdentifiers: [notificationID])
  }

  private func presentSet(_ payload: [String: Any]) {
    var next = payload
    let token = UUID().uuidString
    next["token"] = token
    UserDefaults.standard.set(next, forKey: lockKey)
    let content = UNMutableNotificationContent()
    content.title = payload["exercise"] as? String ?? "训练记录"
    content.body = (payload["label"] as? String ?? "") + " · 展开可记下一组"
    content.categoryIdentifier = "45lb.set"
    content.userInfo = ["token": token]
    let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
    UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: notificationID, content: content, trigger: trigger))
  }

  private func handleWorkout(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    let center = UNUserNotificationCenter.current()
    switch call.method {
    case "photo":
      guard let root = presenter, photoResult == nil else { result(FlutterError(code:"busy",message:nil,details:nil));return }
      var config = PHPickerConfiguration(); config.filter = .images; config.selectionLimit = 1
      let picker = PHPickerViewController(configuration:config);picker.delegate = self
      photoResult = result;root.present(picker,animated:true)
    case "share":
      guard let root = presenter, let bytes = call.arguments as? FlutterStandardTypedData, let image = UIImage(data:bytes.data) else { result(FlutterError(code:"share",message:nil,details:nil));return }
      let sheet = UIActivityViewController(activityItems:[image],applicationActivities:nil)
      sheet.popoverPresentationController?.sourceView = root.view
      sheet.popoverPresentationController?.sourceRect = CGRect(x:root.view.bounds.midX,y:root.view.bounds.midY,width:1,height:1)
      sheet.completionWithItemsHandler = { _,_,_,_ in result(nil) }
      root.present(sheet,animated:true)
    case "permission":
      center.requestAuthorization(options: [.alert,.sound]) { ok, _ in
        DispatchQueue.main.async { result(ok ? nil : FlutterError(code: "permission", message: "请在系统设置允许通知", details: nil)) }
      }
    case "reminders":
      let days = args["days"] as? [Int] ?? []
      center.removePendingNotificationRequests(withIdentifiers: (1...7).map { "45lb.day.\($0)" })
      Task {
        do {
          for day in days {
            var time = DateComponents()
            time.weekday = day % 7 + 1
            time.hour = 8
            time.minute = 0
            let content = UNMutableNotificationContent()
            content.title = "My Gym · 今天是训练日"
            content.body = "打开今日训练，看看今天可练的动作。"
            content.sound = .default
            try await center.add(UNNotificationRequest(identifier: "45lb.day.\(day)", content: content, trigger: UNCalendarNotificationTrigger(dateMatching: time, repeats: true)))
          }
          await MainActor.run { result(nil) }
        } catch {
          await MainActor.run { result(FlutterError(code: "schedule", message: error.localizedDescription, details: nil)) }
        }
      }
    case "lock":
      guard args["workout"] is String else { result(nil); return }
      presentSet(args); result(nil)
    case "clearLock": clearLock(); result(nil)
    default: result(FlutterMethodNotImplemented)
    }
  }

  override func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
    guard response.actionIdentifier == "45lb.log" else {
      super.userNotificationCenter(center, didReceive: response, withCompletionHandler: completionHandler); return
    }
    defer { completionHandler() }
    guard let payload = UserDefaults.standard.dictionary(forKey: lockKey),
          let token = payload["token"] as? String, token == response.notification.request.content.userInfo["token"] as? String,
          let started = payload["workout"] as? String else { return }
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime,.withFractionalSeconds]
    guard let date = formatter.date(from: started), Date().timeIntervalSince(date) < 12 * 3600 else { clearLock(); return }
    do {
      let root = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
      let inbox = root.appendingPathComponent("lock-sets")
      try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
      var row = payload
      row.removeValue(forKey: "token")
      row["eventId"] = token
      row["time"] = formatter.string(from: Date())
      let dest = inbox.appendingPathComponent(token + ".json")
      if !FileManager.default.fileExists(atPath: dest.path) {
        try JSONSerialization.data(withJSONObject: row).write(to: dest, options: .atomic)
      }
      presentSet(payload)
    } catch {
      let message = UNMutableNotificationContent()
      message.title = "这组未能保存"
      message.body = "请打开 My Gym 重试。"
      center.add(UNNotificationRequest(identifier: "45lb.error", content: message, trigger: nil))
    }
  }
}
