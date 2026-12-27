import OasisCore
import SwiftUI

/// One entry. Every change is saved as it is made.
struct EntryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    @State var entry: OasisCore.Entry
    @State private var isWriting = false
    @State private var asksToDelete = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(store.label(day: entry.date)).font(.plain(15, .medium))
                Spacer()
                LinkButton(title: "Done") { dismiss() }
            }
            TextField("Title", text: $entry.title, axis: .vertical)
                .font(.display(isWriting ? 30 : 40))
                .tracking(-0.8)
                .lineLimit(1...3)
                .accessibilityLabel("Title")
            LinedEditor(text: $entry.text, label: "Your entry", isFocused: $isWriting)
            if let verse = entry.verse { quote(verse) }
            if !isWriting { footer }
        }
        .padding(.horizontal, Theme.margin)
        .padding(.top, 20)
        .padding(.bottom, 10)
        .animation(.easeInOut(duration: 0.2), value: isWriting)
        .onChange(of: entry) { _, entry in store.change { $0.save(entry) } }
        .onDisappear {
            if entry.isBlank { store.change { $0.delete(entry) } }
            store.saveNow()
        }
        .confirmationDialog("Delete this entry?", isPresented: $asksToDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                entry.text = ""
                dismiss()
            }
        }
    }

    private func quote(_ verse: VerseRef) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Rule()
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(Bible.name(verse)).font(.plain(16, .medium))
                    Text(Bible.text(Passage(verse)) ?? "").font(.plain(16)).lineSpacing(3).lineLimit(isWriting ? 1 : 4)
                }
                .padding(.vertical, 12)
                Spacer()
                IconButton(icon: "xmark", label: "Remove the verse", size: 16) { entry.verse = nil }.padding(.trailing, -13)
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 6) {
            Rule(isHorizon: true).padding(.horizontal, -Theme.margin)
            HStack {
                if entry.verse == nil {
                    Button {
                        entry.verse = Content.reading(for: app.time, on: store.today, in: store.calendar).passage.first
                    } label: {
                        Text("Add today’s verse").font(.plain(17, .medium)).frame(minHeight: 48).contentShape(.rect)
                    }
                    .buttonStyle(Pressed())
                }
                Spacer()
                if !entry.isBlank {
                    ShareLink(item: "\(entry.name)\n\n\(entry.text)") { Icon(name: "square.and.arrow.up") }
                        .accessibilityLabel("Share entry")
                    IconButton(icon: "trash", label: "Delete entry") { asksToDelete = true }.padding(.trailing, -13)
                }
            }
            .frame(minHeight: 48)
        }
    }
}
