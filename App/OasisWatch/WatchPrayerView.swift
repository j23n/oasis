import OasisCore
import SwiftUI

/// The pages of the prayer step.
struct WatchPrayerView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var isDim
    let run: WatchRun
    let prayers: WatchPrayers
    let next: () -> Void

    var body: some View {
        if let name = prayers.newName {
            howLong(name)
        } else if prayers.round.page == .anyoneElse {
            anyoneElse
        } else if let person = prayers.person {
            switch prayers.round.page {
            case .change: change(person)
            case .thanks: WatchThanksView(run: run, prayers: prayers, name: person.name)
            default: praying(person)
            }
        } else {
            // The iPhone ended this prayer meanwhile.
            Color.forest.ignoresSafeArea().id(prayers.round.page).onAppear { prayers.skip() }
        }
    }

    // MARK: Closed eyes

    private func praying(_ person: PrayerFor) -> some View {
        let ask = person.open?.ask ?? "", words = "Ask for \(ask.isEmpty ? "one good thing" : ask)"
        // With the wrist down, others could read the name.
        return CalmPage(sun: prayers.sunIsUp || isDim ? 38 : -62, name: isDim ? "" : person.name) {
            Title(isDim ? "Say their name" : words, size: 20).lineLimit(3).minimumScaleFactor(0.7)
                .opacity(prayers.sunIsUp ? 1 : 0)
                .accessibilityLabel(isDim ? "Say their name" : "\(person.name). \(words)")
        } controls: {
            HStack(spacing: 6) {
                WatchRound(icon: "ellipsis", label: "Something changed", look: .glass) { prayers.somethingChanged() }
                WatchButton(title: prayers.isLastName ? "Amen" : "Next name", isCalm: true) {
                    Task { await prayers.finishName(isStill: reduceMotion) }
                }
            }
        }
        .animation(.easeInOut(duration: 0.7), value: prayers.sunIsUp)
    }

    private var anyoneElse: some View {
        CalmPage(sun: -62) {
            Title("Anyone else on your mind?", size: 25)
        } controls: {
            VStack(spacing: 6) {
                TextFieldLink(prompt: Text("Name")) {
                    WatchButtonLabel(title: "Say a name", icon: "mic", isCalm: true)
                } onSubmit: { name in
                    if !name.allSatisfy(\.isWhitespace) { prayers.newName = name.trimmingCharacters(in: .whitespacesAndNewlines) }
                }
                .buttonStyle(.plain)
                WatchButton(title: run.session.isLast ? "Finish" : "Next", look: .glass, action: next)
            }
        }
    }

    // MARK: On paper

    private func howLong(_ name: String) -> some View {
        paper(name, "For how long?") {
            row("Just today") { prayers.add(.today) }
            row("For a while") { prayers.add(.aWhile) }
            row("Always") { prayers.add(.always) }
            row("Never mind", isPlain: true) { prayers.newName = nil }
        }
    }

    private func change(_ person: PrayerFor) -> some View {
        paper("How is \(person.name) now?") {
            row("Answered", "checkmark") { prayers.giveThanks() }
            row("Keep praying", "arrow.triangle.2.circlepath") { prayers.keepPraying() }
            row("Let it rest", "moon") { prayers.letItRest() }
            row("Not now", isPlain: true) { prayers.skip() }
        }
    }

    private func paper(_ title: String, _ text: String? = nil, @ViewBuilder _ rows: () -> some View) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 5) {
                Title(title, size: 23).foregroundStyle(Color.forest).lineLimit(2).minimumScaleFactor(0.7).padding(.horizontal, 5)
                if let text { Text(text).font(.plain(15)).foregroundStyle(Color.soft).padding(.horizontal, 5) }
                VStack(spacing: 5) { rows() }.padding(.top, 3)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 9)
            .padding(.bottom, 20)
        }
        .background { Color.cream.ignoresSafeArea() }
    }

    private func row(_ title: String, _ icon: String? = nil, isPlain: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon).font(.system(size: 15, weight: .semibold)).frame(width: 20) }
                Text(title).font(.plain(16, .semibold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(Color.forest)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: isPlain ? .center : .leading)
            .background(isPlain ? .clear : Color(0xE4E6D9), in: Capsule(style: .circular))
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}

/// A golden sun over the water, for a prayer that was answered. What happened can be said aloud.
private struct WatchThanksView: View {
    let run: WatchRun
    let prayers: WatchPrayers
    let name: String

    var body: some View {
        let recorder = run.recorder, isRecording = recorder.state == .recording
        VStack(alignment: .leading, spacing: 6) {
            Title(isRecording ? "What happened?" : "Thank God for it", size: 23)
                .foregroundStyle(Color.forest).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 5)
            if isRecording {
                RecordingControls(recorder: recorder) { prayers.finishThanks(recorder.finish()) }
            } else {
                if recorder.state == .denied {
                    Text("Oasis can’t use the microphone. You can allow it in the watch’s settings, under Privacy.")
                        .font(.plain(14)).foregroundStyle(Color.soft).padding(.horizontal, 5)
                }
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    if recorder.state != .denied {
                        WatchRound(icon: "mic", label: "Say what happened", look: .card) { Task { await recorder.start() } }
                    }
                    WatchButton(title: "Amen") { prayers.finishThanks() }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .watchMargins()
        .background { if recorder.state == .ready { scene } else { Color.cream.ignoresSafeArea() } }
    }

    private var scene: some View {
        GeometryReader { space in
            let theme = Theme(.midday), side = space.size.width / 208, base = space.size.height * 0.71
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: theme.sky, startPoint: .top, endPoint: .bottom)
                ZStack {
                    Circle().fill(theme.sun.opacity(0.24)).frame(width: 116 * side, height: 116 * side)
                    Circle().fill(theme.sun).frame(width: 95 * side, height: 95 * side)
                    SunName(name: name, radius: 47 * side, size: 27)
                }
                .position(x: space.size.width / 2, y: base - 38 * side)
                .frame(width: space.size.width, height: base)
                .clipped()
                theme.water.frame(height: space.size.height - base).offset(y: base)
            }
        }
        .ignoresSafeArea()
        .accessibilityElement()
        .accessibilityLabel(name)
    }
}
