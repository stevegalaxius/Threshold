#!/usr/bin/env python3
"""Read a soak event log (SOAK_LOG=file love . --soak, tests/soak_log.lua)
and print the usual answers: freight and bay fill, order waits and expiries,
shortages, factories, NPC money by role, deaths.

  python3 tools/soaklog/report.py soak.jsonl            all sections
  python3 tools/soaklog/report.py soak.jsonl --item composites
  python3 tools/soaklog/report.py soak.jsonl --section money
  python3 tools/soaklog/report.py soak.jsonl --model model.json
        (model.json from ECON_OUT=model.json love . --econmodel: each
        station's soaked output and use set against what the model expects)
  python3 tools/soaklog/report.py --compare a1.jsonl a2.jsonl -- b1.jsonl b2.jsonl
        per good, the mean of each group of runs side by side (two builds,
        several seeds each), with the spread across seeds

The supply, eaters, balance, lanes and prices sections need logs written
after per-station made/used logging was added (made and used events).
"""
import json, sys, collections, statistics, argparse

def q(xs, f):
    xs = sorted(xs)
    return xs[min(len(xs) - 1, max(0, int(len(xs) * f)))] if xs else 0

def load(path):
    ev = collections.defaultdict(list)
    with open(path) as fh:
        for line in fh:
            line = line.strip()
            if not line:
                continue
            try:
                r = json.loads(line)
            except ValueError:
                continue
            ev[r.get('ev')].append(r)
    return ev

def hours(t):
    return '%.1fh' % (t / 3600)

def section(title):
    print('\n== ' + title)

def freight(ev, item=None):
    section('Freight runs')
    takes = [r for r in ev['take'] if r.get('kind') == 'transport']
    if not takes:
        print('  none'); return
    fill = [r['m3'] / r['hold'] for r in takes if r.get('hold')]
    print('  %d runs, %.0f m3 carried' % (len(takes), sum(r.get('m3', 0) for r in takes)))
    print('  m3 per run  p25 %.1f  p50 %.1f  p75 %.1f  p90 %.1f' % tuple(q([r.get('m3', 0) for r in takes], f) for f in (.25, .5, .75, .9)))
    print('  bay filled  p25 %.0f%%  p50 %.0f%%  p75 %.0f%%  p90 %.0f%%' % tuple(100 * q(fill, f) for f in (.25, .5, .75, .9)))
    stops = collections.Counter(r.get('stops', 1) for r in takes)
    print('  stops per run: ' + ', '.join('%d stop%s %d' % (k, '' if k == 1 else 's', v) for k, v in sorted(stops.items())))
    waits = [r['wait'] for r in takes if r.get('wait') is not None]
    print('  order wait before a hauler took it  p50 %.0fs  p90 %.0fs  max %.0fs' % (q(waits, .5), q(waits, .9), max(waits or [0])))
    jobs = collections.Counter('%s:%s' % (r.get('role'), r.get('kind')) for r in ev['take'])
    print('  jobs taken: ' + ', '.join('%s %d' % kv for kv in jobs.most_common(12)))

def orders(ev, item=None):
    section('Freight orders by good (posted, taken, left the board untaken)')
    posted = [r for r in ev['order'] if r.get('kind') == 'transport' and (not item or r.get('item') == item)]
    by = collections.defaultdict(list)
    for r in posted:
        by[r.get('item')].append(r)
    gone = collections.defaultdict(list)
    for r in ev['gone']:
        gone[r.get('item')].append(r)
    rows = sorted(by.items(), key=lambda kv: -sum(r.get('m3') or 0 for r in kv[1]))
    print('  %-22s %6s %8s %7s %7s %6s %9s %s' % ('good', 'orders', 'm3', 'p50 n', 'p50 m3', 'gone', 'gone age', 'posted by'))
    for it, rs in rows[:25]:
        g = gone.get(it, [])
        scopes = collections.Counter(r.get('scope') for r in rs)
        print('  %-22s %6d %8.0f %7.0f %7.1f %6d %8.0fs %s' % (it, len(rs), sum(r.get('m3') or 0 for r in rs), q([r.get('n') or 0 for r in rs], .5),
              q([r.get('m3') or 0 for r in rs], .5), len(g), q([x['age'] for x in g], .5), dict(scopes)))

def deliveries(ev, item=None):
    section('Deliveries')
    d = [r for r in ev['hist'] if r.get('kind') == 'freight_delivered']
    by = collections.defaultdict(lambda: [0, 0, 0])
    for r in d:
        res = r.get('result') or {}
        it = res.get('item')
        if item and it != item:
            continue
        b = by[it]; b[0] += 1; b[1] += res.get('amount') or 0; b[2] += res.get('payment') or 0
    for it, (n, amt, pay) in sorted(by.items(), key=lambda kv: -kv[1][2])[:20]:
        print('  %-22s %5d drops %9.0f units %10.0f cr' % (it, n, amt, pay))

def mined(ev, item=None):
    section('Mined (what miners brought home, per hour)')
    end = max((r['t'] for rs in ev.values() for r in rs), default=0) or 1
    by = collections.Counter()
    for r in ev['mined']:
        if not item or r.get('item') == item:
            by[(r.get('station'), r.get('item'))] += r.get('n') or 0
    if not by:
        print('  none'); return
    for (st, it), n in by.most_common(20):
        print('  %-28s %-14s %8.0f/h' % (st, it, n * 3600 / end))

def shortages(ev, item=None):
    section('Shortages (station snapshots under half their target, and empty)')
    stock = ev['stock']
    if not stock:
        print('  none'); return
    times = sorted(set(r['t'] for r in stock))
    under = collections.Counter(); empty = collections.Counter(); seen = collections.Counter()
    last = {}
    for r in stock:
        for it, (n, tg, price) in (r.get('goods') or {}).items():
            if item and it != item:
                continue
            if tg > 0:
                seen[it] += 1
                if n < tg / 2: under[it] += 1
                if n <= 0: empty[it] += 1
            if r['t'] == times[-1]:
                last.setdefault(it, []).append((r['station'], n, tg))
    print('  %-22s %8s %8s %8s' % ('good', 'under', 'empty', 'of'))
    for it, n in under.most_common(20):
        print('  %-22s %8d %8d %8d' % (it, n, empty[it], seen[it]))
    if item and item in last:
        print('  at the end:')
        for st, n, tg in sorted(last[item]):
            print('    %-28s %6.0f / %.0f' % (st, n, tg))
    if item:
        print('  over time (total stock / total target):')
        for t in times:
            n = tg = 0
            for r in stock:
                if r['t'] == t and item in (r.get('goods') or {}):
                    g = r['goods'][item]; n += g[0]; tg += g[1]
            print('    %6s %8.0f / %.0f' % (hours(t), n, tg))

def starved(ev, item=None):
    section('Starved: empty over 10 minutes with a target (consecutive snapshots), and why')
    stock = ev['stock']
    times = sorted(set(r['t'] for r in stock))
    runs = collections.defaultdict(int); worst = {}
    prev = {}
    for t in times:
        cur = {}
        for r in stock:
            if r['t'] != t:
                continue
            for it, (n, tg, price) in (r.get('goods') or {}).items():
                if tg > 0 and n <= 0 and (not item or it == item):
                    cur[(r['station'], it)] = prev.get((r['station'], it), 0) + 1
        for k, v in cur.items():
            if v >= 2:
                worst[k] = max(worst.get(k, 0), v)
        prev = cur
    if not worst:
        print('  none'); return
    why = {}
    for r in ev['blocked']:
        why[(r.get('station'), r.get('item'))] = r
    real = hauling = 0
    for (st, it), v in sorted(worst.items(), key=lambda kv: -kv[1])[:40]:
        b = why.get((st, it))
        if b is None:
            reason = 'no blocked record (orders placed but not delivered)'
        elif (b.get('elsewhere') or 0) <= 0:
            reason = 'nothing anywhere: real shortage'; real += 1
        else:
            reason = 'held back: %.0f elsewhere, need %.2f' % (b.get('elsewhere'), b.get('need') or 0); hauling += 1
        print('  %-26s %-20s %4d min  %s' % (st.replace('station:', ''), it, (v - 1) * 10, reason))
    print('  %d starved pairs: %d real shortages, %d held back with stock elsewhere' % (len(worst), real, hauling))

def plants(ev, item=None):
    section('Factories waiting on inputs (status at each snapshot, share of snapshots)')
    st = collections.defaultdict(collections.Counter)
    for r in ev['plant']:
        for recipe, s in (r.get('status') or {}).items():
            if item and item not in recipe:
                continue
            key = '%s %s' % (r.get('station', '').replace('station:', ''), recipe)
            s = (s or '?').split(':')[0] if not str(s).startswith('Waiting') else s
            st[key][s] += 1
    rows = []
    for key, c in st.items():
        total = sum(c.values()); idle = sum(v for k, v in c.items() if str(k).startswith('Waiting'))
        if idle:
            rows.append((idle / total, key, c, total))
    for share, key, c, total in sorted(rows, reverse=True)[:25]:
        print('  %-44s %s' % (key, ', '.join('%s %d%%' % (k, 100 * v / total) for k, v in c.most_common(3))))

def money(ev, item=None):
    section('NPC money by role (whole run)')
    snaps = collections.defaultdict(list)
    for r in ev['npc']:
        snaps[r['npc']].append(r)
    keys = ['freightEarnings', 'salvageEarnings', 'miningEarnings', 'wageEarnings', 'bountyEarnings', 'rareEarnings', 'fuelSpent', 'suppliesSpent', 'dockFees']
    role = collections.defaultdict(lambda: collections.defaultdict(float))
    for npc, rs in snaps.items():
        rs.sort(key=lambda r: r['t'])
        a, b = rs[0], rs[-1]
        g = role[b.get('role') or '?']
        g['n'] += 1
        g['credits'] += b.get('credits') or 0
        g['broke'] += 1 if (b.get('credits') or 0) < 100 else 0
        for k in keys:
            g[k] += (b.get(k) or 0) - (a.get(k) or 0)
    print('  %-9s %4s %6s %9s  %s' % ('role', 'n', 'broke', 'mean cr', 'earned (+) and spent (-) over the run, all ships of the role'))
    for name, g in sorted(role.items(), key=lambda kv: -kv[1]['n']):
        parts = []
        for k in keys:
            v = g[k]
            if v and k != 'fuelSpent':
                label = {'suppliesSpent': 'supplies', 'dockFees': 'docking'}.get(k, k.replace('Earnings', ''))
                parts.append('%s %+.0f' % (label, -v if k in ('suppliesSpent', 'dockFees') else v))
                if k == 'suppliesSpent' and g['fuelSpent']:
                    parts[-1] += ' (fuel %.0f of it)' % g['fuelSpent']
        income = sum(g[k] for k in keys if k.endswith('Earnings'))
        parts.append('net %+.0f' % (income - g['suppliesSpent'] - g['dockFees']))
        print('  %-9s %4d %6d %9.0f  %s' % (name, g['n'], g['broke'], g['credits'] / max(1, g['n']), ', '.join(parts)))
    section('Broke NPCs over time (under 100 cr), by role, and what the broke ones are doing')
    by_t = collections.defaultdict(collections.Counter); doing = collections.defaultdict(collections.Counter)
    for r in ev['npc']:
        if (r.get('credits') or 0) < 100:
            by_t[r['t']][r.get('role')] += 1
            doing[r.get('role')]['%s/%s' % (r.get('task') or 'no task', r.get('status') or '-')] += 1
    for t in sorted(by_t):
        print('  %6s %s' % (hours(t), dict(by_t[t].most_common())))
    for name, c in doing.items():
        print('  %-9s %s' % (name, ', '.join('%s %d' % kv for kv in c.most_common(6))))

def deaths(ev, item=None):
    section('Deaths')
    d = ev['death']
    print('  %d ships lost, %.0f m3 of cargo with them' % (len(d), sum(r.get('cargo') or 0 for r in d)))
    for field in ('role', 'task', 'killerRole', 'area'):
        c = collections.Counter(str(r.get(field)) for r in d)
        print('  by %-10s %s' % (field, ', '.join('%s %d' % kv for kv in c.most_common(10))))
    c = collections.Counter('%s>%s' % (r.get('killerRole'), r.get('role')) for r in d)
    print('  killer>victim %s' % ', '.join('%s %d' % kv for kv in c.most_common(10)))

def span(ev):
    """Game hours the log covers (its last event time)."""
    return max((r['t'] for rs in ev.values() for r in rs), default=0) / 3600 or 1

def made_by(ev):
    """{item: {station: units}} over the whole run: factory output and what
    miners brought home."""
    out = collections.defaultdict(collections.Counter)
    for r in ev['mined']:
        out[r.get('item')][r.get('station')] += r.get('n') or 0
    for r in ev['made']:
        for it, n in (r.get('goods') or {}).items():
            out[it][r['station']] += n
    return out

def used_by(ev):
    """{item: {(station, 'input'|'other'): units}} over the whole run."""
    out = collections.defaultdict(collections.Counter)
    for r in ev['used']:
        for kind in ('inputs', 'other'):
            for it, n in (r.get(kind) or {}).items():
                out[it][(r['station'], 'input' if kind == 'inputs' else 'other')] += n
    return out

def short(st):
    return (st or '?').replace('station:', '')

def supply(ev, item=None):
    section('Supply: who made each good (units an hour, share of the good)')
    if not ev['made']:
        print('  no made events (log written before per-station logging)'); return
    h = span(ev)
    m = made_by(ev)
    for it, by in sorted(m.items(), key=lambda kv: -sum(kv[1].values())):
        if item and it != item:
            continue
        total = sum(by.values())
        parts = ['%s %.0f (%.0f%%)' % (short(st), n / h, 100 * n / total) for st, n in by.most_common(6)]
        print('  %-22s %7.1f/h  %s' % (it, total / h, ', '.join(parts)))

def eaters(ev, item=None):
    section('Use: who used each good (units an hour; in = factory input, svc = sold or eaten)')
    if not ev['used']:
        print('  no used events (log written before per-station logging)'); return
    h = span(ev)
    u = used_by(ev)
    for it, by in sorted(u.items(), key=lambda kv: -sum(kv[1].values())):
        if item and it != item:
            continue
        total = sum(by.values())
        parts = ['%s %s %.0f' % (short(st), 'in' if k == 'input' else 'svc', n / h) for (st, k), n in by.most_common(6)]
        print('  %-22s %7.1f/h  %s' % (it, total / h, ', '.join(parts)))

def delivered_by(ev):
    """{item: {(src, dst, 'trade'|'contract'): units}} from freight_delivered."""
    out = collections.defaultdict(collections.Counter)
    for r in ev['hist']:
        if r.get('kind') != 'freight_delivered':
            continue
        res = r.get('result') or {}
        out[res.get('item')][(res.get('source'), res.get('target'), 'trade' if res.get('trade') else 'contract')] += res.get('amount') or 0
    return out

def lanes(ev, item=None):
    section('Lanes: what was hauled where (units an hour, contract vs trade run)')
    h = span(ev)
    d = delivered_by(ev)
    for it, by in sorted(d.items(), key=lambda kv: -sum(kv[1].values())):
        if item and it != item:
            continue
        total = sum(by.values())
        trade = sum(n for k, n in by.items() if k[2] == 'trade')
        print('  %-22s %7.1f/h (%.0f%% trade runs)' % (it, total / h, 100 * trade / max(1, total)))
        for (src, dst, kind), n in by.most_common(5 if not item else 30):
            print('      %-26s > %-26s %-8s %6.1f/h' % (short(src), short(dst), kind, n / h))

def stock_series(ev):
    """{item: [(t, total stock, total target, mean price)]}"""
    acc = collections.defaultdict(lambda: collections.defaultdict(lambda: [0, 0, 0, 0]))
    for r in ev['stock']:
        for it, (n, tg, price) in (r.get('goods') or {}).items():
            a = acc[it][r['t']]; a[0] += n; a[1] += tg; a[2] += price; a[3] += 1
    return {it: [(t, a[0], a[1], a[2] / max(1, a[3])) for t, a in sorted(by.items())] for it, by in acc.items()}

def balance(ev, item=None):
    section('Balance per good: made, used, hauled (an hour) and stock and price, first vs last snapshot')
    h = span(ev)
    m, u, d, ss = made_by(ev), used_by(ev), delivered_by(ev), stock_series(ev)
    goods = sorted(set(m) | set(u) | set(ss), key=lambda it: -(sum(m.get(it, {}).values()) + sum(u.get(it, {}).values())))
    print('  %-22s %8s %8s %8s %8s  %-17s %-13s %s' % ('good', 'made/h', 'used/h', 'in/h', 'svc/h', 'stock first>last', 'price', 'trend'))
    for it in goods:
        if item and it != item:
            continue
        series = ss.get(it) or [(0, 0, 0, 0)]
        a, b = series[0], series[-1]
        ins = sum(n for (st, k), n in u.get(it, {}).items() if k == 'input')
        svc = sum(n for (st, k), n in u.get(it, {}).items() if k == 'other')
        made = sum(m.get(it, {}).values())
        change = (b[1] - a[1]) / max(1, a[1])
        trend = 'draining' if change < -.25 else 'piling up' if change > .5 else ''
        print('  %-22s %8.1f %8.1f %8.1f %8.1f  %7.0f>%-9.0f %5.0f>%-7.0f %s' % (it, made / h, (ins + svc) / h, ins / h, svc / h, a[1], b[1], a[3], b[3], trend))

def prices(ev, item=None):
    section('Prices over time (mean across stations that list the good)')
    ss = stock_series(ev)
    for it, series in sorted(ss.items()):
        if item and it != item:
            continue
        pts = series[::max(1, len(series) // 8)] + ([series[-1]] if len(series) > 1 else [])
        print('  %-22s %s' % (it, ' '.join('%.0f' % p[3] for p in pts)))

def model(ev, path, item=None):
    section('Soak vs economy model, per station (units an hour; model from ECON_OUT)')
    md = json.load(open(path))
    h = span(ev)
    m, u = made_by(ev), used_by(ev)
    rows = []
    for st, s in md.get('stations', {}).items():
        for kind, table, soaked in (('make', s.get('make') or {}, lambda it: m.get(it, {}).get(st, 0)),
                                    ('use', s.get('use') or {}, lambda it: sum(n for (x, k), n in u.get(it, {}).items() if x == st))):
            for it, want in table.items():
                if item and it != item:
                    continue
                got = soaked(it) / h
                if want >= 1 or got >= 1:
                    rows.append((abs(got - want) / max(want, 1), st, kind, it, want, got))
    rows.sort(reverse=True)
    print('  %-26s %-5s %-22s %8s %8s' % ('station', 'kind', 'good', 'model/h', 'soak/h'))
    for gap, st, kind, it, want, got in rows[:40 if not item else 200]:
        print('  %-26s %-5s %-22s %8.1f %8.1f %s' % (short(st), kind, it, want, got, 'far off' if gap > .5 else ''))

def run_summary(path):
    ev = load(path)
    h = span(ev)
    m, u, d, ss = made_by(ev), used_by(ev), delivered_by(ev), stock_series(ev)
    out = {}
    for it in set(m) | set(u) | set(d) | set(ss):
        series = ss.get(it) or [(0, 0, 0, 0)]
        trade = sum(n for k, n in d.get(it, {}).items() if k[2] == 'trade')
        out[it] = {'made': sum(m.get(it, {}).values()) / h, 'used': sum(u.get(it, {}).values()) / h,
                   'hauled': sum(d.get(it, {}).values()) / h, 'trade': trade / h,
                   'stock0': series[0][1], 'stock1': series[-1][1], 'price0': series[0][3], 'price1': series[-1][3]}
    deaths = len(ev['death'])
    return out, h, deaths

def compare(groups, item=None):
    sums = []
    for paths in groups:
        runs = [run_summary(p) for p in paths]
        sums.append(runs)
        print('group of %d: %s (%s game hours)' % (len(paths), ', '.join(paths), '/'.join('%.0f' % r[1] for r in runs)))
    goods = sorted(set(it for runs in sums for r in runs for it in r[0]))
    keys = [('made', 'made/h'), ('used', 'used/h'), ('hauled', 'hauled/h'), ('stock0', 'stock start'), ('stock1', 'stock end'), ('price0', 'price start'), ('price1', 'price end')]
    def cell(runs, it, k):
        xs = [r[0].get(it, {}).get(k, 0) for r in runs]
        mu = sum(xs) / len(xs)
        spread = (max(xs) - min(xs)) / 2 if len(xs) > 1 else 0
        return mu, spread
    head = '  %-22s' % 'good' + ''.join(' | %-29s' % lab for _, lab in keys)
    print(head)
    print('  %-22s' % '' + ''.join(' | %-29s' % '  '.join('%-9s' % chr(65 + i) for i in range(len(sums))) for _ in keys))
    for it in goods:
        if item and it != item:
            continue
        row = '  %-22s' % it
        for k, _ in keys:
            cells = []
            for runs in sums:
                mu, sp = cell(runs, it, k)
                cells.append(('%.0f' % mu if abs(mu) >= 10 else '%.1f' % mu) + ('±%.0f' % sp if sp >= 1 else ''))
            row += ' | %-29s' % '  '.join('%-9s' % c for c in cells)
        print(row)

SECTIONS = {'freight': freight, 'orders': orders, 'deliveries': deliveries, 'mined': mined, 'shortages': shortages, 'starved': starved, 'plants': plants, 'money': money, 'deaths': deaths,
            'supply': supply, 'eaters': eaters, 'lanes': lanes, 'balance': balance, 'prices': prices}

def main():
    if '--compare' in sys.argv:
        args = sys.argv[sys.argv.index('--compare') + 1:]
        item = None
        if '--item' in args:
            i = args.index('--item'); item = args[i + 1]; args = args[:i] + args[i + 2:]
        groups, cur = [], []
        for x in args:
            if x == '--':
                groups.append(cur); cur = []
            else:
                cur.append(x)
        groups.append(cur)
        compare([g for g in groups if g], item)
        return
    ap = argparse.ArgumentParser()
    ap.add_argument('log')
    ap.add_argument('--item')
    ap.add_argument('--section', choices=sorted(SECTIONS))
    ap.add_argument('--model')
    a = ap.parse_args()
    ev = load(a.log)
    end = max((r['t'] for rs in ev.values() for r in rs), default=0)
    print('soak log %s: %s of game time, %s' % (a.log, hours(end), ', '.join('%s %d' % (k, len(v)) for k, v in sorted(ev.items()))))
    for name, fn in SECTIONS.items():
        if not a.section or a.section == name:
            fn(ev, a.item)
    if a.model:
        model(ev, a.model, a.item)

if __name__ == '__main__':
    main()
