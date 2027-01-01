import OasisCore
import SwiftUI

/// The loudness of a voice, as bars. The part that was heard is darker.
struct VoiceBars: View {
    let levels: [Float]
    var heard = 1.0
    var color = Color.sage

    var body: some View {
        GeometryReader { space in
            HStack(spacing: 0) {
                ForEach(levels.indices, id: \.self) { index in
                    Capsule()
                        .fill(Double(index) < heard * Double(levels.count) ? color : Color(0xA9B39B))
                        .frame(width: 3, height: max(4, space.size.height * CGFloat(levels[index])))
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .accessibilityHidden(true)
    }
}

/// An entry's recording, to listen to.
struct VoiceBar: View {
    @Environment(VoicePlayer.self) private var player
    let recording: Recording
    @State private var levels = [Float](repeating: 0.12, count: VoiceRecorder.bars)

    var body: some View {
        HStack(spacing: 12) {
            Button { player.toggle(recording) } label: {
                Image(systemName: player.isPlaying(recording) ? "pause.fill" : "play.fill")
                    .font(.system(size: 17))
                    .foregroundStyle(.white)
                    .frame(width: Theme.touch, height: Theme.touch)
                    .background(Color.sageDeep, in: .circle)
                    .contentShape(.circle)
            }
            .buttonStyle(Pressed())
            .disabled(!player.canPlay(recording))
            .accessibilityLabel(player.isPlaying(recording) ? "Pause" : "Play the recording")
            .accessibilityValue(recording.spokenLength)
            VoiceBars(levels: levels, heard: player.progress(of: recording), color: .sageDeep).frame(height: 32)
            Text(player.time(of: recording)).font(.plain(15)).monospacedDigit().foregroundStyle(Color.soft).accessibilityHidden(true)
        }
        .padding(6)
        .padding(.trailing, 10)
        .background(Color.cream, in: Capsule(style: .circular))
        .task(id: recording.file) {
            guard let url = player.url(of: recording) else { return levels = Demo.levels }
            if let bars = await Loudness.bars(of: url, count: VoiceRecorder.bars) { levels = bars }
        }
    }
}

/// Plays a recording in the list of entries.
struct ListenButton: View {
    @Environment(VoicePlayer.self) private var player
    let recording: Recording

    var body: some View {
        let isPlaying = player.isPlaying(recording)
        Button { player.toggle(recording) } label: {
            HStack(spacing: 8) {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill").font(.system(size: 14))
                Text("\(isPlaying ? "Pause" : "Listen"), \(player.time(of: recording))").font(.plain(15, .semibold)).monospacedDigit()
            }
            .foregroundStyle(Color.sageDeep)
            .padding(.leading, 14)
            .padding(.trailing, 16)
            .frame(minHeight: Theme.touch)
            .background(Color.cream, in: Capsule(style: .circular))
            .contentShape(.capsule)
        }
        .buttonStyle(Pressed())
        .disabled(!player.canPlay(recording))
        .accessibilityLabel(isPlaying ? "Pause" : "Listen")
        .accessibilityValue(recording.spokenLength)
    }
}

extension Recording {
    /// For VoiceOver, such as "1 minute, 5 seconds".
    var spokenLength: String {
        Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .wide))
    }
}
