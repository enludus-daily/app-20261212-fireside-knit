import SwiftUI

/// 設定（音・振動・叩く時刻の調整・毛糸の色・遊び方・Pro・プライバシー）
struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var app = app
        NavigationStack {
            Form {
                Section {
                    Toggle("曲", isOn: $app.settings.music)
                    Toggle("効果音", isOn: $app.settings.effects)
                    Toggle("振動", isOn: $app.settings.haptics)
                } header: {
                    Text("音と振動")
                }
                Section {
                    Stepper(value: $app.settings.offsetMS, in: -120...120, step: 10) {
                        HStack {
                            Text("叩く時刻の調整")
                            Spacer()
                            Text(verbatim: "\(app.settings.offsetMS > 0 ? "+" : "")\(app.settings.offsetMS) ms")
                                .font(Theme.number(15))
                        }
                    }
                } header: {
                    Text("タイミング")
                } footer: {
                    Text("いつも「おそい」と出るなら + に、イヤホンで音が遅れるときも + に")
                }
                Section {
                    ForEach(YarnPalette.allCases) { p in
                        Button {
                            if p.isPro && !app.isPro { app.showPaywall = true } else { app.settings.palette = p }
                        } label: {
                            HStack {
                                YarnBall(color: p.main).frame(width: 22, height: 22)
                                YarnBall(color: p.contrast).frame(width: 16, height: 16)
                                Text(p.nameKey).foregroundStyle(Theme.cream)
                                Spacer()
                                if app.palette == p {
                                    Image(systemName: "checkmark").foregroundStyle(Theme.flame)
                                } else if p.isPro && !app.isPro {
                                    Text("Pro").font(Theme.caption).foregroundStyle(Theme.gold)
                                }
                            }
                        }
                    }
                } header: {
                    Text("毛糸の色")
                }
                Section {
                    Button("遊び方をもう一度見る") {
                        dismiss()
                        app.showOnboarding = true
                    }
                    Button(app.isPro ? L("Pro を使っています") : L("Pro について")) { app.showPaywall = true }
                    Button("購入を復元") { Task { await app.store.restore() } }
                } header: {
                    Text("Pro と遊び方")
                }
                Section {
                    Text("記録は、この端末の中だけに保存します。外に送らず、広告も解析もありません。曲と効果音は、このアプリの中で合成しています。")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.creamSoft)
                } header: {
                    Text("プライバシー")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.roomBackground().ignoresSafeArea())
            .foregroundStyle(Theme.cream)
            .navigationTitle(Text("設定"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("閉じる") { dismiss() }
                        .accessibilityIdentifier("settings.close")
                }
            }
        }
        .tint(Theme.flame)
        .preferredColorScheme(.dark)
    }
}
