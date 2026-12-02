import SwiftUI
import WidgetKit

struct RokkhaSosEntry: TimelineEntry {
  let date: Date
}

struct RokkhaSosProvider: TimelineProvider {
  func placeholder(in context: Context) -> RokkhaSosEntry {
    RokkhaSosEntry(date: Date())
  }

  func getSnapshot(in context: Context, completion: @escaping (RokkhaSosEntry) -> Void) {
    completion(RokkhaSosEntry(date: Date()))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<RokkhaSosEntry>) -> Void) {
    let entry = RokkhaSosEntry(date: Date())
    completion(Timeline(entries: [entry], policy: .never))
  }
}

struct RokkhaSosWidgetEntryView: View {
  @Environment(\.widgetFamily) var family
  var entry: RokkhaSosProvider.Entry

  private let forestDeep = Color(red: 23 / 255, green: 61 / 255, blue: 50 / 255)
  private let dangerRed = Color(red: 179 / 255, green: 57 / 255, blue: 45 / 255)

  var body: some View {
    switch family {
    case .accessoryCircular:
      ZStack {
        AccessoryWidgetBackground()
        VStack(spacing: 1) {
          Image(systemName: "sos.circle.fill")
            .font(.system(size: 20, weight: .bold))
          Text("SOS")
            .font(.system(size: 9, weight: .heavy))
        }
      }
      .widgetURL(URL(string: "com.rokkha.rokkhamobile://sos?source=ios_lock_widget"))

    case .accessoryRectangular:
      HStack(spacing: 8) {
        Image(systemName: "sos.circle.fill")
          .font(.system(size: 24, weight: .bold))
        VStack(alignment: .leading, spacing: 2) {
          Text("Rokkha SOS")
            .font(.headline)
          Text("Tap to request help")
            .font(.caption2)
        }
      }
      .widgetURL(URL(string: "com.rokkha.rokkhamobile://sos?source=ios_lock_widget"))

    case .accessoryInline:
      Label("Rokkha Emergency SOS", systemImage: "sos")
        .widgetURL(URL(string: "com.rokkha.rokkhamobile://sos?source=ios_lock_widget"))

    case .systemMedium:
      HStack(spacing: 14) {
        ZStack {
          Circle()
            .fill(dangerRed)
            .frame(width: 56, height: 56)
          Text("SOS")
            .font(.system(size: 18, weight: .black))
            .foregroundColor(.white)
        }
        VStack(alignment: .leading, spacing: 4) {
          Text("Rokkha Emergency SOS")
            .font(.system(size: 16, weight: .bold))
            .foregroundColor(.white)
          Text("Tap to request help & alert your family")
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(.white.opacity(0.85))
        }
        Spacer()
      }
      .padding()
      .containerBackground(forestDeep, for: .widget)
      .widgetURL(URL(string: "com.rokkha.rokkhamobile://sos?source=ios_home_widget"))

    default:
      VStack(spacing: 8) {
        ZStack {
          Circle()
            .fill(dangerRed)
            .frame(width: 48, height: 48)
          Text("SOS")
            .font(.system(size: 16, weight: .black))
            .foregroundColor(.white)
        }
        Text("Emergency SOS")
          .font(.system(size: 13, weight: .bold))
          .foregroundColor(.white)
        Text("Tap to request help")
          .font(.system(size: 10, weight: .medium))
          .foregroundColor(.white.opacity(0.8))
      }
      .padding()
      .containerBackground(forestDeep, for: .widget)
      .widgetURL(URL(string: "com.rokkha.rokkhamobile://sos?source=ios_home_widget"))
    }
  }
}

@main
struct RokkhaSosWidget: Widget {
  let kind: String = "RokkhaSosWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: RokkhaSosProvider()) { entry in
      RokkhaSosWidgetEntryView(entry: entry)
    }
    .configurationDisplayName("Rokkha Emergency SOS")
    .description("Quickly open Rokkha and trigger an emergency SOS alert.")
    .supportedFamilies([
      .systemSmall,
      .systemMedium,
      .accessoryCircular,
      .accessoryRectangular,
      .accessoryInline,
    ])
  }
}
