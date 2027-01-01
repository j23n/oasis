import OasisCore
import SwiftUI

extension Wording {
    /// "Next in Mark, 4:1–20", or "Next, Romans 4:1–12" when the plan has more than one book.
    static func next(_ reading: PlanReading, in plan: Plan) -> String {
        plan.books.count == 1 ? "Next in \(plan.name), \(Bible.range(reading.passage))" : "Next, \(Bible.name(reading.passage))"
    }
}

/// The plan's next reading on dark green, with the button to read it.
struct PlanCard: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    /// On the plan's own page it leads nowhere else, and leaves out the first words.
    var isOnPage = false

    var body: some View {
        let minutes = store.library.planMinutes(for: app.time)
        if let plan = store.library.plan, let reading = store.library.planReadings(1, minutes: minutes).first {
            VStack(alignment: .leading, spacing: 14) {
                if isOnPage {
                    words(reading, "Next, \(Bible.name(reading.passage))")
                } else {
                    Button { app.sheet = .plan } label: {
                        words(reading, Wording.next(reading, in: plan)).contentShape(.rect)
                    }
                    .buttonStyle(Pressed())
                    .accessibilityHint("Opens your plan")
                }
                MainButton(title: "Read now, \(Wording.minutes(minutes))", isCalm: true) { app.readPlan() }
            }
            .foregroundStyle(Color.cream)
            .padding(20)
            .background(
                LinearGradient(colors: [.forest, Color(0x4D6046)], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: .rect(cornerRadius: Theme.corner))
        }
    }

    private func words(_ reading: PlanReading, _ place: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(place).font(.plain(14)).foregroundStyle(Color.onForest)
            Text(reading.title).font(.display(26))
            if !isOnPage { Text(reading.start).font(.reading(17)).foregroundStyle(Color.onForest).lineSpacing(3).lineLimit(2) }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// The plan's next reading as a row that leads to the plan. Without a plan, the way to a first one.
struct NextReadingRow: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    /// After a pause, when the next reading can wait.
    var isLater = false

    var body: some View {
        let library = store.library
        if let plan = library.plan {
            if let reading = library.planReadings(1, minutes: library.planMinutes(for: app.time)).first {
                CardRow(
                    icon: "book.closed", title: reading.title,
                    text: isLater ? "Next in \(plan.name), whenever you like" : "Next in your plan, \(Bible.name(reading.passage))"
                ) { app.sheet = .plan }
            } else {
                CardRow(icon: "book.closed", title: "You have read \(plan.name)", text: "What would you like next?") { app.sheet = .plan }
            }
        } else if !isLater {
            CardRow(icon: "book.closed", title: "Start a reading plan", text: "A little at a time, without dates") { app.sheet = .plan }
        }
    }
}
