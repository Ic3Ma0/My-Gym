import Foundation
import Testing
@testable import Runner

struct RunnerTests {
  let now = Int(Calendar.current.startOfDay(for: Date()).timeIntervalSince1970 * 1000) + 3600000
  var args: [String: Any] {
    ["workout": "session", "source": "set", "exercise": "卧推", "seconds": 90, "start": now]
  }
  func action(_ name: String) -> [String: Any] {
    args.merging(["action":name]) { _, new in new }
  }

  @Test func originalDurationAndPausedAdjustments() throws {
    for id in 0...9 {
      var clock = try #require(RestState(args, motion: id))
      #expect(clock.motion == id)
      #expect(clock.apply(action("pause"), now: now + 45000) == true)
      #expect(clock.progress(now + 100000) == 0.5)
      #expect(clock.apply(action("subtract"), now: now + 110000) == true)
      #expect(clock.remaining(now + 120000) == 30)
      #expect(abs(clock.progress(now) - 2.0/3) < 0.00001)
      #expect(clock.apply(action("add"), now: now + 130000) == true)
      #expect(clock.apply(action("resume"), now: now + 140000) == true)
      #expect(clock.remaining(now + 140000) == 45)
      #expect(clock.progress(now + 140000) == 0.5)
      #expect(clock.apply(action("add"), now: now + 140000) == true)
      #expect(clock.seconds == 90)
    }
  }

  @Test func oneExtensionPerNaturalExpiry() throws {
    var clock = try #require(RestState(args, motion: 9))
    let first = clock.id
    #expect(clock.extend(first, at: now + 89999) == false)
    #expect(clock.extend(first, at: now + 95000) == true)
    #expect(clock.remaining(now + 95000) == 30)
    #expect(clock.progress(now + 110000) == 0.5)
    #expect(clock.extend(first, at: now + 95000) == false)
    #expect(clock.extend(first, at: now + 125000) == false)
    #expect(clock.extend(clock.id, at: now + 125000) == true)
    #expect(clock.end == now + 155000)
    #expect(clock.motion == 9 && clock.source == "set")
    #expect(clock.extend(clock.id, at: clock.expires) == false)
    var lateArgs = args
    let tomorrow = Calendar.current.startOfDay(for: Date()).addingTimeInterval(86400)
    let midnight = Int(tomorrow.timeIntervalSince1970 * 1000)
    lateArgs["start"] = midnight - 100000
    var late = try #require(RestState(lateArgs, motion: 0))
    #expect(late.extend(late.id, at: midnight) == false)
  }

  @Test func staleControlsAndCancellation() throws {
    var current = try #require(RestState(args, motion: -1))
    #expect(current.motion == 0)
    #expect(current.apply(["workout":"session","source":"old","removed":true], now: now) == true)
    #expect(current.apply(action("skip"), now: now) == false)
    #expect(current.apply(["workout":"session","finished":true], now: now) == false)
    #expect(current.apply(["workout":"session","source":"set","removed":true], now: now) == false)
    #expect(current.apply(action("subtract"), now: now + 80000) == false)
    #expect(current.apply(action("pause"), now: now + 40000) == true)
    #expect(current.extend(current.id, at: now + 92000) == false)
    let another = try #require(RestState(args, motion: 5))
    #expect(current.extend(another.id, at: now + 96000) == false)
  }
}
