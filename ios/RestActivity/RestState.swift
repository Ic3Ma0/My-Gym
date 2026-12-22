import Foundation

struct RestState: Codable, Hashable {
  var activityID: String
  var id: String
  let workout: String
  let source: String
  let exercise: String
  var seconds: Int
  let expires: Int
  var next: String
  var motion: Int
  var end: Int
  var paused: Int?
  var pose = 0

  static var now: Int { Int(Date().timeIntervalSince1970 * 1000) }
  static func date(_ ms: Int) -> Date { Date(timeIntervalSince1970: Double(ms) / 1000) }
  static func valid(_ style: Int) -> Bool { (0...9).contains(style) }

  init?(_ args: [String: Any], motion: Int) {
    guard let workout = args["workout"] as? String, let exercise = args["exercise"] as? String,
          let source = args["source"] as? String, let start = args["start"] as? Int,
          let seconds = args["seconds"] as? Int, (1...43200).contains(seconds) else { return nil }
    id = UUID().uuidString
    activityID = id
    self.workout = workout
    self.exercise = exercise
    self.source = source
    self.seconds = seconds
    self.motion = Self.valid(motion) ? motion : 0
    end = start + seconds * 1000
    expires = start + 43_200_000
    next = args["next"] as? String ?? exercise
  }

  var interval: ClosedRange<Date> { Self.date(end - seconds * 1000)...Self.date(end) }
  var deadline: Int { paused == nil ? min(expires, end) : expires }
  func remaining(_ now: Int) -> Int { max(0, (paused ?? (end - now)) + 999) / 1000 }
  func progress(_ now: Int) -> Double { max(0, 1 - Double(remaining(now)) / Double(seconds)) }

  func canExtend(at now: Int) -> Bool {
    paused == nil && end <= now && now < expires &&
      Calendar.current.isDate(Self.date(expires - 43_200_000), inSameDayAs: Self.date(now))
  }

  mutating func extend(_ token: String, at now: Int) -> Bool {
    guard token == id, canExtend(at: now), now + 30_000 <= expires else { return false }
    id = UUID().uuidString
    seconds = 30
    end = now + 30_000
    pose = (pose + 7) % 24
    return true
  }

  // Only a matching workout can finish the entire session. Set edits and
  // delayed controls are scoped to the set that started this interval.
  mutating func apply(_ args: [String: Any], now: Int) -> Bool {
    guard now < deadline else { return false }
    guard args["workout"] as? String == workout else { return true }
    if args["finished"] as? Bool == true { return false }
    guard args["source"] as? String == source else { return true }
    if args["removed"] as? Bool == true { return false }
    if let hint = args["next"] as? String { next = hint }
    let left = paused ?? (end - now)
    switch args["action"] as? String {
    case "skip": return false
    case "pause" where paused == nil: paused = left
    case "resume" where paused != nil: end = now + left; paused = nil
    case "add", "subtract":
      let adjusted = left + (args["action"] as? String == "add" ? 15000 : -15000)
      guard adjusted > 0 else { return false }
      if paused == nil { end = now + adjusted } else { paused = adjusted }
    default: return true
    }
    pose = (pose + 7) % 24
    return true
  }
}
