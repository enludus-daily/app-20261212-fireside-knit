import StoreKit
import SwiftUI

/// Pro（買い切り）。初めて仕上げた日の直後と、鍵のかかった曲・練習・毛糸の色を開こうとしたときだけ出す
struct PaywallView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var busy = false
    @State private var message: LocalizedStringKey?

    var body: some View {
        ZStack {
            Theme.roomBackground().ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    HStack {
                        Spacer()
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.headline)
                                .foregroundStyle(Theme.cream)
                                .frame(width: 44, height: 44)
                                .background(Circle().fill(Theme.feltHigh))
                        }
                        .accessibilityLabel(Text("閉じる"))
                        .accessibilityIdentifier("paywall.close")
                    }
                    Text("だんろの編みもの Pro")
                        .font(Theme.title(28))
                        .foregroundStyle(Theme.cream)
                        .multilineTextAlignment(.center)
                    Text(app.isPro ? L("Pro を使っています。ありがとうございます") : L("冬じゅう編める。1 回の買い切りで、ずっと"))
                        .font(Theme.body)
                        .foregroundStyle(Theme.creamSoft)
                        .multilineTextAlignment(.center)
                    sampleShelf
                    VStack(spacing: 10) {
                        feature(icon: "music.note.list", title: "曲が 10 → 30", detail: "北欧のばら・アランの縄・ふくろうの夜など 20 曲と、その模様")
                        feature(icon: "tortoise.fill", title: "練習（ゆっくり・ほつれない）", detail: "速さ 4 分の 3。むずかしい曲の、つまずく所だけをくり返せる")
                        feature(icon: "paintpalette.fill", title: "毛糸の色 3 → 8", detail: "夜の紺 × 雪、すもも × 金、ばら × ミルクなど")
                        feature(icon: "gift.fill", title: "今夜の一曲は、Pro の曲も無料", detail: "日によって Pro の曲が選ばれる。買う前に 1 曲ためせる")
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 180)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                if let message {
                    Text(message).font(Theme.caption).foregroundStyle(Theme.cream)
                }
                buyButton
                Button {
                    Task {
                        busy = true
                        await app.store.restore()
                        busy = false
                        message = app.isPro ? L("購入を復元しました") : L("復元できる購入が見つかりません")
                    }
                } label: {
                    Text("購入を復元")
                        .font(Theme.label)
                        .foregroundStyle(Theme.flame)
                        .frame(minHeight: 44)
                }
                .accessibilityIdentifier("paywall.restore")
                Text("1 回の買い切り。広告なし。家族で共有できます。")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.creamSoft)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(Theme.feltHigh.ignoresSafeArea().allowsHitTesting(false))
        }
        .disabled(busy)
    }

    /// Pro の曲の模様の見本
    private var sampleShelf: some View {
        HStack(spacing: 10) {
            ForEach([11, 12, 13, 19], id: \.self) { id in
                MotifPreview(song: Catalog.song(id), palette: YarnPalette.allCases[id % YarnPalette.allCases.count])
                    .frame(width: 58, height: 58)
            }
        }
        .padding(12)
        .feltPlate()
    }

    @ViewBuilder
    private var buyButton: some View {
        if app.isPro {
            Button { dismiss() } label: { Text("暖炉の前へ戻る") }
                .buttonStyle(YarnButtonStyle())
        } else if let product = app.store.products.first {
            Button {
                Task {
                    busy = true
                    let outcome = await app.store.purchase(product)
                    busy = false
                    switch outcome {
                    case .purchased: message = "ありがとうございます。30 曲が開きました"
                    case .pending: message = "承認を待っています"
                    case .cancelled: message = nil
                    case .failed: message = "購入できませんでした。時間をおいてもう一度"
                    }
                }
            } label: {
                Text("Pro にする \(product.displayPrice)（買い切り）")
            }
            .buttonStyle(YarnButtonStyle())
            .accessibilityIdentifier("paywall.buy")
        } else {
            VStack(spacing: 6) {
                Text(app.store.loadState == .loading ? L("読み込み中…") : L("いまは購入できません。通信を確かめて、あとでもう一度"))
                    .font(Theme.label)
                    .foregroundStyle(Theme.cream)
                    .multilineTextAlignment(.center)
                Button {
                    Task { await app.store.load() }
                } label: {
                    Text("もう一度読み込む")
                }
                .buttonStyle(YarnButtonStyle(prominent: false))
            }
        }
    }

    private func feature(icon: String, title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                YarnBall(color: Theme.ember)
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.cream)
            }
            .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.label).foregroundStyle(Theme.cream)
                Text(detail).font(Theme.caption).foregroundStyle(Theme.creamSoft).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .feltPlate()
    }
}
