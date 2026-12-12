import SwiftUI

/// 暖炉の部屋（ホーム）：窓の雪・暖炉の火・物干しの冬服、今夜の一曲、曲の棚
struct HomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var hSize
    @Environment(\.locale) private var locale

    var body: some View {
        ZStack {
            Theme.roomBackground().ignoresSafeArea()
            if hSize == .regular {
                HStack(alignment: .top, spacing: 20) {
                    ScrollView {
                        VStack(spacing: 14) {
                            header
                            RoomScene()
                                .frame(height: 200)
                            dailyCard
                            winterStrip
                        }
                        .padding(.bottom, 20)
                    }
                    .frame(maxWidth: .infinity)
                    ScrollView {
                        songList
                            .padding(.bottom, 20)
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
            } else {
                ScrollView {
                    VStack(spacing: 14) {
                        header
                        RoomScene()
                            .frame(height: 210)
                        dailyCard
                        winterStrip
                        songList
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 150)
                }
            }
        }
        .safeAreaInset(edge: .bottom) { bottomBar }
    }

    // MARK: 上

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                Text("だんろの編みもの")
                    .font(Theme.title(26))
                    .foregroundStyle(Theme.cream)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text("拍に合わせて、冬服を 1 枚")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.creamSoft)
            }
            Spacer(minLength: 4)
            let streak = app.progress.streak(today: app.today)
            HStack(spacing: 4) {
                Image(systemName: "flame.fill").foregroundStyle(streak > 0 ? Theme.flame : Theme.creamSoft)
                Text(verbatim: String(streak))
                    .font(Theme.number(18))
                    .foregroundStyle(Theme.cream)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Capsule().fill(Theme.feltHigh))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("続けて編んだ日 \(streak)"))
            Button {
                app.showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.cream)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.feltHigh))
            }
            .accessibilityLabel(Text("設定"))
            .accessibilityIdentifier("home.settings")
        }
        .padding(.top, 6)
    }

    // MARK: 今夜の一曲

    private var dailyCard: some View {
        let song = app.dailySong
        let done = app.progress.dailyDone.contains(app.today)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                MotifPreview(song: song, sweater: app.progress.sweater(song.id, app.settings.difficulty), palette: app.palette)
                    .frame(width: 62, height: 62)
                VStack(alignment: .leading, spacing: 3) {
                    Text(done ? L("今夜の一曲・編みあげた") : L("今夜の一曲"))
                        .font(Theme.caption)
                        .foregroundStyle(done ? Theme.pine : Theme.flame)
                    Text(song.title(locale))
                        .font(Theme.heading(21))
                        .foregroundStyle(Theme.cream)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    HStack(spacing: 8) {
                        Text("♩\(Int(song.bpm))")
                            .font(Theme.number(13))
                            .foregroundStyle(Theme.creamSoft)
                        if song.isPro {
                            Text("Pro の曲を今夜だけ")
                                .font(Theme.caption)
                                .foregroundStyle(Theme.gold)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        StarRow(stars: app.progress.stars(for: song.id), size: 12)
                    }
                }
                Spacer(minLength: 0)
            }
            difficultyPicker
        }
        .padding(16)
        .feltPlate(fill: Theme.feltHigh, radius: Theme.radiusL)
    }

    private var difficultyPicker: some View {
        HStack(spacing: 6) {
            ForEach(Difficulty.allCases) { d in
                Button {
                    SongPlayer.shared.tap()
                    app.settings.difficulty = d
                } label: {
                    Text(d.nameKey)
                        .font(Theme.label)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(app.settings.difficulty == d ? Theme.night : Theme.cream)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(Capsule().fill(app.settings.difficulty == d ? Theme.flame : Theme.felt))
                }
                .accessibilityAddTraits(app.settings.difficulty == d ? .isSelected : [])
                .accessibilityIdentifier("home.difficulty.\(d.rawValue)")
            }
            Button {
                app.open(app.dailySong, practice: true)
            } label: {
                HStack(spacing: 3) {
                    if !app.isPro { Image(systemName: "lock.fill").font(.system(size: 10, weight: .bold)) }
                    Text("練習")
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .font(Theme.label)
                .foregroundStyle(Theme.cream)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(Capsule().stroke(Theme.pine, lineWidth: 2))
            }
            .accessibilityIdentifier("home.practice")
        }
    }

    // MARK: この冬の 14 日

    private var winterStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("この冬の編みもの")
                    .font(Theme.label)
                    .foregroundStyle(Theme.cream)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 6)
                Text("\(app.progress.best.count) 枚・\(app.progress.totalStitches) 目")
                    .font(Theme.number(13))
                    .foregroundStyle(Theme.creamSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            HStack(spacing: 0) {
                ForEach(0..<14, id: \.self) { i in
                    let day = app.today - 13 + i
                    let knit = app.progress.knitDays.contains(day)
                    YarnBall(color: knit ? (app.progress.dailyDone.contains(day) ? Theme.flame : Theme.berry) : Theme.creamSoft, filled: knit)
                        .frame(width: 17, height: 17)
                        .frame(maxWidth: .infinity)
                        .overlay(alignment: .bottom) {
                            if day == app.today {
                                Capsule().fill(Theme.flame).frame(width: 10, height: 3).offset(y: 7)
                            }
                        }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("この 14 日で編んだ日 \(knitDaysInStrip)"))
        }
        .padding(14)
        .feltPlate()
    }

    private var knitDaysInStrip: Int { (0..<14).filter { app.progress.knitDays.contains(app.today - $0) }.count }

    // MARK: 曲の棚

    private var songList: some View {
        LazyVStack(spacing: 10) {
            HStack {
                Text("曲の棚")
                    .font(Theme.heading(19))
                    .foregroundStyle(Theme.cream)
                Spacer()
                Text(app.isPro ? L("30 曲") : L("10 曲・Pro で 30 曲"))
                    .font(Theme.caption)
                    .foregroundStyle(Theme.creamSoft)
            }
            .padding(.top, 4)
            ForEach(Catalog.songs) { song in
                songRow(song)
            }
        }
    }

    private func songRow(_ song: Song) -> some View {
        let locked = !app.canPlay(song)
        return Button {
            SongPlayer.shared.tap()
            app.open(song)
        } label: {
            HStack(spacing: 12) {
                MotifPreview(song: song, sweater: app.progress.sweater(song.id, app.settings.difficulty), palette: app.palette)
                    .frame(width: 46, height: 46)
                    .opacity(locked ? 0.45 : 1)
                VStack(alignment: .leading, spacing: 2) {
                    Text(song.title(locale))
                        .font(Theme.label)
                        .foregroundStyle(Theme.cream)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("♩\(Int(song.bpm))")
                        .font(Theme.number(12))
                        .foregroundStyle(Theme.creamSoft)
                }
                Spacer(minLength: 4)
                if locked {
                    Label("Pro", systemImage: "lock.fill")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.gold)
                } else {
                    StarRow(stars: app.progress.stars(for: song.id), size: 13)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(minHeight: 64)
            .feltPlate(radius: Theme.radiusM)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.song.\(song.id)")
    }

    // MARK: 下に固定

    private var bottomBar: some View {
        HStack(spacing: 10) {
            Button {
                SongPlayer.shared.tap()
                app.path.append(.wardrobe)
            } label: {
                Label("冬服の棚", systemImage: "hanger")
            }
            .buttonStyle(YarnButtonStyle(prominent: false))
            .frame(width: 150)
            .accessibilityIdentifier("main.wardrobe")
            Button {
                SongPlayer.shared.tap()
                app.open(app.dailySong)
            } label: {
                Text("今夜の一曲を編む")
            }
            .buttonStyle(YarnButtonStyle())
            .accessibilityIdentifier("main.daily")
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(colors: [Theme.roomWarm.opacity(0), Theme.roomWarm], startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        )
    }
}

extension Difficulty {
    var nameKey: LocalizedStringKey {
        switch self {
        case .easy: "やさしい"
        case .normal: "ふつう"
        case .hard: "むずかしい"
        }
    }
}

/// 模様の小さな見本（四角いマス。編んだ 1 枚があれば、その穴も見える）
struct MotifPreview: View {
    let song: Song
    var sweater: Sweater?
    let palette: YarnPalette

    var body: some View {
        Canvas { ctx, size in
            let stitches = Chart.stitches(motif: song.motif)
            let rows = stitches.count / Rules.width
            let s = min(size.width / CGFloat(Rules.width), size.height / CGFloat(rows))
            let x0 = (size.width - s * CGFloat(Rules.width)) / 2
            let y0 = (size.height - s * CGFloat(rows)) / 2
            let bg = Path(roundedRect: CGRect(x: x0 - 2, y: y0 - 2, width: s * CGFloat(Rules.width) + 4, height: s * CGFloat(rows) + 4), cornerRadius: 5)
            ctx.fill(bg, with: .color(palette.main))
            let results = sweater?.results ?? []
            for (i, st) in stitches.enumerated() {
                let rect = CGRect(x: x0 + CGFloat(st.column) * s, y: y0 + CGFloat(rows - 1 - st.row) * s, width: s, height: s)
                if i < results.count, results[i] == .hole {
                    ctx.fill(Path(ellipseIn: rect.insetBy(dx: s * 0.15, dy: s * 0.15)), with: .color(Theme.night))
                } else if st.contrast {
                    ctx.fill(Path(rect.insetBy(dx: s * 0.06, dy: s * 0.06)), with: .color(palette.contrast))
                } else if st.kind == .purl {
                    ctx.fill(Path(rect.insetBy(dx: s * 0.05, dy: s * 0.3)), with: .color(.black.opacity(0.2)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
