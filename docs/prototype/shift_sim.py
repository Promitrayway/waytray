"""Trayway rules prototype: a shift simulation plus two human-limited bots.

Run:  python docs/prototype/shift_sim.py
Prints, for every terrace dial set, how much a casual and a skilled bot earn
and how often they get 3 walk-outs, so the saucer targets in the GDD can be
set from measured numbers. The Dart engine (lib/engine/) must match these rules.
"""
import collections
import math
import random
import statistics

# ---------------------------------------------------------------- layouts
# 7 wide x 10 tall. '.' floor  '#' planter  'H' kitchen hatch  'D' dessert bar
# 'T' table  '~' puddle  'S' waiter start
LAYOUTS = {
    "bakery_a": [
        "###H###",
        "...S...",
        ".......",
        ".T...T.",
        ".......",
        "..#.#..",
        ".......",
        ".T...T.",
        ".......",
        "..T#T..",
    ],
    "bakery_b": [
        "##H####",
        "..S....",
        ".T.#.T.",
        ".......",
        "T.....T",
        "...#...",
        ".T...T.",
        ".......",
        "#.....#",
        "..T.T..",
    ],
    "fountain_a": [
        "###H###",
        "...S...",
        ".T...T.",
        "...#...",
        ".T.#.T.",
        "...#...",
        ".T...T.",
        ".......",
        "T.....T",
        "...T...",
    ],
    "fountain_b": [
        "H######",
        "S......",
        "..T.T..",
        ".#...#.",
        "T.....T",
        "..###..",
        "T.....T",
        ".#...#.",
        "..T.T..",
        ".......",
    ],
    "garden_a": [
        "###H###",
        "...S...",
        ".T.~.T.",
        "..~.~..",
        "T.....T",
        ".#.~.#.",
        "T..~..T",
        "..~.~..",
        ".T...T.",
        "...T...",
    ],
    "garden_b": [
        "##H##.#",
        "..S..~.",
        "T..#..T",
        ".~...~.",
        ".T.#.T.",
        "..~.~..",
        "T..#..T",
        ".~...~.",
        ".T...T.",
        "..T.T..",
    ],
    "harbor_a": [
        "#H###D#",
        ".S.....",
        ".T...T.",
        ".......",
        "T.#.#.T",
        ".......",
        ".T.~.T.",
        "...#...",
        "T.....T",
        "..T.T..",
    ],
    "harbor_b": [
        "H#####D",
        "S......",
        "..T.T..",
        "T.....T",
        "..#~#..",
        "T.....T",
        "..T.T..",
        ".#...#.",
        "T.....T",
        ".T...T.",
    ],
}

DIRS = [(1, 0), (-1, 0), (0, 1), (0, -1)]
DT = 0.05


def rhu(x):
    """Round half up, like Dart's round() for positive values."""
    return int(math.floor(x + 0.5))

STREAK_WINDOW = 4.0
DESSERT = 0.25  # share of orders cooked at the dessert bar


class Rng:
    """mulberry32, identical to the Dart engine's Rng."""

    def __init__(self, seed):
        self.a = seed & 0xFFFFFFFF

    def next(self):
        self.a = (self.a + 0x6D2B79F5) & 0xFFFFFFFF
        t = self.a
        t = ((t ^ (t >> 15)) * (t | 1)) & 0xFFFFFFFF
        t ^= (t + (((t ^ (t >> 7)) * (t | 61)) & 0xFFFFFFFF)) & 0xFFFFFFFF
        return ((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0


class Shift:
    def __init__(self, layout, dials, seed, capacity=2, speed=3.0):
        self.g = [list(r) for r in LAYOUTS[layout]]
        self.h, self.w = len(self.g), len(self.g[0])
        self.d = dials
        self.rng = Rng(seed)
        self.t = 0.0
        self.capacity = capacity
        self.base_speed = speed
        self.tables = []  # (x, y)
        self.hatches = {}
        for y, row in enumerate(self.g):
            for x, c in enumerate(row):
                if c == "T":
                    self.tables.append((x, y))
                elif c in "HD":
                    self.hatches[c] = (x, y)
                elif c == "S":
                    self.pos = (x, y)
                    self.g[y][x] = "."
        self.tables = self.tables[: dials["tables"]]
        # guest state per table: None or dict
        self.guest = {t: None for t in self.tables}
        self.next_arrive = 1.0  # one arrival clock for the whole terrace
        self.counter = {"H": [], "D": []}  # plates ready: table ids
        self.tray = []
        self.path = []
        self.move_prog = 0.0
        self.stall = 0.0
        self.cup_t = 0.0
        self.cup_cell = None
        self.next_cup = 18.0
        self.cat = None
        if dials.get("cat"):
            self.cat = self.random_floor()
            self.cat_timer = 1.5
        self.tips = 0
        self.huffs = 0
        self.served = 0
        self.streak = 0
        self.last_serve = -99.0
        self.best_streak = 0

    # ---- helpers
    def floor(self, x, y):
        return 0 <= x < self.w and 0 <= y < self.h and self.g[y][x] in ".~"

    def random_floor(self):
        cells = [(x, y) for y in range(self.h) for x in range(self.w) if self.floor(x, y)]
        return cells[int(self.rng.next() * len(cells))]

    def rush(self):
        r = self.d.get("rush")
        return r is not None and r <= self.t < r + 12

    def speed(self):
        s = self.base_speed
        if self.cup_t > 0:
            s *= 1.5
        x, y = self.pos
        if self.g[y][x] == "~":
            s *= 0.5
        return s

    def adjacent(self, a, b):
        return abs(a[0] - b[0]) + abs(a[1] - b[1]) == 1

    # ---- rules
    def step(self):
        d = self.d
        self.t += DT
        if self.cup_t > 0:
            self.cup_t -= DT
        # arrivals and patience
        gap = d["arrive"] / (2 if self.rush() else 1)
        if self.t >= self.next_arrive:
            free = [tb for tb in self.tables if self.guest[tb] is None]
            if free:
                tb = free[int(self.rng.next() * len(free))]
                vip = d.get("vip", 0) > 0 and self.rng.next() < d["vip"]
                dessert = "D" in self.hatches and self.rng.next() < DESSERT
                pat = d["patience"] * (0.7 if vip else 1.0)
                self.guest[tb] = dict(
                    state="waiting", patience=pat, left=pat, vip=vip,
                    cook=d["cook"], hatch="D" if dessert else "H")
            self.next_arrive = self.t + gap * (0.75 + 0.5 * self.rng.next())
        for tb in self.tables:
            gst = self.guest[tb]
            if gst is None:
                continue
            if gst["state"] == "waiting":
                gst["left"] -= DT
                if gst["cook"] > 0:
                    gst["cook"] -= DT
                    if gst["cook"] <= 0:
                        self.counter[gst["hatch"]].append(tb)
                if gst["left"] <= 0:
                    self.huffs += 1
                    self.streak = 0
                    self.guest[tb] = None
                    for k in self.counter:
                        if tb in self.counter[k]:
                            self.counter[k].remove(tb)
                    if tb in self.tray:
                        self.tray.remove(tb)
            elif gst["state"] == "eating":
                gst["eat"] -= DT
                if gst["eat"] <= 0:
                    self.guest[tb] = None
        # cat wanders
        if self.cat:
            self.cat_timer -= DT
            if self.cat_timer <= 0:
                self.cat_timer = 1.5
                opts = [(self.cat[0] + dx, self.cat[1] + dy) for dx, dy in DIRS
                        if self.floor(self.cat[0] + dx, self.cat[1] + dy)
                        and (self.cat[0] + dx, self.cat[1] + dy) != self.pos]
                if opts:
                    self.cat = opts[int(self.rng.next() * len(opts))]
        # cup
        if d.get("cup"):
            if self.cup_cell is None and self.t >= self.next_cup:
                self.cup_cell = self.random_floor()
            if self.cup_cell == self.pos:
                self.cup_cell = None
                self.cup_t = 6.0
                self.next_cup = self.t + 20.0
        # walking
        if self.stall > 0:
            self.stall -= DT
        elif self.path:
            self.move_prog += self.speed() * DT
            while self.move_prog >= 1 and self.path:
                nxt = self.path[0]
                if self.cat == nxt:
                    self.stall = 1.0
                    self.move_prog = 0
                    self.cat = None if False else self.cat
                    # cat hops away after the bump
                    self.cat_timer = 0
                    break
                self.path.pop(0)
                self.move_prog -= 1
                self.pos = nxt
                self.interact()
            if not self.path:
                self.move_prog = 0
        self.interact()

    def interact(self):
        # pick up
        for k, hp in self.hatches.items():
            if self.adjacent(self.pos, hp):
                while self.counter[k] and len(self.tray) < self.capacity:
                    self.tray.append(self.counter[k].pop(0))
        # deliver
        for tb in list(self.tray):
            if self.adjacent(self.pos, tb):
                gst = self.guest[tb]
                self.tray.remove(tb)
                if gst is None or gst["state"] != "waiting":
                    continue
                frac = max(0.0, gst["left"] / gst["patience"])
                if self.t - self.last_serve <= STREAK_WINDOW:
                    self.streak += 1
                else:
                    self.streak = 1
                self.best_streak = max(self.best_streak, self.streak)
                self.last_serve = self.t
                mult = min(2.0, 1 + 0.25 * (self.streak - 1))
                tip = (10 + rhu(10 * frac)) * mult
                if gst["vip"]:
                    tip *= 2
                if self.rush():
                    tip *= 2
                self.tips += rhu(tip)
                self.served += 1
                gst["state"] = "eating"
                gst["eat"] = self.d["eat"]

    def bfs_to(self, target):
        """Shortest floor path to a cell adjacent to target."""
        start = self.pos
        prev = {start: None}
        q = collections.deque([start])
        while q:
            c = q.popleft()
            if self.adjacent(c, target):
                out = []
                while c != start:
                    out.append(c)
                    c = prev[c]
                return out[::-1]
            for dx, dy in DIRS:
                n = (c[0] + dx, c[1] + dy)
                if n not in prev and self.floor(*n):
                    prev[n] = c
                    q.append(n)
        return None


def bot_plan(s, skilled):
    if s.tray:
        cands = [tb for tb in s.tray if s.guest[tb] and s.guest[tb]["state"] == "waiting"]
        if cands:
            if skilled:
                tb = min(cands, key=lambda t: s.guest[t]["left"] + 0.3 * len(s.bfs_to(t) or []))
            else:
                tb = min(cands, key=lambda t: len(s.bfs_to(t) or [0] * 99))
            want_more = any(s.counter.values()) and len(s.tray) < s.capacity
            if skilled and want_more:
                hk = min((k for k in s.counter if s.counter[k]), key=lambda k: len(s.bfs_to(s.hatches[k])))
                if len(s.bfs_to(s.hatches[hk])) <= 2:
                    return s.bfs_to(s.hatches[hk])
            return s.bfs_to(tb)
    for k in s.counter:
        if s.counter[k]:
            return s.bfs_to(s.hatches[k])
    # idle: wait by the main hatch
    return s.bfs_to(s.hatches["H"])


def play(layout, dials, seed, skilled, **kw):
    s = Shift(layout, dials, seed, **kw)
    replan = 0.4 if skilled else 1.1
    rnd = random.Random(seed * 7 + skilled)
    timer = 0.0
    while s.t < dials["length"] and s.huffs < 3:
        timer -= DT
        if timer <= 0 or not s.path:
            if timer <= 0:
                timer = replan * (0.8 + 0.4 * rnd.random())
                p = bot_plan(s, skilled)
                # casual players sometimes dither or take a worse order
                if not skilled and rnd.random() < 0.12:
                    p = s.bfs_to(s.tables[int(rnd.random() * len(s.tables))])
                s.path = p or []
        s.step()
    return s


# Final ramp (written into GDD section 6). Each terrace: (count, [half A, half B]).
# A half lists (layout, start dials, end dials); dials interpolate shift by shift.
def lerp(a, b, f):
    return a + (b - a) * f


RAMP = [
    ("Bakery Corner", [
        ("bakery_a", 4, dict(tables=4, arrive=6.0, patience=26, length=60), dict(tables=4, arrive=5.0, patience=24, length=70), {}),
        ("bakery_b", 4, dict(tables=6, arrive=5.0, patience=25, length=75), dict(tables=6, arrive=4.2, patience=23, length=75), dict(rush=1)),
    ]),
    ("Fountain Court", [
        ("fountain_a", 5, dict(tables=6, arrive=5.0, patience=25, length=75), dict(tables=6, arrive=4.2, patience=24, length=75), dict(rush=1, cat=1)),
        ("fountain_b", 5, dict(tables=8, arrive=5.6, patience=31, length=75), dict(tables=8, arrive=4.8, patience=30, length=80), dict(rush=1, cat=1, cup=1)),
    ]),
    ("Rain Garden", [
        ("garden_a", 6, dict(tables=8, arrive=5.4, patience=31, length=80), dict(tables=8, arrive=4.5, patience=30, length=80), dict(rush=1, cat=1, cup=1)),
        ("garden_b", 6, dict(tables=10, arrive=5.2, patience=30, length=80), dict(tables=10, arrive=4.4, patience=29, length=85), dict(rush=1, cat=1, cup=1)),
    ]),
    ("Harbor Deck", [
        ("harbor_a", 6, dict(tables=10, arrive=5.6, patience=33, length=85, vip=0.15), dict(tables=10, arrive=4.8, patience=32, length=85, vip=0.25), dict(rush=1, cat=1, cup=1)),
        ("harbor_b", 7, dict(tables=12, arrive=6.2, patience=38, length=85, vip=0.2), dict(tables=12, arrive=5.4, patience=37, length=90, vip=0.3), dict(rush=1, cat=1, cup=1)),
    ]),
]


def shifts():
    out = []
    for terrace, halves in RAMP:
        for layout, n, a, b, flags in halves:
            for i in range(n):
                f = i / (n - 1)
                d = dict(cook=3.0, eat=5.0)
                for k in a:
                    d[k] = lerp(a[k], b[k], f)
                d["tables"] = rhu(d["tables"])
                d["length"] = rhu(d["length"])
                d["arrive"] = rhu(d["arrive"] * 100) / 100
                d["patience"] = rhu(d["patience"] * 10) / 10
                if flags.get("cat"):
                    d["cat"] = 1
                if flags.get("cup"):
                    d["cup"] = 1
                # first Bakery shifts teach without the bell; from shift 4 on it rings at 55% of the shift
                if flags.get("rush") or (terrace == "Bakery Corner" and i >= 2):
                    d["rush"] = rhu(d["length"] * 0.55)
                out.append((terrace, layout, d))
    return out


def main():
    rows = shifts()
    print(len(rows), "sittings")
    for n, (terrace, layout, d) in enumerate(rows, 1):
        res = {}
        for skilled in (False, True):
            runs = [play(layout, d, seed, skilled) for seed in range(1, 41)]
            tips = sorted(r.tips for r in runs)
            res[skilled] = (statistics.median(tips), sum(r.huffs >= 3 for r in runs) / len(runs))
        c, k = res[False], res[True]
        print(f"{n:2} {terrace:14} {layout:10} arr {d['arrive']:4} pat {d['patience']:4} len {d['length']} | "
              f"casual {c[0]:4.0f} closed {c[1]:4.0%} | skilled {k[0]:4.0f} closed {k[1]:4.0%} "
              f"| 1 saucer {round(c[0]*0.85):4} 3 saucers {round(k[0]*0.95):4}")


if __name__ == "__main__":
    main()
