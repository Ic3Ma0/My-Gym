import ActivityKit
import WidgetKit
import SwiftUI

private struct RestClock: View {
  let state: RestState
  let stale: Bool
  var body: some View {
    Group {
      if stale {
        Text("00:00")
      } else if let paused = state.paused {
        let s = (paused + 999) / 1000
        Text(String(format: "%02d:%02d", s / 60, s % 60))
      } else {
        Text(timerInterval: Date.distantPast...RestState.date(state.end), countsDown: true, showsHours: false)
      }
    }.monospacedDigit().lineLimit(1).minimumScaleFactor(0.65)
  }
}

private struct RestTrack: View {
  let state: RestState
  let stale: Bool
  let gold = Color(red: 0.93, green: 0.79, blue: 0.51)

  var body: some View {
    let original = state.motion == 9
    HStack(spacing: state.motion == 8 ? -5 : 8) {
      if !original && state.motion != 7,
         let atlas = UIImage(named: "rest_poses")?.cgImage,
         let image = atlas.cropping(to: CGRect(x: 120 * state.pose, y: 96 * state.motion, width: 120, height: 96)) {
        Image(decorative: image, scale: 2)
          .resizable().frame(width: 48, height: 38)
          .id(state.pose)
      }
      Group {
        if stale || state.paused != nil {
          ProgressView(value: stale ? 1 : state.progress(RestState.now))
        } else {
          ProgressView(timerInterval: state.interval, countsDown: false) { EmptyView() }
            currentValueLabel: { EmptyView() }
        }
      }
      .progressViewStyle(.linear)
      .tint(original ? Color.blue : gold)
      .scaleEffect(x: 1, y: state.motion == 7 ? 3 : 1)
      .mask {
        if state.motion == 7 {
          HStack(spacing: 3) {
            ForEach(0..<30, id: \.self) { _ in Rectangle().rotationEffect(.degrees(16)) }
          }
        } else { Rectangle() }
      }
    }.frame(height: original ? 14 : 38)
  }
}

private struct RestPanel: View {
  let context: ActivityViewContext<RestAttributes>
  var body: some View {
    let state = context.state
    let paused = state.paused != nil
    VStack(spacing: 4) {
      HStack {
        Text(context.isStale ? "休息结束" : paused ? "休息已暂停" : "组间休息")
          .font(.headline).layoutPriority(1)
        Spacer()
        RestClock(state: state, stale: context.isStale)
          .font(.title2.bold()).multilineTextAlignment(.trailing)
      }
      RestTrack(state: state, stale: context.isStale)
      Text(state.next).font(.subheadline).foregroundStyle(.white.opacity(0.82))
        .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
      if #available(iOS 17, *), context.isStale, state.canExtend(at: RestState.now) {
        button("再休息 30 秒", "extend")
      } else if #available(iOS 17, *), !context.isStale {
        HStack(spacing: 6) {
          button("−15 秒", "subtract")
          button(paused ? "继续" : "暂停", paused ? "resume" : "pause")
          button("+15 秒", "add")
          button("跳过", "skip")
        }.padding(.top, 3)
      }
    }
    .lineLimit(1).minimumScaleFactor(0.75).dynamicTypeSize(...DynamicTypeSize.large)
    .foregroundStyle(.white)
  }

  @available(iOS 17, *)
  func button(_ label: String, _ action: String) -> some View {
    Button(intent: RestControl(context.state.id, action)) {
      Text(label).font(.subheadline.weight(.medium))
        .frame(maxWidth: .infinity, minHeight: 36)
        .background(Color(white: 0.21), in: Capsule())
    }.buttonStyle(.plain)
  }
}

@main
struct RestWidget: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: RestAttributes.self) { context in
      RestPanel(context: context).padding(.horizontal, 16).padding(.vertical, 10)
        .activityBackgroundTint(Color(white: 0.085)).activitySystemActionForegroundColor(.white)
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.bottom) { RestPanel(context: context) }
      } compactLeading: {
        Image(systemName: "timer")
      } compactTrailing: {
        RestClock(state: context.state, stale: context.isStale).frame(width: 52)
      } minimal: {
        RestClock(state: context.state, stale: context.isStale).font(.caption2)
      }
    }
  }
}
