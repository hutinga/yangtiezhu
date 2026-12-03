import AppKit

private class StagePanel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

private func stageWindow(size: NSSize, title: String) -> NSPanel {
    let window = StagePanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    window.title = title
    window.backgroundColor = .clear
    window.isOpaque = false
    window.hasShadow = false
    window.hidesOnDeactivate = false
    window.isReleasedWhenClosed = false
    window.animationBehavior = .none
    window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .canJoinAllApplications, .ignoresCycle]
    return window
}

private final class Walker: NSView {
    let pet: PetView
    var actionPose: Int?
    var tilt = 0.0
    var compression = 0.0
    var articulation = 0
    var walking = false
    var right = false
    var stride = 0.0
    override var isFlipped: Bool { true }
    init(pet: PetView) {
        self.pet = pet
        super.init(frame: NSRect(x: 0, y: 0, width: 100, height: 77))
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel("散步的杨铁柱，点按摸头")
        toolTip = "点杨铁柱摸摸头，右键调整漫游和全屏出场"
    }
    required init?(coder: NSCoder) { fatalError() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseUp(with event: NSEvent) { pet.pat() }
    override func accessibilityPerformPress() -> Bool { pet.pat(); return true }
    override func draw(_ dirtyRect: NSRect) {
        if walking || actionPose != nil {
            NSGraphicsContext.saveGraphicsState()
            defer { NSGraphicsContext.restoreGraphicsState() }
            if right {
                let transform = NSAffineTransform()
                transform.translateX(by: bounds.width, yBy: 0)
                transform.scaleX(by: -1, yBy: 1)
                transform.concat()
            }
            if tilt != 0 {
                let pivot=NSAffineTransform()
                pivot.translateX(by:bounds.midX,yBy:bounds.maxY-4)
                pivot.rotate(byDegrees:tilt)
                pivot.translateX(by:-bounds.midX,yBy:4-bounds.maxY)
                pivot.concat()
            }
            var box = bounds.insetBy(dx: 0, dy: 4)
            if let pose = actionPose {
                drawHuntCat(pet.art.huntPoses[pose][articulation], in:box, pose:pose, compression:compression)
            } else {
                let dip=box.height*compression
                box.origin.y+=dip; box.size.height-=dip
                drawSprite(pet.art.walkFrames[Int(stride) % pet.art.walkFrames.count], in:box)
            }
        } else { pet.drawCat(lift: 0, bob: sin(pet.phase) * 0.6) }
    }
}

private final class FireflyView: NSView {
    var glow = 0.0
    override func draw(_ dirtyRect: NSRect) {
        drawFirefly(center:NSPoint(x:bounds.midX,y:bounds.midY),radius:2.7,opacity:glow)
    }
}

private final class VisitView: NSView {
    var elapsed = 0.0
    var game: ToyStage?
    var source = NSPoint.zero
    func toyRect(_ amount:Double) -> NSRect {
        let scale=min(bounds.width*0.92/ToyStage.canvas.width,bounds.height*0.78/ToyStage.canvas.height)
        let width=ToyStage.canvas.width*scale*amount, height=ToyStage.canvas.height*scale*amount
        let x=source.x+(bounds.midX-source.x)*amount
        let y=source.y+(bounds.height*0.79-source.y)*amount
        return NSRect(x:x-width/2,y:y-height,width:width,height:height)
    }
    func advanceToy(_ dt:Double, pointer:NSPoint) {
        guard let stage=game,let host=window else {return}
        let pos=convert(host.convertPoint(fromScreen:pointer),from:nil)
        let r=toyRect(1), scale=r.width/ToyStage.canvas.width
        stage.advance(dt,pointer:NSPoint(x:(pos.x-r.minX)/scale,y:(pos.y-r.minY)/scale))
    }
    let duration = 8.0
    let pet: PetView
    var dismiss: (() -> Void)?
    override var isFlipped: Bool { true }
    init(frame: NSRect, pet: PetView) {
        self.pet = pet
        super.init(frame: frame)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel("杨铁柱来啦，点按结束全屏出场")
    }
    required init?(coder: NSCoder) { fatalError() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { dismiss?() }
    override func accessibilityPerformPress() -> Bool { dismiss?(); return true }
    override func draw(_ dirtyRect: NSRect) {
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let progress = reduced ? 1 : min(1, elapsed / 0.85)
        let amount = 1 - pow(1 - progress, 3)
        ink(0x151826).withAlphaComponent(0.74 * amount).setFill()
        bounds.fill()
        let boxWidth = min(bounds.width * 0.64, bounds.height * 0.90)
        let boxHeight = min(bounds.height * 0.69, boxWidth * 0.82)
        let act = Pounce(t: max(0, elapsed - 1.15))
        let motion = reduced ? 0.0 : 1.0
        let x = source.x + (bounds.midX + (0.12 - act.advance * 0.23) * boxWidth * motion - source.x) * amount
        let baseline = source.y + (bounds.height * 0.77 - source.y) * amount
        let box = NSRect(x:x - boxWidth*amount/2, y:baseline - boxHeight*amount - boxHeight*0.16*act.height*motion,
                         width:boxWidth*amount, height:boxHeight*amount)
        if reduced {
            drawSprite(pet.art.seated, in:box)
        } else if let stage=game {
            if amount>0.001 {
                let r=toyRect(amount)
                NSGraphicsContext.saveGraphicsState()
                let transform=NSAffineTransform()
                transform.translateX(by:r.minX,yBy:r.minY)
                transform.scale(by:r.width/ToyStage.canvas.width)
                transform.concat()
                stage.draw(stage.bounds)
                NSGraphicsContext.restoreGraphicsState()
            }
        } else if elapsed < 5.9 {
            drawHuntCat(pet.art.huntPoses[act.pose][act.articulation], in:box, pose:act.pose, compression:act.compression)
            let offset = act.insectOffset
            let spot = NSPoint(x:bounds.midX - boxWidth*(0.45+offset.x*0.48), y:baseline-boxHeight*(0.04+offset.y))
            drawFirefly(center:spot,radius:max(4,boxWidth*0.009),opacity:act.glow)
        } else {
            let f = Int((2 + 2*sin((elapsed-5.9)*3 - .pi/2)).rounded())
            drawHuntCat(pet.art.huntPoses[7][f], in:box, pose:7, compression:0)
        }
        if progress < 0.65 { return }
        let hint = "点一下送我回去  ·  " + String(max(1, Int(ceil(duration - elapsed)))) + " 秒"
        let title = game?.toy.title ?? (elapsed < 3.5 ? "嘘，看那点光……" : "它从爪子底下溜走了")
        pet.label(reduced ? "陪我歇一会儿" : title, x: 0, y: bounds.height * 0.852, width: bounds.width, font: .systemFont(ofSize: min(32, bounds.height * 0.047), weight: .semibold), color: ink(0xffeed8), align: .center)
        pet.label(hint, x: 0, y: bounds.height * 0.912, width: bounds.width, font: .systemFont(ofSize: 15, weight: .medium), color: .white, align: .center)
    }
}

enum PetDisplay: String, CaseIterable {
    case secondary, primary, pointer

    var title: String {
        switch self {
        case .secondary: return "副屏优先"
        case .primary: return "主屏"
        case .pointer: return "鼠标所在屏幕"
        }
    }

    func select(from screens: [NSScreen], pointer: NSPoint) -> NSScreen? {
        // AppKit puts the menu-bar display first. NSScreen.main follows keyboard focus.
        switch self {
        case .secondary: return screens.dropFirst().first ?? screens.first
        case .primary: return screens.first
        case .pointer: return screens.first { $0.frame.contains(pointer) } ?? screens.first
        }
    }
}

final class Outings: NSObject {
    private let pet: PetView
    private let defaults: UserDefaults
    private let walker: Walker
    private let roamWindow: NSPanel
    private var visit: NSPanel?
    private var visitView: VisitView?
    private var started = 0.0
    private var path: WalkPath?
    var paceFactor = 1.0 { didSet { if oldValue != paceFactor {path=nil} } }
    var roamingEnabled: Bool { roams }
    var isVisiting: Bool { visit != nil }
    private let voice = stageWindow(size:NSSize(width:200,height:52),title:"杨铁柱说")
    private let caption = NSTextField(wrappingLabelWithString:"")
    private var voiceUntil = 0.0
    var onToyContact: ((String)->Void)?
    private var lastToyMoment = ""
    var toyMoment:String {
        if let stage=toyStage, !stage.lastMoment.isEmpty {return stage.lastMoment}
        return lastToyMoment
    }
    private var toyStage: ToyStage?
    private var toyHost: NSPanel?
    private var toyScreen: NSScreen?
    private var afterToy: NSPoint?
    private var recentVisit: Int = Int.random(in:0...3)
    private(set) var gesture:GesturePlayback?
    var pointerContext:String {
        let p=NSEvent.mouseLocation
        guard let host=toyHost ?? (roamWindow.isVisible ? roamWindow : pet.window),
              host.screen?.frame.contains(p)==true else {return "另一块屏幕"}
        return hypot(p.x-host.frame.midX,p.y-host.frame.midY)<roamWindow.frame.width*0.88 ? "近" : "远"
    }
    func beginGesture(_ playback:GesturePlayback) {
        endToy()
        stopHunt()
        huntRequested=false
        gesture=playback
        path=nil
    }
    func endGesture() {
        guard gesture != nil else {return}
        gesture=nil
        if pet.life.activity == .improvising {pet.life.perform(.idle,seconds:0,now:pet.wallTime)}
        walker.tilt=0; walker.compression=0; walker.actionPose=nil
    }
    private var restingPose = 0
    private var huntStart: Double?
    private var huntRequested = false
    private var huntFrom = NSPoint.zero
    private var huntTo = NSPoint.zero
    private var nextHunt = 0.0
    private var hoverAllowed = 0.0
    private var hoverTime = 0.0
    private var lastPointer = NSPoint.zero
    private let sparkView = FireflyView(frame:NSRect(x:0,y:0,width:30,height:30))
    private let spark = stageWindow(size:NSSize(width:30,height:30),title:"杨铁柱的萤火虫")
    private var restUntil = 0.0
    private var nextVisit = Double.infinity
    private var interval: Int
    private var roams: Bool
    private let scaleOptions = [100, 150, 200, 250]
    private var scalePercent: Int
    private var screenID: NSNumber?
    private var display: PetDisplay
    private let intervals = [5, 15, 25, 45, 60, 0]
    private var clock: Double { ProcessInfo.processInfo.systemUptime }
    init(pet: PetView, defaults: UserDefaults = .standard) {
        self.pet = pet
        self.defaults = defaults
        display = PetDisplay(rawValue: defaults.string(forKey: "petDisplay") ?? "") ?? .secondary
        walker = Walker(pet: pet)
        roamWindow = stageWindow(size: walker.bounds.size, title: "杨铁柱散步")
        interval = defaults.object(forKey: "visitMinutes") as? Int ?? 25
        scalePercent = defaults.object(forKey: "roamScalePercent") as? Int ?? 200
        roams = defaults.object(forKey: "freeRoam") as? Bool ?? true
        super.init()
        if !intervals.contains(interval) { interval = 25 }
        roamWindow.contentView = walker
        if !scaleOptions.contains(scalePercent) { scalePercent = 200 }
        resizeWalker()
        spark.contentView = sparkView
        spark.ignoresMouseEvents = true
        spark.setAccessibilityElement(false)
        voice.ignoresMouseEvents = true
        if let box = voice.contentView {
            box.wantsLayer = true
            box.layer?.cornerRadius = 10
            box.layer?.backgroundColor = ink(0xfff0db).cgColor
            caption.textColor = ink(0x413749)
            caption.font = .systemFont(ofSize:13,weight:.medium)
            caption.isSelectable = false
            box.addSubview(caption)
        }
        nextHunt = clock + 12
        walker.menu = pet.menu
        roamWindow.level = pet.window?.level ?? .floating
        resetVisitTimer()
    }

    private func resizeWalker() {
        let scale = CGFloat(scalePercent) / 100
        let base = NSSize(width: 100, height: 77)
        roamWindow.setContentSize(NSSize(width: base.width * scale, height: base.height * scale))
        walker.setBoundsSize(base)
        path = nil
        walker.needsDisplay = true
    }

    @objc private func setScale(_ sender: NSMenuItem) {
        guard scaleOptions.contains(sender.tag) else { return }
        endToy()
        scalePercent = sender.tag
        defaults.set(scalePercent, forKey: "roamScalePercent")
        for item in sender.menu?.items ?? [] { item.state = item.tag == scalePercent ? .on : .off }
        resizeWalker()
    }

    private func resetVisitTimer() { nextVisit = interval == 0 ? .infinity : clock + Double(interval * 60) }
    func addMenu(to menu: NSMenu) {
        let roaming = menu.addItem(withTitle: "让杨铁柱自由散步", action: #selector(toggleRoam(_:)), keyEquivalent: "")
        roaming.target = self
        roaming.state = roams ? .on : .off
        let toys = NSMenu()
        for toy in CatToy.allCases {
            let item = toys.addItem(withTitle:toy.title,action:#selector(chooseToy(_:)),keyEquivalent:"")
            item.target=self
            item.representedObject=toy.rawValue
        }
        menu.addItem(withTitle:"玩具盒",action:nil,keyEquivalent:"").submenu=toys
        menu.addItem(withTitle: "放一只萤火虫", action: #selector(inviteHunt), keyEquivalent: "").target = self
        menu.addItem(withTitle: "立即全屏出场", action: #selector(showNow), keyEquivalent: "").target = self
        let displays = NSMenu()
        for option in PetDisplay.allCases {
            let item = displays.addItem(withTitle: option.title, action: #selector(setDisplay(_:)), keyEquivalent: "")
            item.representedObject = option.rawValue
            item.state = option == display ? .on : .off
            item.target = self
        }
        menu.addItem(withTitle: "活动屏幕", action: nil, keyEquivalent: "").submenu = displays
        let sizes = NSMenu()
        for scale in scaleOptions {
            let item = sizes.addItem(withTitle: String(scale) + "%", action: #selector(setScale(_:)), keyEquivalent: "")
            item.tag = scale
            item.target = self
            item.state = scale == scalePercent ? .on : .off
        }
        menu.addItem(withTitle: "散步大小", action: nil, keyEquivalent: "").submenu = sizes
        let timing = NSMenu()
        for minutes in intervals {
            let item = timing.addItem(withTitle: minutes == 0 ? "关闭定时出场" : "每 " + String(minutes) + " 分钟", action: #selector(setInterval(_:)), keyEquivalent: "")
            item.target = self
            item.tag = minutes
            item.state = minutes == interval ? .on : .off
        }
        menu.addItem(withTitle: "全屏出场间隔", action: nil, keyEquivalent: "").submenu = timing
    }
    @objc private func setDisplay(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? String, let option = PetDisplay(rawValue: value) else { return }
        display = option
        defaults.set(value, forKey: "petDisplay")
        for item in sender.menu?.items ?? [] { item.state = (item.representedObject as? String) == value ? .on : .off }
        frame(now: clock, dt: 0)
    }

    @objc private func toggleRoam(_ sender: NSMenuItem) {
        endGesture()
        endToy()
        stopHunt()
        huntRequested = false
        roams.toggle()
        defaults.set(roams, forKey: "freeRoam")
        sender.state = roams ? .on : .off
        path = nil
        frame(now: clock, dt: 0)
    }
    @objc private func setInterval(_ sender: NSMenuItem) {
        guard intervals.contains(sender.tag) else { return }
        interval = sender.tag
        defaults.set(interval, forKey: "visitMinutes")
        for item in sender.menu?.items ?? [] { item.state = item.tag == interval ? .on : .off }
        resetVisitTimer()
    }
    @objc private func chooseToy(_ item:NSMenuItem) {
        guard let raw=item.representedObject as? String, let toy=CatToy(rawValue:raw) else {return}
        startToy(toy,seconds:25,pace:nil,mood:nil,manual:true)
    }
    func startToy(_ toy:CatToy, seconds:Double, pace:String?, mood:String?, manual:Bool) {
        guard let screen=display.select(from:NSScreen.screens,pointer:NSEvent.mouseLocation) else {return}
        endToy()
        if visit != nil {endVisit()}
        stopHunt()
        huntRequested=false
        path=nil
        let stage=ToyStage(pet:pet,toy:toy,pace:pace=="brisk" ? 1.2 : pace=="slow" ? 0.82 : 1,shy:mood=="shy")
        stage.onContact = { [weak self] note in self?.onToyContact?(note) }
        stage.menu=pet.menu
        let area=screen.visibleFrame
        let scale=min(Double(scalePercent)/100,area.width/ToyStage.canvas.width,area.height/ToyStage.canvas.height)
        let size=NSSize(width:ToyStage.canvas.width*scale,height:ToyStage.canvas.height*scale)
        let host=stageWindow(size:size,title:toy.title)
        host.ignoresMouseEvents=true
        host.contentView=stage
        stage.setBoundsSize(ToyStage.canvas)
        let prior=roamWindow.isVisible ? roamWindow.frame : pet.window?.frame ?? area
        let at=prior.intersects(area) ? NSPoint(x:prior.midX,y:prior.minY) : NSPoint(x:area.midX,y:area.midY)
        host.setFrameOrigin(NSPoint(x:max(area.minX,min(area.maxX-size.width,at.x-stage.catX*scale)),y:max(area.minY,min(area.maxY-size.height,at.y))))
        host.level=pet.window?.level ?? .floating
        toyScreen=screen; toyStage=stage; toyHost=host
        roamWindow.orderOut(nil)
        pet.life.beginToy(toy,seconds:seconds,manual:manual,now:pet.wallTime)
        if manual { sayBesideCat("",seconds:0) }
        pet.catIsAway=true
        host.orderFrontRegardless()
    }
    func endToy() {
        guard let stage=toyStage, let host=toyHost else {return}
        let scale=host.frame.width/ToyStage.canvas.width
        if !stage.lastMoment.isEmpty {lastToyMoment=stage.lastMoment}
        afterToy=NSPoint(x:host.frame.minX+stage.catX*scale-roamWindow.frame.width/2,y:host.frame.minY+16*scale)
        host.orderOut(nil)
        if pet.life.activity==stage.toy.activity {pet.life.perform(.idle,seconds:0,now:pet.wallTime)}
        toyStage=nil; toyHost=nil; toyScreen=nil
        pet.catIsAway=false
    }
    func performHunt() {
        endToy()
        huntRequested = true
        frame(now:clock,dt:0)
    }
    func sayBesideCat(_ text:String, seconds:Double) {
        voiceUntil = text.isEmpty ? 0 : clock + seconds
        caption.stringValue=text
        let font=caption.font ?? .systemFont(ofSize:13)
        let width=min(224,max(60,ceil((text as NSString).size(withAttributes:[.font:font]).width)+5))
        let height=ceil((text as NSString).boundingRect(with:NSSize(width:width-3,height:130),options:[.usesLineFragmentOrigin,.usesFontLeading],attributes:[.font:font]).height)+5
        voice.setContentSize(NSSize(width:width+20,height:height+11))
        caption.frame=NSRect(x:10,y:5,width:width,height:height)
        locateVoice()
    }
    private func locateVoice() {
        guard voiceUntil > clock, visit == nil,
              let host = toyHost ?? (roamWindow.isVisible ? roamWindow : pet.window), let screen=host.screen else {
            if voice.isVisible {voice.orderOut(nil)}
            return
        }
        let area=screen.visibleFrame, size=voice.frame.size
        var f=host.frame
        if let stage=toyStage {
            let scale=f.width/ToyStage.canvas.width
            f=NSRect(x:f.minX+(stage.catX-48)*scale,y:f.minY+14*scale,width:96*scale,height:77*scale)
        }
        let x=max(area.minX,min(area.maxX-size.width,f.midX-size.width/2))
        let y=f.maxY+size.height+3 <= area.maxY ? f.maxY+3 : max(area.minY,f.minY-size.height-3)
        let origin=NSPoint(x:x.rounded(),y:y.rounded())
        if voice.frame.origin != origin {voice.setFrameOrigin(origin)}
        let level=NSWindow.Level(rawValue:host.level.rawValue+1)
        if voice.level != level {voice.level=level}
        if !voice.isVisible {voice.orderFrontRegardless()}
    }

    @objc private func inviteHunt() {
        endToy()
        if pet.life.activity == .asleep { pet.life.toggleSleep(pet.wallTime) }
        huntRequested = true
        frame(now:clock,dt:0)
    }
    private func stopHunt() {
        if huntStart != nil { pet.life.finishHunt(pet.wallTime) }
        huntStart = nil
        walker.actionPose = nil
        walker.compression = 0
        if spark.isVisible { spark.orderOut(nil) }
    }
    @objc func showNow() { show(at: clock) }
    private func show(at now: Double) {
        guard visit == nil, let screen = display.select(from: NSScreen.screens, pointer: NSEvent.mouseLocation) else { return }
        endGesture()
        endToy()
        stopHunt()
        let area = screen.frame
        let window = stageWindow(size: area.size, title: "杨铁柱全屏出场")
        window.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        let canvas = VisitView(frame: NSRect(origin: .zero, size: area.size), pet: pet)
        let shows: [CatToy?]=[nil,.paperball,.hidebox,.bubbles]
        if let toy=shows[recentVisit] {canvas.game=ToyStage(pet:pet,toy:toy,pace:1,shy:false)}
        recentVisit=(recentVisit+1)%shows.count
        let start = roamWindow.isVisible ? roamWindow.frame : pet.window?.frame ?? area
        canvas.source = NSPoint(x: min(area.width, max(0, start.midX - area.minX)), y: min(area.height, max(0, area.maxY - start.midY)))
        canvas.dismiss = { [weak self] in self?.endVisit() }
        window.contentView = canvas
        window.setFrame(area, display: true)
        visitView = canvas
        visit = window
        started = now
        pet.catIsAway = true
        roamWindow.orderOut(nil)
        window.orderFrontRegardless()
    }
    private func endVisit() {
        visit?.orderOut(nil)
        visit = nil
        visitView = nil
        resetVisitTimer()
        pet.catIsAway = false
        pet.needsDisplay = true
    }
    func frame(now: Double, dt: Double, pointer: NSPoint = NSEvent.mouseLocation) {
        defer { if voiceUntil > 0 {locateVoice(); if voiceUntil <= clock {voiceUntil=0}} }
        if let canvas = visitView {
            canvas.elapsed = now - started
            canvas.advanceToy(dt,pointer:pointer)
            if canvas.elapsed >= canvas.duration || !NSScreen.screens.contains(where: { $0.frame == visit?.frame }) { endVisit() }
            else { canvas.window?.alphaValue = 1 - ease((canvas.elapsed - 7.55)/0.45); canvas.needsDisplay = true }
            return
        }
        if let stage=toyStage,let host=toyHost {
            let screen=display.select(from:NSScreen.screens,pointer:pointer)
            if pet.life.activity == stage.toy.activity, let screen=screen {
                if screen != toyScreen || !screen.visibleFrame.contains(host.frame) {
                    let r=screen.visibleFrame, size=host.frame.size
                    host.setFrameOrigin(NSPoint(x:max(r.minX,min(r.maxX-size.width,r.midX-size.width/2)),y:max(r.minY,min(r.maxY-size.height,r.midY-size.height/2))))
                    toyScreen=screen
                }
                let local=stage.convert(host.convertPoint(fromScreen:pointer),from:nil)
                stage.advance(dt,pointer:local)
                let ignore = !stage.accepts(local)
                if host.ignoresMouseEvents != ignore {host.ignoresMouseEvents=ignore}
                if let level=pet.window?.level,host.level != level {host.level=level}
                return
            }
            endToy()
        }
        if now >= nextVisit && gesture == nil { show(at: now); return }
        guard (roams || huntRequested || huntStart != nil), pet.life.activity != .fishing, let screen = display.select(from: NSScreen.screens, pointer: pointer) else {
            stopHunt()
            huntRequested = false
            if roamWindow.isVisible { roamWindow.orderOut(nil) }
            pet.catIsAway = false
            walker.walking = false
            return
        }
        pet.catIsAway = true
        let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        let size = roamWindow.frame.size
        let area = screen.visibleFrame.insetBy(dx: 8, dy: 8)
        let xMax = max(area.minX, area.maxX-size.width)
        let yMax = max(area.minY, area.maxY-size.height)
        var origin = roamWindow.frame.origin
        if !roamWindow.isVisible || screenID != id || !area.contains(roamWindow.frame) {
            stopHunt()
            gesture?.reposition()
            screenID = id
            let dock = pet.window?.frame ?? area
            let entry = afterToy ?? (dock.intersects(area) ? NSPoint(x:dock.minX,y:dock.midY) : NSPoint(x:area.midX-size.width/2,y:area.midY-size.height/2))
            afterToy=nil
            origin = NSPoint(x: min(xMax, max(area.minX, entry.x)), y: min(yMax, max(area.minY, entry.y)))
            roamWindow.setFrameOrigin(origin)
            path = nil
            restUntil = now
            roamWindow.orderFrontRegardless()
        }
        let level = pet.window?.level ?? .floating
        if roamWindow.level != level { roamWindow.level = level }
        walker.walking = false
        let center = NSPoint(x:origin.x+size.width/2,y:origin.y+size.height/2)
        let near = screen.frame.contains(pointer) && hypot(pointer.x-center.x,pointer.y-center.y) < size.width*0.88
        let steady = hypot(pointer.x-lastPointer.x,pointer.y-lastPointer.y) < 5
        hoverTime = near && steady ? hoverTime+dt : 0
        lastPointer = pointer
        if let play=gesture {
            if pet.life.activity == .improvising {
                let limits=NSRect(x:area.minX,y:area.minY,width:xMax-area.minX,height:yMax-area.minY)
                let (sample,p,right)=play.advance(dt:dt,origin:origin,limits:limits,size:size,
                    pointer:screen.frame.contains(pointer) ? pointer : nil,reduced:NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
                let scale=screen.backingScaleFactor
                let aligned=NSPoint(x:(p.x*scale).rounded()/scale,y:(p.y*scale).rounded()/scale)
                let strideDelta=(aligned.x-origin.x)*(right ? 1.0 : -1.0)*24/(59*Double(scalePercent)/100)
                walker.stride=(walker.stride+strideDelta).truncatingRemainder(dividingBy:24)
                if walker.stride<0 {walker.stride+=24}
                walker.right=right; walker.actionPose=sample.pose; walker.walking=sample.pose==nil
                walker.compression=sample.compression; walker.tilt=sample.tilt; walker.articulation=sample.articulation
                if aligned != origin {roamWindow.setFrameOrigin(aligned)}
                walker.needsDisplay=true
                return
            }
            endGesture()
        }
        let wantsPlay = huntRequested || (pet.life.activity == .idle && ((!pet.life.usesDirector && pet.wallTime >= pet.life.directedUntil && now >= nextHunt) || (pet.wallTime >= pet.life.directedUntil && hoverTime > 0.50 && now >= restUntil && now >= hoverAllowed)))
        if huntStart == nil && wantsPlay {
            huntRequested = false
            if pet.life.hunt(pet.wallTime) {
                huntFrom = origin
                let roomRight = xMax-origin.x
                let roomLeft = origin.x-area.minX
                let towardRight = near && min(roomRight,roomLeft) > size.width*0.55 ? pointer.x > center.x : roomRight > roomLeft
                let sign = towardRight ? 1.0 : -1.0
                let offset = near ? min(size.width*1.25,max(size.width*0.50,abs(pointer.x-center.x))) : size.width*0.92
                huntTo = NSPoint(x:max(area.minX,min(xMax,origin.x+sign*offset)), y:max(area.minY,min(yMax,origin.y+size.height*0.08)))
                walker.right = towardRight
                huntStart = now
                path = nil
                nextHunt = now + .random(in:48...95)
                hoverAllowed = now + 14
            }
        }
        if let began = huntStart, pet.life.activity == .hunting, now-began < Pounce.duration {
            let act = Pounce(t:now-began)
            walker.articulation = act.articulation
            walker.actionPose = act.pose
            walker.compression = act.compression
            let x = huntFrom.x+(huntTo.x-huntFrom.x)*act.advance
            let y = min(yMax,huntFrom.y+(huntTo.y-huntFrom.y)*act.advance+size.height*0.31*act.height)
            roamWindow.setFrameOrigin(NSPoint(x:x,y:y))
            let sign = walker.right ? 1.0 : -1.0
            let flight = act.insectOffset
            let sparkX = huntTo.x+size.width*(0.5+sign*(0.29+flight.x))
            let sparkY = huntTo.y+size.height*(0.10+flight.y)
            spark.setFrameOrigin(NSPoint(x:max(area.minX,min(area.maxX-30,sparkX-15)),y:max(area.minY,min(area.maxY-30,sparkY-15))))
            spark.level = NSWindow.Level(rawValue:roamWindow.level.rawValue+1)
            if !spark.isVisible { spark.orderFrontRegardless() }
            sparkView.glow = act.glow
            sparkView.needsDisplay = true
        } else {
            if huntStart != nil { stopHunt(); restingPose = 7; restUntil = now + 0.8 }
            walker.actionPose = nil
            walker.articulation = Int((2 + 2*sin(now*2.2)).rounded())
            if pet.life.activity == .idle && now >= restUntil {
                if path == nil {
                    let end = NSPoint(x:.random(in:area.minX...xMax), y:.random(in:area.minY...yMax))
                    let dx = end.x-origin.x, dy = end.y-origin.y
                    let distance = max(1,hypot(dx,dy))
                    let curve = Double.random(in:-0.14...0.14)
                    let bend = NSPoint(x:max(area.minX,min(xMax,(origin.x+end.x)/2-dy*curve)), y:max(area.minY,min(yMax,(origin.y+end.y)/2+dx*curve)))
                    let duration = max(0.8,distance/(86*paceFactor*sqrt(Double(scalePercent)/100))) + 0.34
                    path = WalkPath(start:origin,bend:bend,end:end,began:now,duration:duration,turning:walker.right != (dx>0),wasRight:walker.right)
                }
                if let route = path {
                    let beat = route.sample(now)
                    walker.actionPose = beat.turnPose
                    walker.right = beat.turnPose == 0 ? route.wasRight : route.facesRight
                    walker.walking = beat.turnPose == nil
                    let prior = route.sample(now-dt).position
                    let step = hypot(beat.position.x-prior.x,beat.position.y-prior.y)
                    walker.stride += step * 24 / (59 * Double(scalePercent)/100)
                    let pixels = screen.backingScaleFactor
                    let aligned = NSPoint(x:(beat.position.x*pixels).rounded()/pixels, y:(beat.position.y*pixels).rounded()/pixels)
                    if aligned != origin { roamWindow.setFrameOrigin(aligned) }
                    if beat.arrived { path = nil; restUntil = now + .random(in:1.1...3.4); restingPose = [0,2,6].randomElement()! }
                }
            } else if pet.life.activity == .idle {
                walker.actionPose = restingPose
            } else {
                path = nil
            }
        }
        walker.needsDisplay = true
    }
}
