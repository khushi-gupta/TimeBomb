import SwiftUI

/// The bomb with its burning fuse, drawn on a 360 x 344 canvas.
struct BombView: View {
    var goal: Goal
    var now: Date
    var stage: Stage
    var defused = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let fuse = Path { p in
        p.move(to: .init(x: 180, y: 74))
        p.addCurve(to: .init(x: 252, y: 34), control1: .init(x: 178, y: 28), control2: .init(x: 226, y: 8))
        p.addCurve(to: .init(x: 334, y: 18), control1: .init(x: 278, y: 60), control2: .init(x: 318, y: 72))
    }

    private var pulses: Bool {
        !defused && !reduceMotion && (goal.intensity == .tense && stage >= .hot || goal.intensity == .brutal && stage >= .ticking)
    }
    private var shakes: Bool { !defused && !reduceMotion && goal.intensity == .brutal && stage == .critical }

    var body: some View {
        GeometryReader { g in
            canvas.scaleEffect(g.size.width / 360, anchor: .topLeading)
        }
        .aspectRatio(360 / 344, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(defused ? "Defused" : "\(spanText(goal.left(now))) left")
    }

    private var canvas: some View {
        ZStack(alignment: .topLeading) {
            Ellipse().fill(Color.ink.opacity(0.22)).frame(width: 224, height: 18).position(x: 180, y: 333)
            Self.fuse.stroke(Color.ink.opacity(0.2), style: StrokeStyle(lineWidth: 5, lineCap: .round, dash: [2, 9]))
            if defused {
                Path { p in
                    p.move(to: .init(x: 180, y: 74))
                    p.addCurve(to: .init(x: 204, y: 26), control1: .init(x: 179, y: 52), control2: .init(x: 190, y: 34))
                }.stroke(Color.ink, lineWidth: 8)
            } else {
                Self.fuse.trimmedPath(from: 0, to: burned).stroke(Color.ink, lineWidth: 8)
            }
            TimelineView(.animation(minimumInterval: 1 / 60, paused: !(pulses || shakes))) { t in
                let time = t.date.timeIntervalSinceReferenceDate
                bombBody
                    .scaleEffect(pulses ? Self.pulse(time) : 1, anchor: UnitPoint(x: 0.5, y: 205 / 344))
                    .offset(x: shakes ? sin(time * 22) * 1.6 : 0, y: shakes ? cos(time * 19) * 1.1 : 0)
            }
            if !defused { Spark(moving: !reduceMotion).position(tip) }
        }
        .frame(width: 360, height: 344)
    }

    /// The fuse never quite disappears while time remains.
    private var burned: Double { max(0.01, goal.fraction(now)) }
    private var tip: CGPoint { Self.fuse.trimmedPath(from: 0, to: burned).currentPoint ?? CGPoint(x: 180, y: 74) }

    /// One thump at the start of each second.
    static func pulse(_ t: TimeInterval) -> Double {
        let p = t - t.rounded(.down)
        if p < 0.12 { return 1 + 0.045 * (p / 0.12) }
        if p < 0.6 { return 1 + 0.045 * (1 - (p - 0.12) / 0.48) }
        return 1
    }

    private var bombBody: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 6).fill(Color(hex: 0x3A2F26)).frame(width: 60, height: 34).position(x: 180, y: 83)
            Circle().fill(Color.ink).frame(width: 252, height: 252).position(x: 180, y: 205)
            Path { $0.addArc(center: .init(x: 180, y: 205), radius: 110, startAngle: .degrees(198), endAngle: .degrees(242), clockwise: false) }
                .stroke(Color.cream.opacity(0.34), style: StrokeStyle(lineWidth: 10, lineCap: .round))
            if goal.scars > 0 {
                Path { p in
                    p.move(to: .init(x: 238, y: 118)); p.addLine(to: .init(x: 250, y: 134))
                    p.addLine(to: .init(x: 244, y: 144)); p.addLine(to: .init(x: 260, y: 162))
                }.stroke(Color.fire, style: StrokeStyle(lineWidth: 5, lineJoin: .round))
            }
            if defused {
                Path { p in
                    p.move(to: .init(x: 128, y: 208)); p.addLine(to: .init(x: 164, y: 244)); p.addLine(to: .init(x: 234, y: 168))
                }.stroke(Color.safe, style: StrokeStyle(lineWidth: 20, lineCap: .round, lineJoin: .round))
            } else {
                digits.frame(width: 216).position(x: 180, y: 212)
            }
        }
        .frame(width: 360, height: 344)
    }

    @ViewBuilder private var digits: some View {
        let left = goal.left(now), p = TimeParts(left: left)
        VStack(spacing: -4) {
            if p.days > 0 {
                Text("\(p.days)").font(.digits(104)).minimumScaleFactor(0.5)
                Text(p.dayWord).font(.digits(22))
                Text(p.clock).font(.digits(38)).padding(.top, 6)
            } else if left <= 60 {
                Text("\(Int(left.rounded(.up)))").font(.digits(140))
                Text("seconds").font(.digits(30))
            } else {
                Text(String(format: "%02d", p.seconds)).font(.digits(112))
                Text("seconds").font(.digits(22))
                Text(String(format: "%02d:%02d left", p.hours, p.minutes)).font(.digits(34)).padding(.top, 6)
            }
        }
        .lineLimit(1).foregroundStyle(Color.cream)
    }
}

private struct Spark: View {
    var moving: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !moving)) { t in
            let s = moving ? (sin(t.date.timeIntervalSinceReferenceDate * 7) + 1) / 2 : 0.4
            ZStack {
                Star().fill(.white).frame(width: 40, height: 40).scaleEffect(1 + 0.35 * s).rotationEffect(.degrees(25 * s))
                Circle().fill(Color.fire).frame(width: 11, height: 11)
            }
        }
    }
    private struct Star: Shape {
        func path(in r: CGRect) -> Path {
            Path { p in
                for i in 0..<16 {
                    let a = Double(i) / 16 * 2 * .pi, d = (i.isMultiple(of: 2) ? 0.5 : 0.22) * r.width
                    let pt = CGPoint(x: r.midX + cos(a) * d, y: r.midY + sin(a) * d)
                    if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                }
                p.closeSubpath()
            }
        }
    }
}
