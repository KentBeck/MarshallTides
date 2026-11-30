import SwiftUI

enum Palette {
    static let tide = Color(red: 6 / 255, green: 133 / 255, blue: 160 / 255)
    static let sun = Color(red: 201 / 255, green: 125 / 255, blue: 18 / 255)
    static let moon = Color(red: 106 / 255, green: 95 / 255, blue: 196 / 255)
}

struct ChartStyle {
    var compact = false
    var rail = true
    var axes = true
    var labels = true
    var area = true
    var nowLabel = true

    static let full = ChartStyle()
    static let widgetMedium = ChartStyle(compact: true, nowLabel: false)
    static let widgetSmall = ChartStyle(compact: true, rail: true, axes: false, labels: false, nowLabel: false)
    static let sparkline = ChartStyle(compact: true, rail: true, axes: false, labels: false, area: false, nowLabel: false)
}

/// The tide curve: one scale, night shading from the sun events, a sun/moon
/// rail along the top, highs and lows labelled, the past dashed.
struct TideChart: View {
    let window: ChartWindow
    let extremes: [TideExtreme]
    var style: ChartStyle = .full
    var tint: Color = Palette.tide
    var ink: Color = .primary
    var inkSecondary: Color = .secondary

    var body: some View {
        Canvas { ctx, size in draw(&ctx, size) }
    }

    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let s = style
        let m: (top: CGFloat, right: CGFloat, bottom: CGFloat, left: CGFloat) = s.compact
            ? (s.rail ? 16 : 6, 6, s.axes ? 14 : 6, s.axes ? 18 : 6)
            : (s.rail ? 32 : 16, 16, s.axes ? 30 : 12, s.axes ? 40 : 12)
        let pw = size.width - m.left - m.right, ph = size.height - m.top - m.bottom
        guard pw > 0, ph > 0, window.curve.count > 1 else { return }

        let heights = window.curve.map(\.height)
        let lo = heights.min() ?? 0, hi = heights.max() ?? 1
        let yMin = floor(lo - (s.compact ? 0.4 : 0.8)), yMax = ceil(hi + (s.compact ? 0.8 : 1.2))
        let span = window.end.timeIntervalSince(window.start)
        func x(_ t: Date) -> CGFloat { m.left + CGFloat(t.timeIntervalSince(window.start) / span) * pw }
        func y(_ h: Double) -> CGFloat { m.top + CGFloat((yMax - h) / (yMax - yMin)) * ph }
        let bottom = m.top + ph
        let mono = Font.Design.monospaced

        // On the Watch, a lighter daytime field and dark nights remain
        // distinguishable at complication sizes and low screen brightness.
        #if os(watchOS)
        ctx.fill(Path(CGRect(x: m.left, y: m.top, width: pw, height: ph)),
                 with: .color(.white.opacity(0.22)))
        #endif
        for b in window.nights {
            let band = Path(CGRect(x: x(b.from), y: m.top, width: x(b.to) - x(b.from), height: ph))
            #if os(watchOS)
            ctx.fill(band, with: .color(.black.opacity(0.92)))
            for edge in [b.from, b.to] where edge > window.start && edge < window.end {
                var boundary = Path()
                boundary.move(to: CGPoint(x: x(edge), y: m.top))
                boundary.addLine(to: CGPoint(x: x(edge), y: bottom))
                ctx.stroke(boundary, with: .color(.white.opacity(0.3)), lineWidth: 1)
            }
            #else
            ctx.fill(band, with: .color(ink.opacity(0.07)))
            #endif
        }
        // grid and y labels
        let step: Double = yMax - yMin > 7 ? 2 : 1
        var v = ceil(yMin / step) * step
        while v <= yMax {
            var p = Path(); p.move(to: CGPoint(x: m.left, y: y(v))); p.addLine(to: CGPoint(x: m.left + pw, y: y(v)))
            ctx.stroke(p, with: .color(inkSecondary.opacity(0.18)), lineWidth: 1)
            if s.axes {
                ctx.draw(Text("\(Int(v))").font(.system(size: s.compact ? 8 : 11, design: mono)).foregroundStyle(inkSecondary),
                         at: CGPoint(x: m.left - 5, y: y(v)), anchor: .trailing)
            }
            v += step
        }
        // x ticks: every 6 hours from local midnight, 12 when cramped; day boundaries emphasised
        let pxPer6h = pw / CGFloat(span / 3600) * 6
        let tickHours: Double = pxPer6h < (s.compact ? 34 : 68) ? 12 : 6
        var t = Station.startOfDay(window.start)
        while t <= window.end {
            if t >= window.start {
                let midnight = Station.calendar.component(.hour, from: t) == 0
                let xx = x(t)
                if midnight {
                    var p = Path(); p.move(to: CGPoint(x: xx, y: m.top)); p.addLine(to: CGPoint(x: xx, y: bottom))
                    ctx.stroke(p, with: .color(inkSecondary.opacity(0.35)), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                }
                if s.axes {
                    let label = midnight ? (s.compact ? Fmt.weekday(t) : Fmt.day(t)) : Fmt.hourShort(t)
                    ctx.draw(Text(label).font(.system(size: s.compact ? 8 : 11, weight: midnight ? .semibold : .regular, design: mono))
                                .foregroundStyle(midnight ? ink : inkSecondary),
                             at: CGPoint(x: xx, y: bottom + 4), anchor: .top)
                }
            }
            t = t.addingTimeInterval(tickHours * 3600)
        }
        var base = Path(); base.move(to: CGPoint(x: m.left, y: bottom)); base.addLine(to: CGPoint(x: m.left + pw, y: bottom))
        ctx.stroke(base, with: .color(inkSecondary.opacity(0.35)), lineWidth: 1)

        // curve, past dashed, future solid with area
        let pts = window.curve.map { CGPoint(x: x($0.time), y: y($0.height)) }
        let iNow = window.curve.firstIndex { $0.time >= window.now } ?? 0
        func path(_ slice: ArraySlice<CGPoint>) -> Path {
            var p = Path()
            for (i, pt) in slice.enumerated() { if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) } }
            return p
        }
        let past = pts[0...max(iNow, 0)], future = pts[max(iNow, 0)...]
        let lineWidth: CGFloat = s.compact ? 1.75 : 2
        if future.count > 1 {
            if s.area, let first = future.first, let last = future.last {
                var area = path(future)
                area.addLine(to: CGPoint(x: last.x, y: bottom)); area.addLine(to: CGPoint(x: first.x, y: bottom)); area.closeSubpath()
                ctx.fill(area, with: .linearGradient(Gradient(colors: [tint.opacity(0.16), tint.opacity(0)]),
                                                     startPoint: CGPoint(x: 0, y: m.top), endPoint: CGPoint(x: 0, y: bottom)))
            }
            ctx.stroke(path(future), with: .color(tint), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
        }
        if past.count > 1 {
            ctx.stroke(path(past), with: .color(tint.opacity(0.7)), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, dash: [3, 4]))
        }

        // highs and lows
        if s.labels {
            for e in window.extremes {
                let xx = x(e.time), yy = y(e.height)
                let anchor: UnitPoint = xx < m.left + 24 ? .leading : xx > m.left + pw - 24 ? .trailing : .center
                if s.compact {
                    ctx.draw(Text(Fmt.feet(e.height)).font(.system(size: 9, weight: .semibold, design: mono)).foregroundStyle(ink),
                             at: CGPoint(x: xx, y: e.isHigh ? yy - 5 : yy + 5), anchor: anchorFor(anchor, e.isHigh ? .bottom : .top))
                } else {
                    let pt = CGPoint(x: xx, y: e.isHigh ? yy - 9 : yy + 9)
                    let block = Text("\(Fmt.feet(e.height)) ft\n").font(.system(size: 12, weight: .semibold, design: mono)).foregroundStyle(ink)
                        + Text(Fmt.timeShort(e.time)).font(.system(size: 11, design: mono)).foregroundStyle(inkSecondary)
                    ctx.draw(block, at: pt, anchor: anchorFor(anchor, e.isHigh ? .bottom : .top))
                }
                let r: CGFloat = s.compact ? 2 : 3
                let dot = Path(ellipseIn: CGRect(x: xx - r, y: yy - r, width: 2 * r, height: 2 * r))
                ctx.fill(dot, with: .color(.clear))
                ctx.stroke(dot, with: .color(tint), lineWidth: s.compact ? 1.5 : 2)
            }
        }

        // now
        let xn = x(window.now), hn = extremes.isEmpty ? (window.curve[iNow].height) : Tides.height(at: window.now, in: extremes)
        let yn = y(hn)
        var nowLine = Path(); nowLine.move(to: CGPoint(x: xn, y: m.top)); nowLine.addLine(to: CGPoint(x: xn, y: bottom))
        ctx.stroke(nowLine, with: .color(ink.opacity(0.45)), lineWidth: 1)
        let rn: CGFloat = s.compact ? 3.5 : 5
        ctx.fill(Path(ellipseIn: CGRect(x: xn - rn, y: yn - rn, width: 2 * rn, height: 2 * rn)), with: .color(tint))
        if s.nowLabel {
            let right = xn < m.left + pw - 70
            ctx.draw(Text("\(Fmt.feet(hn)) ft now").font(.system(size: 12, weight: .semibold, design: mono)).foregroundStyle(ink),
                     at: CGPoint(x: xn + (right ? 10 : -10), y: yn), anchor: right ? .leading : .trailing)
        }

        // The connecting line means the moon is above the horizon.
        if s.rail {
            let glyph: CGFloat = s.compact ? 10 : 16
            let top: CGFloat = 1, center = top + glyph / 2
            let moonColor = s.area ? Palette.moon : tint
            for band in window.moonUp {
                var line = Path()
                line.move(to: CGPoint(x: x(band.from), y: center))
                line.addLine(to: CGPoint(x: x(band.to), y: center))
                ctx.stroke(line, with: .color(moonColor), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
            for event in window.moon {
                let xx = x(event.time)
                let rect = CGRect(x: xx - glyph / 2, y: top, width: glyph, height: glyph)
                MoonDisc.draw(&ctx, in: rect, phase: Astro.moonIllumination(at: event.time).phase,
                              lit: moonColor, dark: inkSecondary.opacity(0.3))
                if !s.compact {
                    ctx.draw(Text(Fmt.timeShort(event.time))
                        .font(.system(size: 10, design: mono)).foregroundStyle(inkSecondary),
                        at: CGPoint(x: xx, y: top + glyph + 2), anchor: .top)
                }
            }
        }
    }

    private func anchorFor(_ horizontal: UnitPoint, _ vertical: UnitPoint) -> UnitPoint {
        UnitPoint(x: horizontal.x, y: vertical.y)
    }
}

/// Moon disc with the lit portion for a phase (0 new ... 0.5 full ... 1 new).
struct MoonPhaseView: View {
    let phase: Double
    var size: CGFloat = 24
    var lit: Color = Palette.moon
    var dark: Color = .secondary.opacity(0.3)

    var body: some View {
        Canvas { ctx, sz in
            MoonDisc.draw(&ctx, in: CGRect(origin: .zero, size: sz), phase: phase, lit: lit, dark: dark)
        }
        .frame(width: size, height: size)
        .accessibilityLabel(Astro.moonPhaseName(phase))
    }
}

/// Shared geometry for chart markers and standalone phase icons.
enum MoonDisc {
    static func draw(_ ctx: inout GraphicsContext, in rect: CGRect, phase: Double, lit: Color, dark: Color) {
        let r = rect.width / 2 - 1, c = CGPoint(x: rect.midX, y: rect.midY)
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(dark))
        let k = cos(2 * .pi * phase), rx = abs(k) * r
        let waxing = phase < 0.5
        let bulgeToLit = phase < 0.25 || phase > 0.75
        var p = Path()
        p.move(to: CGPoint(x: c.x, y: c.y - r))
        p.addArc(center: c, radius: r, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: !waxing)
        let bulgeRight = waxing ? bulgeToLit : !bulgeToLit
        for i in 0...32 {
            let a = Double.pi / 2 - Double(i) / 32 * .pi
            p.addLine(to: CGPoint(x: c.x + (bulgeRight ? 1 : -1) * rx * CGFloat(cos(a)), y: c.y + r * CGFloat(sin(a))))
        }
        p.closeSubpath()
        ctx.fill(p, with: .color(lit))
    }
}

/// Preserve cloud cover while replacing the generic nighttime crescent.
struct WeatherIcon: View {
    let symbol: String
    let date: Date
    var size: CGFloat = 18
    var body: some View {
        if symbol.contains("moon") {
            ZStack(alignment: .bottomLeading) {
                MoonPhaseView(phase: Astro.moonIllumination(at: date).phase, size: size)
                if symbol.contains("cloud") {
                    Image(systemName: "cloud.fill").font(.system(size: size * 0.7))
                }
            }
        } else {
            Image(systemName: symbol)
        }
    }
}
