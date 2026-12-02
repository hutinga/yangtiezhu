import AppKit

func unit(_ x: Double) -> Double { max(0, min(1, x)) }
func ease(_ x: Double) -> Double {
    let t = unit(x)
    return t * t * (3 - 2 * t)
}
private func pointBetween(_ a: NSPoint, _ b: NSPoint, _ t: Double) -> NSPoint {
    NSPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
}

struct WalkPath {
    var start, bend, end: NSPoint
    var began, duration: Double
    var turning: Bool
    var wasRight: Bool
    var facesRight: Bool { end.x > start.x }
    func sample(_ now: Double) -> (position: NSPoint, turnPose: Int?, arrived: Bool) {
        let turn = turning ? 0.40 : 0
        let elapsed = now - began
        if elapsed < turn { return (start, elapsed < 0.18 ? 0 : 1, false) }
        let time = unit((elapsed - turn) / duration)
        // Constant cruising speed between short, symmetric acceleration ramps.
        let ramp = min(0.30, 0.52 / duration)
        let u: Double
        if time < ramp { u = time * time / (2 * ramp * (1 - ramp)) }
        else if time > 1 - ramp { u = 1 - pow(1 - time, 2) / (2 * ramp * (1 - ramp)) }
        else { u = (time - ramp / 2) / (1 - ramp) }
        return (pointBetween(pointBetween(start,bend,u),pointBetween(bend,end,u),u), nil, time >= 1)
    }
}

struct Pounce {
    static let duration = 4.75
    let t: Double
    var pose: Int {
        switch t {
        case ..<0.48: return 0  // hears the insect
        case ..<1.23: return 2  // lowers shoulders, takes a step
        case ..<1.92: return 3  // loads hind legs
        case ..<2.37: return 4  // airborne
        case ..<2.75: return 5  // forepaws absorb impact
        case ..<3.70: return 6  // traps it under a paw
        default: return 7       // lifts paw as it escapes
        }
    }
    var articulation: Int {
        let boundaries = [0.0, 0, 0.48, 1.23, 1.92, 2.37, 2.75, 3.70]
        let lengths = [0.48, 1, 0.75, 0.69, 0.45, 0.38, 0.95, 1.05]
        let fraction = unit((t-boundaries[pose])/lengths[pose])
        return Int((4 * sin(.pi * fraction)).rounded())
    }
    var advance: Double {
        0.19 * ease((t - 0.4) / 0.95) + 0.81 * ease((t - 1.91) / 0.56)
    }
    var height: Double {
        let p = unit((t - 1.90) / 0.52)
        return 4 * p * (1 - p)
    }
    var compression: Double {
        if t < 1.92 { return 0.10 * ease((t - 1.18)/0.68) }
        if t < 2.38 { return -0.05 * height }
        return 0.105 * sin(.pi * unit((t - 2.38)/0.36))
    }
    // The insect fidgets, vanishes under the paw, then darts away.
    var glow: Double {
        let pulse = 0.82 + 0.18 * sin(t * 9)
        return pulse * min(ease(t/0.25), 1-ease((t-2.35)/0.20) + ease((t-3.72)/0.18)) * (1-ease((t-4.40)/0.35))
    }
    var insectOffset: NSPoint {
        let caught = 1-ease((t-1.78)/0.59)
        let escape = ease((t-3.70)/0.92)
        return NSPoint(x: (sin(t*4.7)*0.09 + 0.13)*caught + 0.48*escape,
                       y: (0.14 + cos(t*5.4)*0.055)*caught + 0.57*escape)
    }
}

func drawFirefly(center: NSPoint, radius: Double, opacity: Double) {
    guard opacity > 0.01 else { return }
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    let outer = NSRect(x:center.x-radius*3, y:center.y-radius*3, width:radius*6, height:radius*6)
    NSGradient(starting: ink(0xffe194).withAlphaComponent(opacity * 0.65),
               ending: ink(0xdbec8a).withAlphaComponent(0))?.draw(in:NSBezierPath(ovalIn:outer), relativeCenterPosition:.zero)
    ink(0xfff5c4).withAlphaComponent(opacity).setFill()
    NSBezierPath(ovalIn:NSRect(x:center.x-radius, y:center.y-radius, width:radius*2, height:radius*2)).fill()
}

func drawHuntCat(_ image: NSImage, in box: NSRect, pose: Int, compression: Double) {
    // Preserve the cat's body scale even as its silhouette gets lower or extends in a leap.
    let relativeWidth = [0.79,0.60,0.91,0.84,1.0,0.91,0.80,0.78][pose]
    let w = box.width * relativeWidth
    let h = min(box.height, w * image.size.height/image.size.width)
    let target = NSRect(x: box.midX - w * (1 + compression*0.3)/2,
                        y: box.maxY - h * (1 - compression),
                        width: w*(1 + compression*0.3), height:h*(1-compression))
    image.draw(in:target,from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:nil)
}
