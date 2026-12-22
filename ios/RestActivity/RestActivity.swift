import ActivityKit
import AppIntents

@available(iOS 16.2, *)
struct RestAttributes: ActivityAttributes {
  typealias ContentState = RestState
  let interval: String
}

// LiveActivityIntent runs in the containing app, including on a cold launch.
// Each installed app keeps its own state, without a shared app group.
@available(iOS 17, *)
struct RestControl: LiveActivityIntent {
  static var title: LocalizedStringResource = "调整组间休息"
  static var isDiscoverable: Bool { false }
  @Parameter(title: "休息") var interval: String
  @Parameter(title: "操作") var operation: String

  init() {}
  init(_ id: String, _ action: String) {
    interval = id
    operation = action
  }

  @MainActor
  func perform() async throws -> some IntentResult {
    #if !REST_WIDGET
    await RestNotification.shared.control(interval, operation)
    #endif
    return .result()
  }
}
