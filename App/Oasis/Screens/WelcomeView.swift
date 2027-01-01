import OasisCore
import SwiftUI

/// Four pages, shown once.
struct WelcomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(OasisStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var page = Demo.welcomePage

    private static let words = [
        ("Welcome to Oasis", "A quiet place in your day. Four gentle pauses, rooted in scripture, prayer and stillness."),
        ("Four pauses a day", "Each one takes a few minutes and grows a tree of its own. If you miss one, nothing wilts."),
        ("Shape each pause", "Choose the steps, put them in your order and set how long each one takes."),
        ("Scripture, always with you", "The whole Bible works offline. Bookmark a verse in a color you like, and learn it by heart."),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                LinkButton(title: "Skip", color: .soft) { app.endWelcome() }
            }
            .padding(.horizontal, 24)
            ScrollView {
                VStack(spacing: 30) {
                    // Large text comes first, so that nobody has to scroll to it.
                    if typeSize.isAccessibilitySize {
                        words
                        picture
                    } else {
                        picture.frame(minHeight: 290)
                        words.frame(minHeight: 160, alignment: .top)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, typeSize.isAccessibilitySize ? 8 : 50)
                .id(page)
                .transition(.opacity)
            }
            .scrollBounceBehavior(.basedOnSize)
            VStack(spacing: 22) {
                HStack(spacing: 8) {
                    ForEach(Self.words.indices, id: \.self) { index in
                        Capsule().fill(index == page ? Color.sageDeep : .sage.opacity(0.4)).frame(width: index == page ? 24 : 7, height: 7)
                    }
                }
                // VoiceOver's frame is as tall as a finger, and the dots keep their place.
                .frame(height: Theme.touch)
                .accessibilityElement()
                .accessibilityLabel("Page \(page + 1) of \(Self.words.count)")
                .contentShape(.accessibility, .rect)
                .padding(.vertical, (7 - Theme.touch) / 2)
                MainButton(title: page == Self.words.count - 1 ? "Step into Oasis" : "Continue") {
                    if page == Self.words.count - 1 { return app.endWelcome() }
                    withAnimation(.easeInOut(duration: 0.3)) { page += 1 }
                }
            }
            .padding(.horizontal, Theme.margin)
            .padding(.vertical, 10)
        }
    }

    private var words: some View {
        VStack(spacing: 12) {
            Title(Self.words[page].0, size: 32).foregroundStyle(Color.forest)
            Text(Self.words[page].1).font(.plain(17)).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
    }

    @ViewBuilder private var picture: some View {
        switch page {
        case 0:
            OasisScene(time: .midday, visits: [.morning: 34, .midday: 48, .evening: 30, .night: 41])
                .frame(height: 280)
                .clipShape(.rect(cornerRadius: Theme.corner))
        case 1:
            VStack(spacing: 10) {
                ForEach(store.library.checkIns) { pause in
                    HStack(spacing: 13) {
                        Tile(icon: pause.time.icon, side: 40)
                        Text(pause.time.title).font(.plain(17, .semibold))
                        Spacer()
                        Text(store.label(minute: pause.minute)).font(.plain(15)).foregroundStyle(Color.soft)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .frame(minHeight: 62)
                    .card(20)
                    .accessibilityElement(children: .combine)
                }
            }
        case 2:
            let columns = typeSize.isAccessibilitySize ? 1 : 2
            VStack(spacing: 12) {
                ForEach(Array(stride(from: 0, to: Practice.allCases.count, by: columns)), id: \.self) { first in
                    HStack(spacing: 12) {
                        ForEach(Practice.allCases[first..<first + columns]) { practice in
                            HStack(spacing: 10) {
                                Tile(icon: practice.icon, color: practice.color)
                                Text(practice.title).font(.plain(15, .semibold)).lineLimit(2).minimumScaleFactor(0.8)
                                Spacer(minLength: 0)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, minHeight: 60)
                            .card(20)
                        }
                    }
                }
            }
        default:
            let verse = VerseRef("MAT", 11, 28)
            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: "bookmark").font(.system(size: 20)).foregroundStyle(Color.blush).accessibilityHidden(true)
                Text(Bible.text(Passage(verse)) ?? "").font(.display(25)).lineSpacing(5)
                Text(Bible.name(verse)).font(.plain(15)).foregroundStyle(Color.onForest)
            }
            .foregroundStyle(Color.cream)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
            .background(
                LinearGradient(colors: [.forest, Color(0x4D6046)], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: .rect(cornerRadius: Theme.corner))
        }
    }
}
