import SwiftUI

/// わたしの冬服の棚：仕上げた 1 枚ずつ（穴もそのまま残る）
struct WardrobeView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.locale) private var locale
    @Environment(\.horizontalSizeClass) private var hSize

    var body: some View {
        let items = app.progress.wardrobe
        ZStack {
            Theme.roomBackground().ignoresSafeArea()
            VStack(spacing: 12) {
                HStack {
                    Button {
                        if !app.path.isEmpty { app.path.removeLast() }
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 17, weight: .heavy))
                            .foregroundStyle(Theme.cream)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(Theme.feltHigh))
                    }
                    .accessibilityLabel(Text("部屋へ戻る"))
                    .accessibilityIdentifier("wardrobe.back")
                    VStack(alignment: .leading, spacing: 0) {
                        Text("冬服の棚")
                            .font(Theme.title(26))
                            .foregroundStyle(Theme.cream)
                        Text("\(items.count) 枚・穴ひとつない 1 枚は \(items.filter { $0.holes == 0 }.count) 枚")
                            .font(Theme.caption)
                            .foregroundStyle(Theme.creamSoft)
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
                if items.isEmpty {
                    Spacer()
                    VStack(spacing: 14) {
                        YarnBall(color: Theme.berry)
                            .frame(width: 72, height: 72)
                        Text("まだ 1 枚もありません")
                            .font(Theme.heading(20))
                            .foregroundStyle(Theme.cream)
                        Text("今夜の一曲を編みあげると、ここに並びます。穴のある 1 枚も、その夜の記録")
                            .font(Theme.body)
                            .foregroundStyle(Theme.creamSoft)
                            .multilineTextAlignment(.center)
                    }
                    .padding(24)
                    .feltPlate()
                    .padding(.horizontal, 24)
                    Spacer()
                } else {
                    ScrollView {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: hSize == .regular ? 4 : 2), spacing: 12) {
                            ForEach(items) { sweater in
                                card(sweater)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 110)
                    }
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .safeAreaInset(edge: .bottom) {
            Button {
                app.path.removeAll()
                app.open(app.dailySong)
            } label: {
                Text(app.progress.dailyDone.contains(app.today) ? L("今夜の一曲をもう一度") : L("今夜の一曲を編む"))
            }
            .buttonStyle(YarnButtonStyle())
            .accessibilityIdentifier("main.wardrobe.knit")
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: 560)
        }
    }

    private func card(_ sweater: Sweater) -> some View {
        let song = Catalog.song(sweater.songID)
        return VStack(spacing: 6) {
            SweaterView(stitches: Chart.stitches(motif: song.motif), results: sweater.results, palette: sweater.palette)
                .frame(height: 120)
            Text(song.title(locale))
                .font(Theme.label)
                .foregroundStyle(Theme.cream)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            HStack(spacing: 6) {
                Text(sweater.difficulty.nameKey)
                    .font(Theme.caption)
                    .foregroundStyle(Theme.creamSoft)
                StarRow(stars: sweater.stars, size: 11)
            }
            Text(sweater.holes == 0 ? L("穴なし") : L("穴 \(sweater.holes)"))
                .font(Theme.caption)
                .foregroundStyle(sweater.holes == 0 ? Theme.gold : Theme.creamSoft)
        }
        .padding(12)
        .feltPlate()
    }
}
