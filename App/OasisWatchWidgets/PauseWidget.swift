import OasisCore
import SwiftUI
import WidgetKit

@main
struct OasisWidgets: WidgetBundle {
    var body: some Widget { PauseWidget() }
}

/// The pause of now, or the next one, on a watch face and in the Smart Stack.
struct PauseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "pause", provider: Provider()) { PauseWidgetView(entry: $0) }
            .configurationDisplayName("Your next pause")
            .description("When it is, and how long it takes.")
            .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryCorner, .accessoryInline])
    }
}

nonisolated struct GlanceEntry: TimelineEntry {
    let glance: Glance
    let visits: Int
    var date: Date { glance.date }

    /// The Smart Stack brings it up when the pause has come.
    var relevance: TimelineEntryRelevance? { TimelineEntryRelevance(score: glance.isNow ? 1 : 0, duration: 3600) }
}

nonisolated struct Provider: TimelineProvider {
    private func library() -> Library { (try? WatchFolder.file.load()) ?? Library() }

    private func entry(_ glance: Glance, _ library: Library) -> GlanceEntry {
        GlanceEntry(glance: glance, visits: library.visits(to: glance.time))
    }

    func placeholder(in context: Context) -> GlanceEntry { entry(Library().glance(at: .now, in: .current), Library()) }

    func getSnapshot(in context: Context, completion: @escaping (GlanceEntry) -> Void) {
        let library = library()
        completion(entry(library.glance(at: .now, in: .current), library))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GlanceEntry>) -> Void) {
        let library = library()
        completion(Timeline(entries: library.glances(from: .now, in: .current).map { entry($0, library) }, policy: .atEnd))
    }
}

struct PauseWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: GlanceEntry

    private var glance: Glance { entry.glance }

    /// "5 minutes" when it is time, or else when that is.
    private var detail: String {
        if glance.isDone { return "Done for today" }
        if glance.isNow { return glance.length == 1 ? "1 minute" : "\(glance.length) minutes" }
        let start = Calendar.current.startOfDay(for: glance.date)
        let date = Calendar.current.date(bySettingHour: glance.minute / 60, minute: glance.minute % 60, second: 0, of: start) ?? start
        return date.formatted(date: .omitted, time: .shortened)
    }

    var body: some View {
        content.containerBackground(for: .widget) { Color(0x26331F) }
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .accessoryRectangular:
            HStack(spacing: 10) {
                picture.frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 1) {
                    Text(glance.time.title).font(.system(size: 18, design: .serif)).lineLimit(2).minimumScaleFactor(0.8)
                        .widgetAccentable()
                    Text(detail).font(.system(size: 14)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
        case .accessoryInline: Label("\(glance.time.shortTitle), \(detail)", systemImage: glance.time.icon)
        case .accessoryCorner: picture.widgetLabel("\(glance.time.shortTitle), \(detail)")
        default: picture.accessibilityLabel("\(glance.time.title), \(detail)")
        }
    }

    /// The pause's tree in front of its sun.
    private var picture: some View {
        GeometryReader { space in
            let theme = Theme(glance.time), size = min(space.size.width, space.size.height)
            let tree = glance.time.tree, height = tree.height(visits: entry.visits)
            ZStack(alignment: .bottom) {
                LinearGradient(colors: theme.sky, startPoint: .top, endPoint: .bottom)
                SunShape(isMoon: theme.isMoon).fill(theme.sun)
                    .frame(width: size * (theme.isMoon ? 0.3 : 0.62), height: size * (theme.isMoon ? 0.3 : 0.62))
                    .offset(x: theme.isMoon ? -size * 0.2 : 0, y: -size * (theme.isMoon ? 0.5 : 0.27))
                Rectangle().fill(theme.sand).frame(height: size * 0.25)
                TreeView(tree: tree, visits: entry.visits, scale: size * 0.62 / height, theme: theme)
                    .frame(width: size, height: size * 0.85).offset(y: -size * 0.15)
            }
            .frame(width: size, height: size)
            .clipShape(.circle)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
