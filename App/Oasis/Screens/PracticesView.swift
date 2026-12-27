import OasisCore
import SwiftUI

struct PracticesView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Title("Practices", size: 56)
                    Spacer()
                    IconButton(icon: "gearshape", label: "Settings") { app.sheet = .settings }.padding(.trailing, -13)
                }
                Text("Any time, on their own.").font(.plain(18)).padding(.top, 10).padding(.bottom, 20)
                Rule()
                ForEach(Practice.allCases) { practice in
                    Button { app.practice(practice) } label: {
                        HStack {
                            Text(practice.title).font(.display(28))
                            Spacer()
                            Text("\(practice.defaultMinutes) min").font(.plain(15))
                        }
                        .frame(minHeight: 61)
                        .contentShape(.rect)
                    }
                    .buttonStyle(Pressed())
                    Rule()
                }
            }
            .padding(.horizontal, Theme.margin)
            .padding(.top, 12)
            .padding(.bottom, 20)
        }
    }
}
