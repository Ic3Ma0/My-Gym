import ActivityKit
import Flutter
import UserNotifications

@MainActor
final class RestNotification {
  static let shared = RestNotification()
  static let category = "45lb.rest.finished"
  static let extend = "45lb.rest.extend"
  private let defaults = UserDefaults.standard
  private let center = UNUserNotificationCenter.current()
  private var channel: FlutterMethodChannel?
  private var expiry: Timer?
  private var banner: UIButton?
  private var lastTask: Task<Void, Never>?
  private let key = "rest.interval"
  private var state: RestState?
  private var motion: Int {
    let value = defaults.integer(forKey: "rest.motion")
    return RestState.valid(value) ? value : 0
  }

  private init() {
    if let data = defaults.data(forKey: key) {
      state = try? JSONDecoder().decode(RestState.self, from: data)
    }
    NotificationCenter.default.addObserver(self, selector: #selector(active),
      name: UIApplication.didBecomeActiveNotification, object: nil)
  }

  func install(_ messenger: FlutterBinaryMessenger) {
    let bridge = FlutterMethodChannel(name: "45lb/rest", binaryMessenger: messenger)
    channel = bridge
    bridge.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result)
    }
    active()
  }

  @objc private func active() {
    reconcile()
    channel?.invokeMethod("changed", arguments: nil)
  }

  func accepts(_ notification: UNNotification) -> Bool {
    guard let current = state, current.paused == nil,
          let id = notification.request.content.userInfo["interval"] as? String else { return false }
    return current.id == id && current.end == notification.request.content.userInfo["end"] as? Int
  }

  func open() { channel?.invokeMethod("open", arguments: nil) }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "poses":
      guard let url = Bundle.main.url(forResource: "rest_poses", withExtension: "png"),
            let bytes = UIImage(contentsOfFile: url.path)?.pngData() else {
        result(FlutterError(code: "poses", message: "未能载入休息动效", details: nil)); return
      }
      result(FlutterStandardTypedData(bytes: bytes)); return
    case "motion": result(motion); return
    case "selectMotion":
      guard let style = call.arguments as? Int, RestState.valid(style) else {
        result(FlutterError(code: "motion", message: "无效动效", details: nil)); return
      }
      defaults.set(style, forKey: "rest.motion")
      if var current = state {
        current.motion = style
        save(current)
      }
      result(style); return
    case "start": start(args)
    case "control", "sync": change(args)
    case "read", "open": break
    default: result(FlutterMethodNotImplemented); return
    }
    guard let current = state, current.deadline > RestState.now,
          let data = try? JSONEncoder().encode(current) else { result(nil); return }
    result(String(data: data, encoding: .utf8))
  }

  func start(_ args: [String: Any]) {
    var next = RestState(args, motion: motion)
    // A lock-screen set can update an existing activity in the background,
    // but only the foreground app can request a new one. Rotate control IDs.
    if let current = state, next?.workout == current.workout, current.expires > RestState.now {
      next?.activityID = current.activityID
    }
    save(next)
    channel?.invokeMethod("changed", arguments: nil)
  }

  private func change(_ args: [String: Any]) {
    guard var current = state, args["workout"] as? String == current.workout else { return }
    if args["finished"] as? Bool == true { save(nil); return }
    guard args["source"] as? String == current.source else { return }
    if args["removed"] as? Bool == true || args["action"] as? String == "skip" {
      save(nil); return
    }
    let now = RestState.now
    guard current.deadline > now else { return }
    if !current.apply(args, now: now) { save(nil) }
    else if current != state { save(current) }
  }

  func control(_ token: String, _ action: String) async {
    guard var current = state, token == current.id else { return }
    if action == "extend" {
      guard current.extend(token, at: RestState.now) else { return }
      save(current)
    } else {
      change(["workout":current.workout, "source":current.source, "action":action])
    }
    channel?.invokeMethod("changed", arguments: nil)
    await lastTask?.value
  }

  private func save(_ next: RestState?) {
    let previous = state
    state = next
    defaults.set(next.flatMap { try? JSONEncoder().encode($0) }, forKey: key)
    banner?.removeFromSuperview()
    banner = nil
    if previous?.id != next?.id || previous?.end != next?.end || previous?.paused != next?.paused {
      center.removePendingNotificationRequests(withIdentifiers: [Self.category])
      center.removeDeliveredNotifications(withIdentifiers: [Self.category])
      if let next, next.paused == nil, next.end > RestState.now, next.end <= next.expires {
        let content = UNMutableNotificationContent()
        content.title = "休息结束"
        content.body = next.next + " · 展开可再休息 30 秒"
        content.categoryIdentifier = Self.category
        content.sound = .default
        content.userInfo = ["interval": next.id, "end": next.end]
        let delay = max(0.1, RestState.date(next.end).timeIntervalSinceNow)
        center.add(UNNotificationRequest(identifier: Self.category, content: content,
          trigger: UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)),
          withCompletionHandler: nil)
      }
    }
    reconcile()
  }

  private func reconcile() {
    expiry?.invalidate()
    let now = RestState.now
    if let current = state {
      if now >= current.deadline && !current.canExtend(at: now) { save(nil); return }
      let running = now < current.deadline
      // Running rests may cross midnight. A finished set cannot be revived
      // on a later training day, even if the 12-hour upper bound is later.
      let midnight = Calendar.current.dateInterval(of: .day, for: Date())?.end
      let cutoff = midnight.map { Int($0.timeIntervalSince1970 * 1000) } ?? current.expires
      let deadline = running ? current.deadline : min(current.expires, cutoff)
      expiry = Timer.scheduledTimer(withTimeInterval: max(0.05, RestState.date(deadline).timeIntervalSinceNow),
                                    repeats: false) { [weak self] _ in
        Task { @MainActor in
          self?.active()
          if running { self?.fallback(current) }
        }
      }
    }
    // Serialize ActivityKit writes. A superseded render must not resurrect
    // an activity after skip, undo, or a second set.
    if #available(iOS 16.2, *) {
      let previous = lastTask
      lastTask = Task {
        await previous?.value
        await render()
      }
    }
  }

  private func fallback(_ current: RestState) {
    center.getNotificationSettings { settings in
      guard settings.authorizationStatus != .authorized || settings.alertSetting != .enabled else { return }
      // This in-app button sits above Flutter. Respect the app's explicit
      // appearance even when the device is using the opposite theme.
      let appearance = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
        .first.flatMap { try? String(contentsOf: $0.appendingPathComponent("appearance.txt"), encoding: .utf8) }
      DispatchQueue.main.async {
        guard UIApplication.shared.applicationState == .active,
              self.state?.id == current.id, current.canExtend(at: RestState.now),
              let window = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else { return }
        var config = UIButton.Configuration.filled()
        config.baseBackgroundColor = UIColor { traits in
          let dark = appearance == "dark" || (appearance == "system" && traits.userInterfaceStyle == .dark)
          return dark ? UIColor(red: 98/255, green: 108/255, blue: 121/255, alpha: 1)
                      : UIColor(white: 0.17, alpha: 1)
        }
        config.baseForegroundColor = .white
        config.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 18, bottom: 10, trailing: 18)
        let button = UIButton(configuration: config)
        button.setTitle("休息结束  ·  再休息 30 秒", for: .normal)
        button.addAction(UIAction { _ in Task { await self.control(current.id, "extend") } }, for: .touchUpInside)
        button.translatesAutoresizingMaskIntoConstraints = false
        window.addSubview(button)
        NSLayoutConstraint.activate([
          button.centerXAnchor.constraint(equalTo: window.centerXAnchor),
          button.topAnchor.constraint(equalTo: window.safeAreaLayoutGuide.topAnchor, constant: 6),
          button.widthAnchor.constraint(lessThanOrEqualTo: window.widthAnchor, constant: -24)
        ])
        self.banner = button
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) { button.removeFromSuperview() }
      }
    }
  }

  @available(iOS 16.2, *)
  private func render() async {
    let current = state
    let now = RestState.now
    // Keep a stale, non-counting card while suspended so that a notification
    // action can update the same activity without a foreground launch.
    let foreground = UIApplication.shared.applicationState == .active
    let live = current.flatMap { $0.deadline > now || (!foreground && $0.canExtend(at: now)) ? $0 : nil }
    for activity in Activity<RestAttributes>.activities where activity.attributes.interval != live?.activityID {
      await activity.end(nil, dismissalPolicy: .immediate)
    }
    guard let live, live.deadline > now, live == state, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
    let content = ActivityContent(state: live, staleDate: RestState.date(live.deadline))
    if let activity = Activity<RestAttributes>.activities.first(where: { $0.attributes.interval == live.activityID }) {
      if activity.content.state != live { await activity.update(content) }
    } else if UIApplication.shared.applicationState == .active {
      do {
        _ = try Activity.request(attributes: RestAttributes(interval: live.activityID), content: content)
      } catch {
        // Activity authorization, availability and platform limits are independent of the clock.
        NSLog("Rest activity unavailable: %@", error.localizedDescription)
      }
    }
  }
}
