import OasisCore
import SwiftUI

struct JournalView: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    @State private var isAdding = false
    @State private var name = ""

    private var prompt: String { Content.prompt(store.library.prompt) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                question
                Rule(isHorizon: true)
                VStack(alignment: .leading, spacing: 26) {
                    prayers
                    entries
                }
                .padding(.horizontal, Theme.margin)
                .padding(.vertical, 22)
            }
        }
        .alert("Who are you praying for?", isPresented: $isAdding) {
            TextField("Name", text: $name)
            Button("Add") { store.change { $0.pray(for: name) } }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var question: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text("Journal").font(.plain(17, .medium))
                Spacer()
                IconButton(icon: "plus", label: "New entry") { write("") }.padding(.trailing, -13)
            }
            Title(prompt, size: 48).frame(minHeight: 104, alignment: .topLeading)
            Flow(spacing: 24, lineSpacing: 8) {
                PillButton(title: "Write", fills: false) { write(prompt) }
                LinkButton(title: "Another prompt") {
                    withAnimation(.easeInOut(duration: 0.2)) { store.change { $0.prompt += 1 } }
                }
                .frame(minHeight: 56)
            }
        }
        .padding(.horizontal, Theme.margin)
        .padding(.top, 6)
        .padding(.bottom, 26)
    }

    private func write(_ title: String) {
        app.sheet = .entry(OasisCore.Entry(title: title, text: "", date: store.now))
    }

    private var prayers: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                SmallHeading("Praying for")
                Spacer()
                IconButton(icon: "plus", label: "Add a name", size: 16) {
                    name = ""
                    isAdding = true
                }
                .padding(.trailing, -13)
            }
            .frame(height: 24)
            Flow(spacing: 22) {
                ForEach(store.library.prayers) { prayer in
                    Button { store.change { $0.toggleAnswered(prayer) } } label: {
                        HStack(spacing: 6) {
                            Text(prayer.name).font(.display(24))
                            if prayer.answered { Image(systemName: "checkmark").font(.system(size: 14, weight: .light)) }
                        }
                        .frame(minHeight: 48)
                        .contentShape(.rect)
                    }
                    .buttonStyle(Pressed())
                    .accessibilityValue(prayer.answered ? "Answered" : "")
                    .contextMenu { Button("Remove", systemImage: "trash", role: .destructive) { store.change { $0.delete(prayer) } } }
                    .accessibilityAction(named: "Remove") { store.change { $0.delete(prayer) } }
                }
            }
            Text(store.library.prayers.isEmpty ? "Add the people you’d like to pray for." : "Tap a name when a prayer is answered.")
                .font(.plain(15))
        }
    }

    private var entries: some View {
        VStack(alignment: .leading, spacing: 0) {
            SmallHeading("Entries").padding(.bottom, 8)
            Rule()
            if store.library.entries.isEmpty {
                Text("What you write is kept here, and only on this iPhone.").font(.plain(15)).padding(.top, 12)
            }
            LazyVStack(spacing: 0) {
                ForEach(store.library.entries) { entry in
                    Button { app.sheet = .entry(entry) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Text(entry.name).font(.display(23)).multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                                Text(store.label(day: entry.date)).font(.plain(14)).fixedSize()
                            }
                            Text(entry.text).font(.plain(16)).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 14)
                        .contentShape(.rect)
                        .overlay(alignment: .bottom) { Rule() }
                    }
                    .buttonStyle(Pressed())
                }
            }
        }
    }
}
