import AppKit

enum CatToy: String, CaseIterable {
    case paperball, hidebox, bubbles
    var title: String {
        switch self {
        case .paperball: return "和杨铁柱传纸团"
        case .hidebox: return "纸箱躲猫猫"
        case .bubbles: return "戳网速泡泡"
        }
    }
    var activity: CatActivity {
        switch self {
        case .paperball: return .paperball
        case .hidebox: return .hidebox
        case .bubbles: return .bubbles
        }
    }
}

private struct Bubble {
    var x, y, radius, speed, phase: Double
}
private struct Ripple {
    var x, y, age: Double
}

// Coordinates are in drawing points, with a shared floor at y=132.
final class ToyStage: NSView {
    static let canvas = NSSize(width:310,height:148)
    let pet: PetView
    let toy: CatToy
    let tempo: Double
    var onContact: ((String)->Void)?
    private(set) var age = 0.0
    private(set) var catX = 65.0
    private var catY = 132.0
    private var facing = 1.0
    private var pose = 0
    private var stride = 0.0
    private var trotting = false
    private var charge = 0.0
    private var ballX = 175.0, ballY = 90.0, vx = -55.0, vy = 0.0, spin = 0.0
    private var cooldown = 0.0
    private var windup = 0.0
    private var returnX: Double?
    private(set) var lastMoment = ""
    private var peek = 0.0, hold = 0.0
    private var bubbles: [Bubble] = []
    private var ripples: [Ripple] = []
    private var spawnIn = 0.0
    private var jump = 0.0, jumpHeight = 0.0
    private var shy = false
    private var boxX = 176.0
    override var isFlipped: Bool { true }
    init(pet:PetView, toy:CatToy, pace:Double, shy:Bool) {
        self.pet=pet; self.toy=toy; self.tempo=pace; self.shy=shy
        super.init(frame:NSRect(origin:.zero,size:Self.canvas))
        boxX = .random(in:155...200)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(toy.title)
        toolTip = [.paperball:"点纸团，给杨铁柱传球",.hidebox:"移近箱口，或点纸箱叫杨铁柱探头",.bubbles:"和杨铁柱一起点破泡泡"][toy]
    }
    required init?(coder:NSCoder) { fatalError() }
    private var reduced: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    private var ballPoint: NSPoint { NSPoint(x:ballX,y:ballY) }
    private var boxFrame: NSRect { NSRect(x:boxX-49,y:88,width:98,height:48) }
    private var catFrame: NSRect { NSRect(x:catX-49,y:catY-77,width:98,height:77) }
    private func hitBubble(_ p:NSPoint) -> Int? {
        bubbles.indices.reversed().first { hypot(bubbles[$0].x-p.x,bubbles[$0].y-p.y) < bubbles[$0].radius+5 }
    }
    func accepts(_ p:NSPoint) -> Bool {
        switch toy {
        case .paperball: return hypot(ballX-p.x,ballY-p.y)<14 || catFrame.contains(p)
        case .hidebox: return boxFrame.insetBy(dx:-3,dy:-4).contains(p) || catFrame.intersection(bounds).contains(p)
        case .bubbles: return hitBubble(p) != nil || catFrame.contains(p)
        }
    }
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }
    override func mouseDown(with event:NSEvent) { interact(at:convert(event.locationInWindow,from:nil)) }
    override func accessibilityPerformPress() -> Bool {
        switch toy {
        case .paperball: interact(at:ballPoint)
        case .hidebox: interact(at:NSPoint(x:boxX,y:108))
        case .bubbles:
            if let b=bubbles.first { interact(at:NSPoint(x:b.x,y:b.y)) } else { return false }
        }
        return true
    }
    func interact(at point:NSPoint) {
        switch toy {
        case .paperball where hypot(ballX-point.x,ballY-point.y)<14:
            let direction = catX > ballX ? 1.0 : -1.0
            returnX=ballX; windup=0
            vx = direction * .random(in:85...125); vy = -95; cooldown=0.22
            lastMoment="主人把纸团传了回来"; onContact?(lastMoment)
        case .hidebox where boxFrame.insetBy(dx:-3,dy:-4).contains(point):
            hold=2.0; lastMoment="主人敲敲纸箱，杨铁柱探头看"; onContact?(lastMoment)
        case .bubbles:
            if let index=hitBubble(point) {
                pop(index)
                lastMoment="主人和杨铁柱一起戳破了泡泡"; onContact?(lastMoment)
            } else if catFrame.contains(point) {pet.pat()}
        default: if catFrame.contains(point) { pet.pat() }
        }
    }
    private func approach(_ target:Double, speed:Double, dt:Double) {
        let dx = target-catX
        guard abs(dx)>1 else {return}
        let distance=min(abs(dx),speed*dt)
        facing=dx>0 ? 1 : -1
        catX+=distance*facing
        stride+=distance*24/59
        trotting=true
    }
    private func pop(_ index:Int) {
        let b=bubbles.remove(at:index)
        ripples.append(Ripple(x:b.x,y:b.y,age:0))
    }
    func advance(_ dt:Double, pointer:NSPoint?) {
        let delta=min(0.08,max(0,dt))
        age+=delta
        let step=delta*tempo
        trotting=false; charge=0
        cooldown=max(0,cooldown-step)
        switch toy {
        case .paperball:
            ballX+=vx*step; ballY+=vy*step; vy+=300*step
            if ballY>=124 {
                ballY=124; vy=abs(vy)>17 ? -abs(vy)*0.43 : 0; vx*=exp(-1.05*step)
            }
            if ballX<12 || ballX>298 { ballX=max(12,min(298,ballX)); vx *= -0.75 }
            spin+=vx*step*3
            let side=ballX>catX ? 1.0 : -1.0
            let target=max(47,min(263,ballX-side*32))
            pose=cooldown>0.7 ? 6 : 2
            if cooldown<=0.75 && abs(target-catX)>2 { approach(target,speed:75,dt:step) }
            if abs(ballX-catX)<47 && cooldown==0 && ballY>102 {
                windup+=step
                if windup < (shy ? 0.36 : 0.21) {
                    facing=side; pose=3; trotting=false
                    charge=0.07*ease(windup/0.2)
                    break
                }
                windup=0
                facing=side; pose=6; trotting=false
                let goal=returnX.flatMap { abs($0-ballX)>30 ? $0 : nil }
                let outward = goal.map { $0>ballX ? 1.0 : -1.0 } ?? (ballX<65 ? 1.0 : ballX>245 ? -1.0 : side)
                lastMoment=goal == nil ? "杨铁柱追上了纸团，用爪子把它拍飞" : "杨铁柱把纸团朝主人上次传球的位置拍回去"
                returnX=nil
                vx=outward * .random(in:95...170); vy = -Double.random(in:55...105); cooldown=1.18
            } else {windup=0}
            charge=0.055*sin(.pi*unit(cooldown/1.18))
        case .hidebox:
            let t=age*tempo
            if t<1.35 {
                approach(boxX-63,speed:72,dt:step); pose=2
            } else if t<2.15 {
                let u=unit((t-1.35)/0.80)
                catX=boxX-63+63*ease(u); catY=132-(reduced ? 8 : 52)*sin(.pi*u)+15*ease(u)
                facing=1; pose=u<0.72 ? 4 : 5
            } else {
                let near=pointer.map{hypot($0.x-boxX,$0.y-88)<(shy ? 90 : 64)} ?? false
                hold=max(0,hold-delta)
                if near && hold==0 {lastMoment="主人靠近箱口，杨铁柱缩回去只露出耳朵"}
                let target=hold>0 ? 1 : near ? 0.0 : (0.73+0.23*sin(t*1.6))
                peek+=(target-peek)*(1-exp(-delta*(near && hold==0 ? 8 : 4)))
                catX=boxX+4*sin(t*1.25)*peek; catY=153-42*peek; pose=1
            }
        case .bubbles:
            spawnIn-=step
            if spawnIn<=0 {
                let flow=unit(log10(1+max(0,pet.rates?.0 ?? 0)/1600)/3.5)
                spawnIn=1.85-flow*1.23
                bubbles.append(Bubble(x:.random(in:32...278),y:128,radius:.random(in:5...10),speed:.random(in:12...19),phase:.random(in:0...6)))
            }
            for i in bubbles.indices {
                bubbles[i].y-=bubbles[i].speed*step
                bubbles[i].x+=sin(age*2+bubbles[i].phase)*7*step
            }
            bubbles.removeAll{$0.y < -12}
            for i in ripples.indices { ripples[i].age+=delta }
            ripples.removeAll{$0.age>0.37}
            if jump>0 {
                jump=max(0,jump-step)
                let u=1-jump/0.8
                catY=132-(reduced ? 6 : jumpHeight)*sin(.pi*u)
                pose=u<0.75 ? 4 : 5
                let paw=NSPoint(x:catX+facing*32,y:catY-23)
                if let i=bubbles.indices.first(where:{ hypot(bubbles[$0].x-paw.x,bubbles[$0].y-paw.y)<bubbles[$0].radius+10 }) {pop(i); lastMoment="杨铁柱跳起来，用前爪戳破了一个泡泡"}
                if jump==0 {catY=132}
            } else if let b=bubbles.filter({$0.y>47 && $0.y<110}).min(by:{abs($0.x-catX)<abs($1.x-catX)}) {
                let sign=b.x>catX ? 1.0 : -1.0
                let target=max(46,min(264,b.x-32*sign))
                if abs(target-catX)>4 { approach(target,speed:94,dt:step); pose=2 }
                else if cooldown==0 { facing=sign; pose=3; jump=0.8; jumpHeight=max(6,min(55,115-b.y)); cooldown=1.25 }
            } else {pose=0}
        }
        needsDisplay=true
    }

    private func poly(_ points:[(Double,Double)], _ color:UInt32, stroke:Bool=false) {
        let path=NSBezierPath()
        for (i,p) in points.enumerated() {
            let q=NSPoint(x:p.0,y:p.1)
            if i==0 {path.move(to:q)} else {path.line(to:q)}
        }
        if stroke { ink(color).setStroke(); path.lineWidth=0.8; path.stroke() }
        else { path.close(); ink(color).setFill(); path.fill() }
    }
    private func drawBox(front:Bool) {
        let x=boxX
        if !front {
            poly([(x-44,94),(x-36,80),(x+33,80),(x+44,92),(x+35,106),(x-34,106)],0x76503a)
            poly([(x-36,80),(x-42,71),(x+25,71),(x+33,80)],0xce9e6c)
            return
        }
        poly([(x-43,93),(x+26,96),(x+24,135),(x-41,131)],0xd1a16d)
        poly([(x+26,96),(x+43,87),(x+40,125),(x+24,135)],0xa77449)
        // Short irregular fibres stay fixed on the front carton panel.
        for i in 0..<75 {
            let u=Double((i*37)%79)/79, v=Double((i*53)%83)/83
            let px=x-39+u*60, py=101+u*3+v*26
            poly([(px,py),(px+0.9+v,py+0.17)],i.isMultiple(of:3) ? 0xc89764 : 0xd6a975,stroke:true)
        }
        let knock=hold>1.4 && !reduced ? sin((2-hold)*25)*(hold-1.4)*5 : 0
        poly([(x-43,93),(x+26,96),(x+23,105+knock),(x-49,101+knock)],0xe4b784)
        poly([(x+26,96),(x+43,87),(x+49,92),(x+30,103)],0xbd8a57)
        poly([(x-14,104),(x-5,104.7),(x-6,119),(x-9,117),(x-14,119)],0xf4d6a5)
        poly([(x+3,115),(x+17,116),(x+16,124),(x+2,123)],0xffebc7)
        for i in [4,6,9,10,13,15] {poly([(x+Double(i),117),(x+Double(i)-0.2,121)],0x725c50,stroke:true)}
    }
    override func draw(_ dirtyRect:NSRect) {
        NSGraphicsContext.current?.imageInterpolation = .high
        if toy == .hidebox {drawBox(front:false)}
        NSGraphicsContext.saveGraphicsState()
        if toy == .hidebox && age*tempo>1.85 {
            NSBezierPath(rect:NSRect(x:0,y:0,width:bounds.width,height:95)).addClip()
        }
        let mirror=NSAffineTransform()
        mirror.translateX(by:catX,yBy:catY)
        mirror.scaleX(by:facing>0 ? -1 : 1,yBy:1)
        mirror.concat()
        let rect=NSRect(x:-48,y:-75,width:96,height:75)
        if trotting { drawSprite(pet.art.walkFrames[Int(stride)%24],in:rect) }
        else {
            let phase=Int((2+2*sin(age*(pose==1 ? 2.5 : 3.7))).rounded())
            drawHuntCat(pet.art.huntPoses[pose][phase],in:rect,pose:pose,compression:charge)
        }
        NSGraphicsContext.restoreGraphicsState()
        switch toy {
        case .hidebox: drawBox(front:true)
        case .paperball:
            NSGraphicsContext.saveGraphicsState()
            let airborne=unit((124-ballY)/40)
            let shade=NSBezierPath(ovalIn:NSRect(x:ballX-8+2*airborne,y:130,width:16-4*airborne,height:2.4))
            NSColor.black.withAlphaComponent(0.15-0.07*airborne).setFill(); shade.fill()
            let roll=NSAffineTransform(); roll.translateX(by:ballX,yBy:ballY); roll.rotate(byDegrees:spin); roll.concat()
            poly([(-8,-2),(-5,-7),(1,-8),(7,-4),(8,2),(4,7),(-3,8),(-8,4)],0xd5cabb)
            poly([(-8,-2),(-5,-7),(1,-8),(3,-2),(-2,1)],0xfff4de)
            poly([(-2,1),(3,-2),(7,-4),(8,2),(4,4)],0xeee3d0)
            poly([(-7,3),(-2,1),(0,5),(4,7)],0xb19e87,stroke:true)
            NSGraphicsContext.restoreGraphicsState()
        case .bubbles:
            for b in bubbles {
                let r=b.radius
                let frame=NSRect(x:b.x-r,y:b.y-r,width:2*r,height:2*r)
                let path=NSBezierPath(ovalIn:frame)
                NSGradient(starting:ink(0xd0fff8).withAlphaComponent(0.20),ending:ink(0xe4a6e4).withAlphaComponent(0.46))?.draw(in:path,angle:55)
                ink(0xd1f8ff).withAlphaComponent(0.91).setStroke(); path.lineWidth=0.9; path.stroke()
                let glint=NSBezierPath(); glint.appendArc(withCenter:NSPoint(x:b.x,y:b.y),radius:r*0.72,startAngle:210,endAngle:268)
                NSColor.white.withAlphaComponent(0.92).setStroke(); glint.lineWidth=1.4; glint.stroke()
            }
            for p in ripples {
                let u=unit(p.age/0.37)
                for i in 0..<6 {
                    let a=Double(i)*Double.pi/3
                    let r=6+u*11
                    let dot=NSBezierPath(ovalIn:NSRect(x:p.x+cos(a)*r-1,y:p.y+sin(a)*r-1,width:2,height:2))
                    ink(0xcffcff).withAlphaComponent(1-u).setFill(); dot.fill()
                }
            }
        }
    }
}
