import AppKit

extension PetView {
    func drawCat(lift: Double, bob: Double) {
        let state = life.activity
        let beat = sin(phase * 6)
        if state == .asleep {
            drawSprite(art.sleeping, in: NSRect(x: 10, y: 24 + bob * 0.5, width: 75, height: 45))
            label("z", x: 70, y: 31 + bob, width: 10, font: .systemFont(ofSize: 12), color: ink(0xf6d89e), align: .center)
            label("z", x: 80, y: 22 + bob, width: 10, font: .systemFont(ofSize: 9), color: ink(0xf6d89e), align: .center)
            return
        }
        var rect = NSRect(x: 11, y: 4 + bob - lift * 2, width: 78, height: 68)
        if state == .playing {
            rect.origin.x += 7 + 7 * sin(phase * 3)
            rect.origin.y -= 5 * abs(beat)
        }
        if state == .eating || state == .grooming || state == .purring {
            let squat = (1 + beat) * 1.7
            rect.origin.y += squat
            rect.size.height -= squat
        }
        let expressive = [.watching,.sitting,.purring,.grooming].contains(state) && life.directedUntil > wallTime
        let strength = expressive ? ease((ProcessInfo.processInfo.systemUptime-moodStart)/0.65) : 0
        let sleepy = strength > 0 && aiMood == "sleepy"
        let closed = (sleepy && sin(phase*1.3) > -0.2) || blink || lift > 0.9 || [.grooming, .purring].contains(state)
        let sprite: NSImage
        switch state {
        case .watching: sprite = art.huntPoses[0][Int((2 + 2*sin(phase*1.4)).rounded())]
        case .eating: sprite = art.eating
        case .grooming: sprite = art.washing
        case .playing: sprite = art.playing
        default: sprite = closed ? art.blinking : art.seated
        }
        NSGraphicsContext.saveGraphicsState()
        if strength > 0 {
            let lean: Double
            switch aiMood {
            case "curious": lean = 4.2 + sin(phase*1.3)*1.5
            case "shy": lean = -3.3; rect.origin.y += 4*strength; rect.size.height -= 4*strength
            case "sleepy": lean = -2.8; rect.origin.y += 2*strength; rect.size.height -= 2*strength
            case "proud": lean = 1.5; rect.origin.y -= 2*strength; rect.size.height += 2*strength
            default: lean = 0
            }
            let transform = NSAffineTransform()
            transform.translateX(by:rect.midX,yBy:rect.maxY)
            transform.rotate(byDegrees:lean*strength)
            transform.translateX(by:-rect.midX,yBy:-rect.maxY)
            transform.concat()
        }
        drawSprite(sprite, in: rect)
        NSGraphicsContext.restoreGraphicsState()
        switch state {
        case .purring:
            for i in 0..<3 {
                let t = (phase * 0.6 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                label("♥", x: 67 + Double(i) * 5, y: 38 - 23 * t, width: 14, font: .systemFont(ofSize: 11), color: ink(0xff9da6).withAlphaComponent(1 - 0.7 * t), align: .center)
            }
        default: break
        }
    }

    func speech() {
        let text = life.words
        guard !text.isEmpty else { return }
        let font = NSFont.systemFont(ofSize: 11.5, weight: .medium)
        let width = min(144, ceil((text as NSString).size(withAttributes: [.font: font]).width) + 16)
        let x: CGFloat = 108
        let box = NSBezierPath(roundedRect: NSRect(x: x, y: 5, width: width, height: 22), xRadius: 9, yRadius: 9)
        ink(0xffefd8).setFill()
        box.fill()
        let tip = NSBezierPath()
        tip.move(to: NSPoint(x: x+9, y: 24))
        tip.line(to: NSPoint(x: x+3, y: 30))
        tip.line(to: NSPoint(x: x+17, y: 25))
        tip.close()
        tip.fill()
        label(text, x: x+3, y: 15.6, width: width-6, font: font, color: ink(0x413749), align: .center)
    }
}
