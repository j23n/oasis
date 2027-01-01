import OasisCore
import SwiftUI

/// One entry. Every change is saved as it is made.
struct EntryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(OasisStore.self) private var store
    @Environment(AppModel.self) private var app
    @Environment(VoicePlayer.self) private var player
    @State var entry: OasisCore.Entry
    @State private var isDeleted = false
    @State private var asksToDelete = false
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(store.label(day: entry.date) + ", " + entry.date.formatted(date: .omitted, time: .shortened))
                    .font(.plain(15)).foregroundStyle(Color.soft)
                Spacer()
                LinkButton(title: "Done") { dismiss() }
            }
            .padding(.horizontal, 6)
            VStack(alignment: .leading, spacing: 8) {
                TextField("Title", text: $entry.title, axis: .vertical)
                    .font(.display(28))
                    .tracking(-0.4)
                    .foregroundStyle(Color.forest)
                    .lineLimit(1...4)
                    .accessibilityLabel("Title")
                if let recording = entry.recording { VoiceBar(recording: recording) }
                Editor(label: "Your entry", placeholder: placeholder, text: $entry.text, isFocused: $isFocused)
                if entry.mood != nil || entry.fact != nil {
                    Flow(spacing: 8, lineSpacing: 8) {
                        if let mood = entry.mood { Tag(title: mood.title, isMood: true) }
                        if let fact = entry.fact { Tag(title: fact.title, icon: fact.kind.icon) }
                    }
                }
                if let verse = entry.verse { quote(verse) }
            }
            .padding(20)
            .card()
            if !isFocused { footer }
        }
        .padding(.horizontal, Theme.margin)
        .padding(.top, 16)
        .padding(.bottom, 8)
        .animation(.easeInOut(duration: 0.2), value: isFocused)
        .onChange(of: entry) { _, entry in store.change { $0.save(entry) } }
        // The words of a recording may arrive while the entry is open.
        .onChange(of: store.library.entries.first { $0.id == entry.id }) { _, kept in
            if let kept, kept != entry { entry = kept }
        }
        .onDisappear {
            player.stop()
            if isDeleted || entry.isBlank { store.change { $0.delete(entry) } }
            store.saveNow()
        }
        .confirmationDialog("Delete this entry?", isPresented: $asksToDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                isDeleted = true
                dismiss()
            }
        }
    }

    private var placeholder: String {
        guard let recording = entry.recording else { return "Write here" }
        return app.writingOut == recording.file ? "Writing it down…" : "Add words if you like"
    }

    private func quote(_ verse: VerseRef) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Rule()
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(Bible.name(verse)).font(.plain(15, .semibold)).foregroundStyle(Color.goldText)
                    Text(Bible.text(Passage(verse)) ?? "").font(.plain(16)).lineSpacing(3).lineLimit(isFocused ? 1 : 4)
                }
                Spacer()
                IconButton(icon: "xmark", label: "Remove the verse", size: 13) { entry.verse = nil }
                    .foregroundStyle(Color.soft).padding(.trailing, -13)
            }
        }
    }

    /// An entry without words shares its sound.
    @ViewBuilder private var share: some View {
        if entry.text.isEmpty, let recording = entry.recording, player.canPlay(recording), let sound = player.url(of: recording) {
            ShareLink(item: sound) { Icon(name: "square.and.arrow.up") }
        } else {
            ShareLink(item: "\(entry.name)\n\n\(entry.text)") { Icon(name: "square.and.arrow.up") }
        }
    }

    private var footer: some View {
        HStack {
            Text("Private to you, and kept on this iPhone.").font(.plain(14)).foregroundStyle(Color.soft)
            Spacer()
            share.accessibilityLabel("Share entry")
            IconButton(icon: "trash", label: "Delete entry") { asksToDelete = true }
        }
        .foregroundStyle(Color.sageDeep)
        .padding(.leading, 6)
    }
}
