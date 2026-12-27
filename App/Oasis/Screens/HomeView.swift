import OasisCore
import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    heading
                    scene.frame(height: 340)
                    picker(columns: 2)
                }
            }
            .safeAreaInset(edge: .bottom) { begin.background(.white) }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                heading
                scene
                picker(columns: 4)
                Spacer(minLength: 16).frame(maxHeight: 40)
                begin
                Spacer(minLength: 8).frame(maxHeight: 28)
            }
        }
    }

    private var checkIn: CheckIn { store.library.checkIn(app.time) }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                Title(checkIn.time.title, size: 68)
                Spacer()
                IconButton(icon: "slider.horizontal.3", label: "Change this check-in") { app.sheet = .edit(app.time) }
                    .padding(.trailing, -13)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(store.label(minute: checkIn.minute)).font(.plain(17, .medium))
                Text(checkIn.summary).font(.plain(17)).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
        .padding(.horizontal, Theme.margin)
        .padding(.top, 12)
    }

    private var scene: some View {
        OasisScene(
            time: app.time,
            visits: Dictionary(uniqueKeysWithValues: TimeOfDay.allCases.map { ($0, store.library.visits(to: $0)) }))
    }

    private func picker(columns: Int) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: columns), spacing: 8) {
            ForEach(TimeOfDay.allCases) { time in
                let isOpen = time == app.time, isDone = store.library.isDone(time, on: store.today)
                Button { app.time = time } label: {
                    VStack(spacing: 2) {
                        HStack(spacing: 3) {
                            Text(time.title).font(.plain(15, isOpen ? .semibold : .regular))
                            if isDone { Image(systemName: "checkmark").font(.system(size: 10, weight: .medium)) }
                        }
                        Text(store.label(minute: store.library.checkIn(time).minute)).font(.plain(15))
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .contentShape(.rect)
                }
                .buttonStyle(Pressed())
                .accessibilityValue(isDone ? "Done today" : "")
                .accessibilityAddTraits(isOpen ? .isSelected : [])
            }
        }
        .padding(.horizontal, Theme.margin)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Today’s check-ins")
    }

    private var begin: some View {
        let again = store.library.isDone(app.time, on: store.today)
        return PillButton(title: "\(again ? "Begin again" : "Begin"), \(Wording.minutes(checkIn.total))") { app.begin(app.time) }
            .padding(.horizontal, Theme.margin)
    }
}
