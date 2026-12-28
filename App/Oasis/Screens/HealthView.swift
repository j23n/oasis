import OasisCore
import SwiftUI

/// What Oasis reads from Apple Health for the journal, and what it saves there.
struct HealthView: View {
    @Environment(AppModel.self) private var app
    @Environment(HealthLog.self) private var health

    var body: some View {
        SheetPage(title: "Your day, for your journal") {
            Explanation("""
                Oasis looks at today only when you open the journal, and keeps only what you add to an entry. \
                Everything stays on this iPhone.
                """)
                .padding(.horizontal, 6)
            section("Read for your journal") {
                row("Walks and workouts", "Such as a 38 minute walk", .movement)
                row("Time in daylight", "From an Apple Watch", .daylight)
                row("Sleep", "How long you slept last night", .sleep)
                row("Mood", "What you logged in other apps", .mood)
                row("Quiet time in other apps", "Mindful minutes", .mindful, isLast: true)
            }
            Text("Nothing shows up? Look in the Health app, under Sharing › Apps. iOS doesn’t tell Oasis what you allowed.")
                .font(.plain(14)).foregroundStyle(Color.soft).padding(.horizontal, 6)
            section("Save from Oasis") {
                row("Mindful minutes", "The time of your pauses", "leaf", .minutes)
                row("Mood", "What you choose in Oasis", "face.smiling", .moods, isLast: true)
            }
        }
    }

    private func section(_ title: String, @ViewBuilder _ rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SmallHeading(title).padding(.horizontal, 6)
            VStack(spacing: 0, content: rows).padding(.horizontal, 16).padding(.vertical, 2).card()
        }
    }

    private func row(_ title: String, _ text: String, _ kind: DayFact.Kind, isLast: Bool = false) -> some View {
        SwitchRow(
            title: title, text: text, icon: kind.icon, isLast: isLast,
            isOn: Binding { health.reading.contains(kind) } set: { on in
                var kinds = health.reading
                if on { kinds.insert(kind) } else { kinds.remove(kind) }
                Task { await health.set(kinds) }
            })
    }

    private func row(_ title: String, _ text: String, _ icon: String, _ item: HealthLog.Saving, isLast: Bool = false) -> some View {
        SwitchRow(
            title: title,
            text: health.denied.contains(item) ? "Apple Health doesn’t let Oasis save it. Allow it in the Health app, under Sharing › Apps." : text,
            icon: icon, isLast: isLast,
            isOn: Binding { health.isSaving(item) } set: { on in
                if item == .minutes { app.settle(.health) }
                Task { await health.set(item, on) }
            })
    }
}

/// A switch with an icon and a line that explains it.
struct SwitchRow: View {
    let title: String
    let text: String
    let icon: String
    var isLast = false
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: 12) {
                Tile(icon: icon)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.plain(16, .semibold))
                    Text(text).font(.plain(14)).foregroundStyle(Color.soft)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(.sageDeep)
        .padding(.vertical, 8)
        .frame(minHeight: 66)
        .overlay(alignment: .bottom) { if !isLast { Rule() } }
    }
}
