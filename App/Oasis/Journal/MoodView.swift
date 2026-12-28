import OasisCore
import SwiftUI

/// Three questions about how someone feels, as in Apple Health, which has no window for other apps.
/// Done works after each of them.
struct MoodView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(AppModel.self) private var app
    @Environment(HealthLog.self) private var health
    let place: AppModel.MoodFor

    @State private var step = Demo.moodStep
    @State private var pleasantness = 1.0
    @State private var words: [Feeling] = []
    @State private var causes: [Cause] = []

    private var level: Int { Int(pleasantness.rounded()) }

    var body: some View {
        VStack(spacing: 0) {
            top
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Title(["How do you feel right now?", "What describes it best?", "What is behind it?"][step], size: 30)
                        .foregroundStyle(Color.forest)
                    switch step {
                    case 0: feeling
                    case 1: pills(Feeling.fitting(level), \.title, $words)
                    default: pills(Cause.allCases, \.title, $causes)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 22)
                .padding(.vertical, 16)
            }
            .scrollBounceBehavior(.basedOnSize)
            VStack(spacing: 10) {
                Text(health.isSaving(.moods) ? "Also saved to Apple Health." : "Kept in Oasis only.")
                    .font(.plain(14)).foregroundStyle(Color.soft)
                MainButton(title: step == 2 ? "Done" : "Next") { step == 2 ? finish() : go(to: step + 1) }
            }
            .padding(.horizontal, Theme.margin)
            .padding(.vertical, 10)
        }
        .presentationDetents([.fraction(0.8), .large])
        .presentationCornerRadius(32)
        .onChange(of: level) { words = [] }
        .sensoryFeedback(.selection, trigger: level)
    }

    private func go(to next: Int) { withAnimation(.easeInOut(duration: 0.2)) { step = next } }

    private func finish() {
        app.set(Mood(level, words: words, causes: causes), for: place)
        dismiss()
    }

    private var top: some View {
        ZStack {
            HStack(spacing: 8) {
                ForEach(0..<3) { index in
                    Capsule().fill(index == step ? Color.sageDeep : .sage.opacity(0.4)).frame(width: index == step ? 24 : 7, height: 7)
                }
            }
            .frame(minHeight: Theme.touch)
            .accessibilityElement()
            .accessibilityLabel("Question \(step + 1) of 3")
            .contentShape(.accessibility, .rect)
            HStack {
                RoundButton(icon: step == 0 ? "xmark" : "chevron.left", label: step == 0 ? "Close" : "Back") {
                    step == 0 ? dismiss() : go(to: step - 1)
                }
                Spacer()
                if step < 2 { LinkButton(title: "Done", action: finish) }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
    }

    // MARK: The first question

    private static let suns: [UInt32] = [0x7C7F9A, 0x8C93A8, 0x9FAFAE, 0xB4C29E, 0xDFCB87, 0xEFC45F, 0xF0B254]
    private static let skies: [UInt32] = [0xE4E5EA, 0xE8EAEB, 0xEDF0E9, 0xF3F3E6, 0xFAF3DE, 0xFCF1D3, 0xFDEBC8]

    private var sky: some View {
        let index = level + 3, radius = 44 + CGFloat(index) * 3
        return ZStack(alignment: .bottom) {
            Color(Self.skies[index])
            ZStack {
                Circle().fill(Color(Self.suns[index]).opacity(0.3)).frame(width: radius * 3, height: radius * 3)
                Circle().fill(Color(Self.suns[index])).frame(width: radius * 2, height: radius * 2)
            }
            .offset(y: radius * 1.5 - 60 - 36 - CGFloat(level) * 17)
            Color(0x8FB6B2).frame(height: 60)
                .overlay(alignment: .top) {
                    Ripples().stroke(.white.opacity(0.7), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .frame(width: 130, height: 36).padding(.top, 14)
                }
        }
        .frame(height: 230)
        .clipShape(.rect(cornerRadius: Theme.corner))
        .animation(reduceMotion ? nil : .smooth(duration: 0.4), value: level)
        .accessibilityHidden(true)
    }

    /// With large text the slider comes before the picture, so that it is in view.
    private var feeling: some View {
        let isLarge = typeSize.isAccessibilitySize
        return VStack(spacing: 16) {
            if !isLarge { sky }
            Text(Mood.name(level)).font(.display(28)).foregroundStyle(Color.forest).accessibilityHidden(true)
            VStack(spacing: 2) {
                Slider(value: $pleasantness, in: -3...3, step: 1) { Text("How pleasant") }
                    .accessibilityValue(Mood.name(level))
                    .frame(minHeight: Theme.touch)
                HStack {
                    Text("Very unpleasant")
                    Spacer()
                    Text("Very pleasant")
                }
                .font(.plain(14))
                .foregroundStyle(Color.soft)
                .accessibilityHidden(true)
            }
            if isLarge { sky }
        }
    }

    // MARK: The other two

    private func pills<Item: Identifiable & Equatable>(
        _ items: [Item], _ title: @escaping (Item) -> String, _ chosen: Binding<[Item]>
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Flow(spacing: 8, lineSpacing: 8) {
                ForEach(items) { item in
                    Pill(title: title(item), isOn: chosen.wrappedValue.contains(item)) {
                        if let index = chosen.wrappedValue.firstIndex(of: item) {
                            chosen.wrappedValue.remove(at: index)
                        } else {
                            chosen.wrappedValue.append(item)
                        }
                    }
                }
            }
            Text("Choose as many as you like.").font(.plain(14)).foregroundStyle(Color.soft)
        }
    }
}
