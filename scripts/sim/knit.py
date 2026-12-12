"""決まり（譜面・判定・ほつれ）の Python の写し。Swift の Knit.swift と同じ数字で、テストの範囲を決めるために使う。
python3 scripts/sim/knit.py"""
import math, random

PERFECT, GOOD, CATCH = 0.040, 0.090, 0.150
HOLD = 0.18
W = 12
STEPS = {"easy": [1.0], "normal": [0.5, 0.5, 1.0], "hard": [0.5, 0.5, 0.25, 0.5, 0.5]}
COUNT_IN = 4.0

def stitches(motif):
    rows = []
    rows.append("kpkpkpkpkpkp"); rows.append("kpkpkpkpkpkp")
    for r in reversed(motif):
        rows.append(r)
    out = []; prev = "."
    for ri, r in enumerate(rows):
        for c in r:
            if ri < 2:
                out.append(("purl" if c == "p" else "knit", "."))
            else:
                col = "#" if c == "#" else "."
                kind = "swap" if col != prev else ("purl" if c == "p" else "knit")
                out.append((kind, col)); prev = col
    return out

def chart(motif, diff, bpm):
    st = stitches(motif); pat = STEPS[diff]
    beat = COUNT_IN; notes = []; debt = 0.0; k = 0
    for i, (kind, col) in enumerate(st):
        notes.append((beat * 60 / bpm, kind))
        step = pat[k % len(pat)]; k += 1
        if kind != "knit" and step < 0.5:
            debt += 0.5 - step; step = 0.5
        elif kind == "knit" and debt > 0 and step >= 0.5 and i + 1 < len(st) and st[i+1][0] == "knit":
            debt -= 0.25; step -= 0.25
        beat += step
    return notes, beat - COUNT_IN

class Session:
    def __init__(s, notes, unravel=True):
        s.notes = notes; s.res = [None]*len(notes); s.holes = 0; s.limit = int(len(notes) * 0.10)
        s.pending = None; s.dead = False; s.unravel = unravel
    def judge(s, i, r):
        s.res[i] = r
        if r == "hole":
            s.holes += 1
            if s.unravel and s.holes > s.limit: s.dead = True
    def press(s, t):
        s.pending = t
    def resolve(s, kind):
        """いちばん早い、まだ編んでいない目（受け付けの幅 ±150ms の中）を判定する"""
        t = s.pending; s.pending = None
        for i, (nt, nk) in enumerate(s.notes):
            if s.res[i] is not None: continue
            if nt - t > CATCH: return None
            d = abs(nt - t)
            if d <= CATCH:
                r = "hole" if nk != kind or d > GOOD else ("perfect" if d <= PERFECT else "good")
                s.judge(i, r); return r
        return None
    def tick(s, now):
        if s.pending is not None and now - s.pending >= HOLD: s.resolve("purl")
        horizon = now if s.pending is None else min(now, s.pending)
        for i, (nt, nk) in enumerate(s.notes):
            if s.res[i] is None and nt + GOOD < horizon - 1e-9 and not (s.pending is not None and nt + CATCH >= s.pending):
                s.judge(i, "hole")

def play(notes, err, rng, wrong=0.0, unravel=True):
    s = Session(notes, unravel)
    for i, (nt, kind) in enumerate(notes):
        if s.dead: break
        t = nt + err(rng)
        s.tick(t)
        k = kind if rng.random() >= wrong else rng.choice([x for x in ("knit","purl","swap") if x != kind])
        s.press(t)
        if k == "knit": s.resolve("knit")
        elif k == "swap": s.resolve("swap")
        else: s.tick(t + HOLD)
    s.tick(notes[-1][0] + 1)
    return s

def random_player(notes, rng):
    s = Session(notes); t = notes[0][0] - 1; end = notes[-1][0] + 1
    while t < end and not s.dead:
        t += rng.uniform(0.15, 0.6)
        s.tick(t); s.press(t)
        k = rng.choice(["knit", "purl", "swap"])
        if k == "purl": s.tick(t + HOLD)
        else: s.resolve(k)
    s.tick(end + 1); return s

if __name__ == "__main__":
    import motifs
    rng = random.Random(7)
    worst = 0
    for i, song in enumerate(motifs.SONGS):
        m = motifs.rows(song[5]); bpm = song[2]
        for diff in ("easy", "normal", "hard"):
            notes, beats = chart(m, diff, bpm)
            worst = max(worst, max(play(notes, lambda r: r.uniform(-0.035, 0.035), rng).holes for _ in range(20)))
            if diff == "normal":
                wob = [play(notes, lambda r: max(-0.1, min(0.1, r.gauss(0, 0.045))), rng, unravel=False).holes for _ in range(100)]
                sl = sum(play(notes, lambda r: r.gauss(0, 0.05), rng, wrong=0.02).dead for _ in range(200)) / 200
                rnd = sum(random_player(notes, rng).dead for _ in range(50)) / 50
                print(f"{i+1:2} {song[1]:18} n={len(notes)} dens={len(notes)/beats:.2f} len={notes[-1][0]:.0f}s wobble={sum(wob)/100:.1f} sloppy-unravel={sl:.2f} random={rnd:.2f}")
            if diff == "hard": print("    hard dens", round(len(notes)/beats, 2), "len", round(notes[-1][0]))
    print("perfect worst holes", worst)
