import CoreTransferable
import OasisCore
import SwiftUI
import UniformTypeIdentifiers

/// A sheet's title and the way to close it, with a way back above on a page that another one led to.
struct SheetHeading: View {
    let title: String
    var backTitle = "Back"
    var back: (() -> Void)?
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let back {
                Button(action: back) {
                    Label(backTitle, systemImage: "chevron.left").font(.plain(15, .semibold)).foregroundStyle(Color.sageDeep)
                        .frame(minWidth: Theme.touch, minHeight: Theme.touch, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(Pressed())
            }
            HStack(alignment: .top) {
                Title(title, size: 32).foregroundStyle(Color.forest)
                Spacer()
                RoundButton(icon: "xmark", label: "Close", action: close)
            }
        }
        .padding(.leading, 6)
    }
}

/// The parts of a sheet that looks like the rest of the app: a title and a way to close it.
struct SheetPage<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    var back: (() -> Void)?
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SheetHeading(title: title, back: back) { dismiss() }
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
    @Environment(\.openURL) private var openURL
    @State private var showsLicenses = false
    @State private var showsHealth = false

    var body: some View {
        SheetPage(title: "Settings") {
            VStack(alignment: .leading, spacing: 0) {
                nameRow
                if health.isAvailable { healthRow }
                remindersRow
                voiceRow
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 2)
            .card()
            section("Take your words with you", "Your journal as text for any app, or everything as a file.") {
                Flow(spacing: 26) {
                    share("Journal", name: "Oasis journal.md", Export(name: "Oasis journal.md", type: .plainText, data: journal))
                    if let recordings = store.recordings, !store.library.recordings.isEmpty {
                        share("Everything", name: "Oasis.zip", Archive(library: everything, recordings: recordings.url))
                    } else {
                        share("Everything", name: "Oasis.json", Export(name: "Oasis.json", type: .json, data: everything))
                    }
                }
            }
            section("About", """
                Oasis has no account, no ads and no tracking. What you write stays on this iPhone and in its backups. \
                The Bible is the \(Bible.translation), which is in the public domain. \
                The daily verses are chosen from Daily Light on the Daily Path, a devotional from around 1875.
                """) { LinkButton(title: "Licenses") { showsLicenses = true } }
        }
        .sheet(isPresented: $showsLicenses) { LicensesView().page() }
        .sheet(isPresented: $showsHealth) { HealthView().page() }
        .task { await reminders.refresh() }
    }

    private func section(_ title: String, _ text: String, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            SmallHeading(title)
            Explanation(text)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 6)
        .card()
    }

    private var nameRow: some View {
        row {
            HStack(spacing: 12) {
                Text("Your name").font(.plain(17, .medium)).accessibilityHidden(true)
                TextField(
                    "Your name", text: Binding { store.library.name } set: { name in store.change { $0.name = name } },
                    prompt: Text("If you like").foregroundStyle(Color(0x6B6552)))
                    .font(.plain(17))
                    .textContentType(.givenName)
                    .multilineTextAlignment(.trailing)
                    .submitLabel(.done)
                    .frame(minHeight: Theme.touch)
            }
        }
    }

    private var healthRow: some View {
        row {
            Button { showsHealth = true } label: {
                HStack {
                    explained("Apple Health", "What your journal may read, and what Oasis saves.")
                    Spacer(minLength: 12)
                    Image(systemName: "chevron.right").font(.system(size: 14, weight: .medium)).foregroundStyle(Color.soft)
                }
                .contentShape(.rect)
            }
            .buttonStyle(Pressed())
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
        row(isLast: true) {
            explained(
                "Voice",
                SoundPlayer.hasGoodVoice
                    ? "Oasis reads with \(SoundPlayer.voice?.name ?? "the voice of your iPhone")."
                    : "iOS’s settings have warmer voices to download, marked Enhanced or Premium, under Accessibility.")
        }
    }

    private func row(isLast: Bool = false, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(spacing: 0) {
            content().frame(maxWidth: .infinity, minHeight: 50, alignment: .leading).padding(.vertical, 8)
            if !isLast { Rule() }
        }
    }

    private func explained(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.plain(17, .medium))
            Text(text).font(.plain(15)).lineSpacing(2).foregroundStyle(Color.soft).multilineTextAlignment(.leading)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func share(_ title: String, name: String, _ export: some Transferable) -> some View {
        ShareLink(item: export, preview: SharePreview(name)) {
            Text(title).font(.plain(15, .semibold)).foregroundStyle(Color.sageDeep).frame(minHeight: Theme.touch).contentShape(.rect)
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

/// The library and the sounds of the journal in one zip file, which is made when another app asks for it.
nonisolated struct Archive: Transferable {
    let library: Data
    let recordings: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .zip) { SentTransferredFile(try $0.zip()) }
    }

    private func zip() throws -> URL {
        let files = FileManager.default, base = files.temporaryDirectory.appending(path: "Export")
        // What an earlier export left.
        try? files.removeItem(at: base)
        let folder = base.appending(path: "Oasis"), result = base.appending(path: "Oasis.zip")
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: folder) }
        try library.write(to: folder.appending(path: "library.json"), options: .completeFileProtection)
        try files.copyItem(at: recordings, to: folder.appending(path: recordings.lastPathComponent))
        var failure: NSError?, problem: (any Error)?
        // The system zips a folder that is read for uploading.
        NSFileCoordinator().coordinate(readingItemAt: folder, options: .forUploading, error: &failure) { zipped in
            do { try files.moveItem(at: zipped, to: result) } catch { problem = error }
        }
        if let error = failure ?? problem { throw error }
        return result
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
