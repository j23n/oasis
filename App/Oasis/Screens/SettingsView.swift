import CoreTransferable
import OasisCore
import SwiftUI
import UniformTypeIdentifiers

/// The parts of a sheet that looks like the rest of the app: a title and a way to close it.
struct SheetPage<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .top) {
                    Title(title)
                    Spacer()
                    IconButton(icon: "xmark", label: "Close") { dismiss() }.padding(.trailing, -13)
                }
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.margin)
            .padding(.top, 24)
            .padding(.bottom, 40)
        }
    }
}

struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    @Environment(Reminders.self) private var reminders
    @Environment(HealthLog.self) private var health
    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL
    @State private var showsLicenses = false

    var body: some View {
        SheetPage(title: "Settings") {
            VStack(alignment: .leading, spacing: 0) {
                Rule()
                if health.isAvailable { healthRow }
                remindersRow
                voiceRow
            }
            VStack(alignment: .leading, spacing: 10) {
                SmallHeading("Take your words with you")
                Explanation("Your journal as text for any app, or everything as a file.")
                Flow(spacing: 26) {
                    share("Journal", Export(name: "Oasis journal.md", type: .plainText, data: journal))
                    share("Everything", Export(name: "Oasis.json", type: .json, data: everything))
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                SmallHeading("About")
                Explanation("""
                    Oasis has no account, no ads and no tracking. What you write stays on this iPhone and in its backups. \
                    The Bible is the \(Bible.translation), which is in the public domain.
                    """)
                LinkButton(title: "Licenses") { showsLicenses = true }
            }
        }
        .sheet(isPresented: $showsLicenses) { LicensesView().page() }
        .task { await reminders.refresh() }
    }

    private var healthRow: some View {
        row {
            Toggle(isOn: Binding { health.isOn } set: { on in
                app.settle(.health)
                if on { Task { await health.turnOn() } } else { health.turnOff() }
            }) {
                explained(
                    "Mindful minutes",
                    health.isDenied
                        ? "Apple Health doesn’t let Oasis save them. Allow it in the Health app, under Sharing › Apps."
                        : "Saves the time of your check-ins to Apple Health. Oasis never reads anything there.")
            }
            .tint(theme.accent)
        }
    }

    private var remindersRow: some View {
        row {
            HStack {
                switch reminders.permission {
                case .allowed: explained("Reminders", "On. Each check-in has its own switch.")
                case .denied: explained("Reminders", "Notifications are off for Oasis.")
                case .unknown: explained("Reminders", "Off. A quiet note at the times you chose.")
                }
                Spacer(minLength: 12)
                switch reminders.permission {
                case .allowed: EmptyView()
                case .denied:
                    LinkButton(title: "Open settings") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                case .unknown: LinkButton(title: "Turn on") { Task { await reminders.ask(for: store.library.checkIns) } }
                }
            }
        }
    }

    private var voiceRow: some View {
        row {
            explained(
                "Voice",
                SoundPlayer.hasGoodVoice
                    ? "Oasis reads with \(SoundPlayer.voice?.name ?? "the voice of your iPhone")."
                    : "For a warmer voice, download one marked Enhanced or Premium in iOS’s settings, under Accessibility, where it lists the voices for spoken content.")
        }
    }

    private func row(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(spacing: 0) {
            content().frame(maxWidth: .infinity, minHeight: 58, alignment: .leading).padding(.vertical, 10)
            Rule()
        }
    }

    private func explained(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.plain(17, .medium))
            Text(text).font(.plain(15)).lineSpacing(2)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func share(_ title: String, _ export: Export) -> some View {
        ShareLink(item: export, preview: SharePreview(export.name)) {
            Text(title).font(.plain(17, .medium)).underline().frame(minHeight: Theme.touch).contentShape(.rect)
        }
        .buttonStyle(Pressed())
        .accessibilityLabel("Export \(title.lowercased())")
    }

    private var journal: Data {
        Data(store.library.markdown { $0.formatted(date: .long, time: .omitted) }.utf8)
    }

    private var everything: Data { (try? store.library.encoded()) ?? Data() }
}

/// A file to hand to another app.
nonisolated struct Export: Transferable {
    let name: String
    let type: UTType
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .data) { $0.data }.suggestedFileName { $0.name }
    }
}

struct LicensesView: View {
    var body: some View {
        SheetPage(title: "Licenses") {
            section("Berean Standard Bible", "The text is in the public domain since April 30, 2023. berean.bible")
            section("Newsreader", license("Newsreader-OFL"))
            section("Instrument Sans", license("InstrumentSans-OFL"))
        }
    }

    private func section(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SmallHeading(title)
            Text(text).font(.plain(14)).textSelection(.enabled)
        }
    }

    private func license(_ name: String) -> String {
        guard let url = Bundle.main.url(forResource: name, withExtension: "txt") else { return "" }
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }
}
