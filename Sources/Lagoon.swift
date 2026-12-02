import AppKit

private func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: y) }

extension PetView {
    func animate(_ dt: Double, reduced: Bool) {
        if !reduced {
            phase += dt
            swim += dt * (0.16 + 0.58 * activity(rates?.0))
            rise += dt * (0.20 + 0.45 * activity(rates?.1))
            blink = phase.truncatingRemainder(dividingBy: 4.7) < 0.16
        } else {
            blink = false
        }
        if catchTime < 1.65 { catchTime += dt }
        if !reduced || catchTime < 1.65 + dt { needsDisplay = true }
    }

    private func activity(_ bytes: Double?) -> Double {
        min(1, log10(1 + (bytes ?? 0) / 1500) / 4)
    }

    func drawLagoon() {
        NSGraphicsContext.current?.imageInterpolation = .high
        landscape.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        let catching = catchTime < 1.65
        let lift = catching ? min(1, min(catchTime / 0.35, (1.65 - catchTime) / 0.42)) : 0
        let bob = sin(phase * 2.3) * 0.8
        if !catIsAway {
            drawCat(lift: lift, bob: bob)
            if life.activity == .idle || life.activity == .fishing { drawRod(lift: lift, bob: bob) }
        }

        let download = activity(rates?.0)
        let count = 1 + Int(download * 3.4)
        for i in 0..<count {
            let t = swim + Double(i) * 2.1
            let size = i == 0 ? 0.93 : 0.68
            fish(at: point(64 + 43 * sin(t), 91 + 4.3 * sin(t * 1.7 + Double(i))), scale: size, angle: cos(t) >= 0 ? 0 : 180, color: i == 0 ? 0x94e4cf : 0x73b8b5)
        }
        if let up = rates?.1, up > 0 {
            for i in 0..<(1 + Int(activity(up) * 3.5)) {
                let life = (rise + Double(i) * 0.31).truncatingRemainder(dividingBy: 1)
                let x = 81 + Double(i) * 6 + sin(life * 6 + Double(i)) * 2
                let y = 80 - life * 25
                let r = 1.3 + 0.9 * life
                let ring = NSBezierPath(ovalIn: NSRect(x: x-r, y: y-r, width: r*2, height: r*2))
                ink(0xffcc88).withAlphaComponent(1 - life * 0.7).setStroke()
                ring.lineWidth = 1
                ring.stroke()
            }
        }
    }

    private func drawRod(lift: Double, bob: Double) {
        let rod = NSBezierPath()
        rod.move(to: point(39, 66 + bob))
        let tip = point(104 - 6 * lift, 33 - 17 * lift)
        rod.curve(to: tip, controlPoint1: point(69, 42 - 8 * lift), controlPoint2: point(89, 28 - 14 * lift))
        stroke(rod, 0x4c4046, 3.8)
        stroke(rod, 0xe8bd87, 1.9)
        let hook = point(105 + sin(phase * 1.7) * 1.2 - lift * 8, 81 + bob - lift * 43)
        let line = NSBezierPath()
        line.move(to: tip)
        line.curve(to: hook, controlPoint1: point(tip.x + 2, tip.y + 9), controlPoint2: point(hook.x + 2, hook.y - 9))
        stroke(line, 0xb5c5cb, 0.85)
        let float = NSBezierPath(ovalIn: NSRect(x: hook.x - 2.4, y: hook.y - 3, width: 4.8, height: 6))
        ink(0xff987b).setFill()
        float.fill()
        if lift > 0.04 {
            fish(at: point(hook.x, hook.y + 5), scale: 1.15, angle: -42, color: 0xffd384)
        }

    }

    func fish(at origin: NSPoint, scale: CGFloat, angle: CGFloat, color: UInt32) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let transform = NSAffineTransform()
        transform.translateX(by: origin.x, yBy: origin.y)
        transform.rotate(byDegrees: angle)
        transform.scale(by: scale)
        transform.concat()
        let path = NSBezierPath()
        path.move(to: point(-3.5, 0))
        path.curve(to: point(6, 0), controlPoint1: point(-0.5, -4.8), controlPoint2: point(4.5, -3.2))
        path.curve(to: point(-3.5, 0), controlPoint1: point(3, 3.9), controlPoint2: point(-0.5, 3.5))
        path.line(to: point(-7, 3))
        path.line(to: point(-7, -3))
        path.close()
        ink(color).setFill()
        path.fill()
        ink(0x254352).setFill()
        NSBezierPath(ovalIn: NSRect(x: 2.5, y: -1.0, width: 1.5, height: 1.5)).fill()
    }

    func stroke(_ path: NSBezierPath, _ color: UInt32, _ width: CGFloat) {
        ink(color).setStroke()
        path.lineWidth = width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.stroke()
    }
}
