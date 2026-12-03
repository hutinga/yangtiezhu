import AppKit

func ink(_ hex: UInt32) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
}

func speed(_ bytes: Double) -> (String, String) {
    let units = ["B/s", "KB/s", "MB/s", "GB/s", "TB/s"]
    var value = bytes
    var index = 0
    while value >= 999.5 && index < units.count - 1 {
        value /= 1000
        index += 1
    }
    return (String(format: index > 0 && value < 100 ? "%.1f" : "%.0f", value), units[index])
}

func drawSprite(_ image: NSImage, in rect: NSRect) {
    let scale = min(rect.width / image.size.width, rect.height / image.size.height)
    let size = NSSize(width: image.size.width * scale, height: image.size.height * scale)
    let target = NSRect(x: rect.midX - size.width / 2, y: rect.maxY - size.height, width: size.width, height: size.height)
    NSGraphicsContext.current?.imageInterpolation = .high
    image.draw(in: target, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
}

let petSize = NSSize(width: 260, height: 112)

class PetView: NSView {
    var life: PetLife
    let companionDefaults: UserDefaults
    var art: CompanionArt
    let landscape = NSImage(contentsOf: Bundle.main.url(forResource: "lagoon", withExtension: "svg")!)!
    var phase = 1.0
    var swim = 0.0
    var rise = 0.0
    var catchTime = 2.0
    var catIsAway = false
    var dragged = false
    var rates: (Double, Double)?
    var blink = false
    var aiMood = "calm"
    var moodStart = 0.0
    var beginDrag: NSPoint?
    var windowStart = NSPoint.zero
    var onRelease: (() -> Void)?
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    init(frame: NSRect, life: PetLife = PetLife(), companionDefaults: UserDefaults = .standard) {
        self.companionDefaults = companionDefaults
        let saved = companionDefaults.string(forKey: "companionID")
        let choice = Companion.all.first { $0.id == saved }
        art = choice.flatMap { try? CompanionArt($0) } ?? (try! CompanionArt(Companion.all[0]))
        self.life = life
        super.init(frame: frame)
        toolTip = "杨铁柱 · ↓ 下载 / ↑ 上传\n摸猫头、点鱼漂钓鱼，右键喂食或陪玩"
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityHelp("点按摸摸杨铁柱，睡着时点按可叫醒")
        setAccessibilityLabel("杨铁柱")
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        drawLagoon()
        speech()
        row(y: 53, down: true, value: rates?.0)
        row(y: 88, down: false, value: rates?.1)
    }

    func row(y: CGFloat, down: Bool, value: Double?) {
        let tint = ink(down ? 0x9fe3cc : 0xf5bb8e)
        let direction: CGFloat = down ? 1 : -1
        let x: CGFloat = 136
        let arrow = NSBezierPath()
        arrow.move(to: NSPoint(x: x, y: y - 5 * direction))
        arrow.line(to: NSPoint(x: x, y: y + 5 * direction))
        arrow.move(to: NSPoint(x: x - 4, y: y + direction))
        arrow.line(to: NSPoint(x: x, y: y + 5 * direction))
        arrow.line(to: NSPoint(x: x + 4, y: y + direction))
        arrow.lineWidth = 1.8
        arrow.lineCapStyle = .round
        arrow.lineJoinStyle = .round
        tint.setStroke()
        arrow.stroke()
        let formatted = value.map(speed) ?? ("…", "B/s")
        label(formatted.0, x: 150, y: y, width: 54, font: .monospacedDigitSystemFont(ofSize: 16, weight: .semibold), color: ink(0xfff8eb), align: .right)
        label(formatted.1, x: 209, y: y + 1, width: 39, font: .systemFont(ofSize: 10.5, weight: .medium), color: ink(0xc4c8cc), align: .left)
    }

    func label(_ text: String, x: CGFloat, y: CGFloat, width: CGFloat, font: NSFont, color: NSColor, align: NSTextAlignment) {
        let style = NSMutableParagraphStyle()
        style.alignment = align
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: style]
        let string = text as NSString
        let height = ceil(string.size(withAttributes: attributes).height)
        string.draw(in: NSRect(x: x, y: y - height / 2, width: width, height: height), withAttributes: attributes)
    }

    override func mouseDown(with event: NSEvent) {
        dragged = false
        beginDrag = NSEvent.mouseLocation
        windowStart = window?.frame.origin ?? .zero
    }
    override func mouseDragged(with event: NSEvent) {
        guard let origin = beginDrag else { return }
        let location = NSEvent.mouseLocation
        guard dragged || hypot(location.x - origin.x, location.y - origin.y) > 3 else { return }
        dragged = true
        window?.setFrameOrigin(NSPoint(x: windowStart.x + location.x - origin.x, y: windowStart.y + location.y - origin.y))
    }
    override func mouseUp(with event: NSEvent) {
        beginDrag = nil
        if dragged { onRelease?() }
        else {
            let point = convert(event.locationInWindow, from: nil)
            if !catIsAway && point.x < 82 && point.y < 77 { pat() }
            else if point.x < 125 { reelIn() }
        }
    }
    var wallTime: Double { Date().timeIntervalSince1970 }
    @objc func pat() { life.pet(wallTime); needsDisplay = true }
    @objc func feed() { life.feed(wallTime); needsDisplay = true }
    @objc func play() { life.play(wallTime); needsDisplay = true }
    @objc func nap() { life.toggleSleep(wallTime); needsDisplay = true }
    @objc func reelIn() {
        guard life.catchFish(wallTime) else { needsDisplay = true; return }
        catchTime = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0.5 : 0
        needsDisplay = true
    }
    override func accessibilityPerformPress() -> Bool {
        pat()
        return true
    }
}

class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var window: NSPanel!
    var pet: PetView!
    var outings: Outings!
    var director: CatDirector!
    var monitor = Monitor()
    var lastDirectorTick = 0.0
    var lastFrame = ProcessInfo.processInfo.systemUptime
    var pinned = UserDefaults.standard.object(forKey: "float") as? Bool ?? true
    var timers: [Timer] = []
    func applicationDidFinishLaunching(_ notification: Notification) {
        window = NSPanel(contentRect: NSRect(origin: .zero, size: petSize), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .canJoinAllApplications, .ignoresCycle]
        window.level = pinned ? .floating : .normal
        window.title = "杨铁柱"
        pet = PetView(frame: NSRect(origin: .zero, size: petSize))
        pet.onRelease = { [weak self] in self?.keepVisible() }
        window.contentView = pet
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        for tag in 1...2 {
            let info = menu.addItem(withTitle: "杨铁柱", action: nil, keyEquivalent: "")
            info.isEnabled = false
            info.tag = tag
        }
        menu.addItem(.separator())
        pet.addCompanions(to: menu)
        let care: [(String, Selector)] = [("摸摸头", #selector(PetView.pat)), ("喂一条小鱼", #selector(PetView.feed)), ("陪玩毛线球", #selector(PetView.play)), ("提竿钓鱼", #selector(PetView.reelIn)), ("哄它睡觉", #selector(PetView.nap))]
        for (title, action) in care {
            menu.addItem(withTitle: title, action: action, keyEquivalent: "").target = pet
        }
        menu.addItem(.separator())
        pet.menu = menu
        outings = Outings(pet: pet)
        director = CatDirector(pet:pet,outings:outings)
        director.addMenu(menu)
        menu.addItem(.separator())
        outings.addMenu(to: menu)
        menu.addItem(.separator())
        let pin = menu.addItem(withTitle: "保持置顶", action: #selector(togglePin(_:)), keyEquivalent: "")
        pin.target = self
        pin.state = pinned ? .on : .off
        menu.addItem(withTitle: "回到右上角", action: #selector(home), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "退出杨铁柱", action: #selector(quit), keyEquivalent: "").target = self
        if let origin = UserDefaults.standard.string(forKey: "origin") {
            window.setFrameOrigin(NSPointFromString(origin))
            keepVisible()
        } else { home() }
        window.orderFrontRegardless()
        update()
        schedule(1) { [weak self] in self?.update() }
        schedule(1.0 / 30) { [weak self] in
            guard let self = self else { return }
            let now = ProcessInfo.processInfo.systemUptime
            let dt = min(0.3, now - self.lastFrame)
            self.lastFrame = now
            if now-self.lastDirectorTick>=0.15 {
                self.lastDirectorTick=now
                self.director.tick()
            }
            self.outings.frame(now: now, dt: dt)
            if self.pet.catIsAway || self.window.occlusionState.contains(.visible) {
                self.pet.animate(dt, reduced: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
            }
        }
        NotificationCenter.default.addObserver(self, selector: #selector(keepVisible), name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }
    func schedule(_ interval: TimeInterval, block: @escaping () -> Void) {
        let timer = Timer(timeInterval: interval, repeats: true) { _ in block() }
        timer.tolerance = interval * 0.1
        RunLoop.main.add(timer, forMode: .common)
        timers.append(timer)
    }
    func applicationWillTerminate(_ notification: Notification) { pet?.life.save() }
    func menuNeedsUpdate(_ menu: NSMenu) {
        let life = pet.life
        menu.item(withTag: 1)?.title = "杨铁柱 · " + ((pet.catIsAway && life.activity == .idle) ? "在桌上散步" : life.status)
        menu.item(withTag: 2)?.title = "饱腹 " + String(life.fullness) + "   精力 " + String(life.energy) + "   " + life.relationship + " ♥" + String(life.bond)
        for item in menu.items {
            if item.action == #selector(PetView.feed) { item.title = "喂一条小鱼（鱼篓 " + String(life.fish) + "）" }
            if item.action == #selector(PetView.nap) { item.title = life.activity == .asleep ? "轻轻叫醒" : "哄它睡觉" }
        }
    }
    func update() {
        pet.life.tick(pet.wallTime)
        pet.rates = monitor.sample()
        if let rates = pet.rates {
            let d = speed(rates.0), u = speed(rates.1)
            pet.setAccessibilityValue("杨铁柱" + pet.life.status + "，下载 " + d.0 + " " + d.1 + "，上传 " + u.0 + " " + u.1)
        }
        pet.needsDisplay = true
    }
    @objc func togglePin(_ sender: NSMenuItem) {
        pinned.toggle()
        sender.state = pinned ? .on : .off
        window.level = pinned ? .floating : .normal
        UserDefaults.standard.set(pinned, forKey: "float")
    }
    @objc func home() {
        guard let screen = NSScreen.main else { return }
        let rect = screen.visibleFrame
        window.setFrameOrigin(NSPoint(x: rect.maxX - petSize.width - 18, y: rect.maxY - petSize.height - 15))
        savePosition()
    }
    @objc func keepVisible() {
        let frame = window.frame
        guard let screen = NSScreen.screens.max(by: {
            let a = frame.intersection($0.visibleFrame), b = frame.intersection($1.visibleFrame)
            return a.width * a.height < b.width * b.height
        }), frame.intersects(screen.visibleFrame) else { home(); return }
        let r = screen.visibleFrame
        window.setFrameOrigin(NSPoint(x: max(r.minX, min(frame.minX, r.maxX - frame.width)), y: max(r.minY, min(frame.minY, r.maxY - frame.height))))
        savePosition()
    }
    func savePosition() { UserDefaults.standard.set(NSStringFromPoint(window.frame.origin), forKey: "origin") }
    @objc func quit() { NSApp.terminate(nil) }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        window.orderFrontRegardless()
        return true
    }
}

let app = NSApplication.shared
if CommandLine.arguments.contains("--check") {
    var meter = Monitor()
    _ = meter.sample()
    for _ in 0..<3 {
        Thread.sleep(forTimeInterval: 1)
        guard let result = meter.sample() else { exit(2) }
        print("download", result.0, "upload", result.1)
    }
    exit(0)
}
if CommandLine.arguments.contains("--test-companions") {
    let domain = "yangtiezhu.test." + UUID().uuidString
    let prefs = UserDefaults(suiteName: domain)!
    prefs.set("removed-companion", forKey: "companionID")
    func makeView() -> PetView {
        PetView(frame: NSRect(origin: .zero, size: petSize), life: PetLife(defaults: prefs), companionDefaults: prefs)
    }
    let view = makeView()
    precondition(view.art.companion.id == "bobtail")
    let parent = NSMenu()
    view.addCompanions(to: parent)
    let picker = parent.items[0].submenu!
    for (index, choice) in Companion.all.enumerated() {
        picker.performActionForItem(at: index)
        precondition(view.art.companion.id == choice.id && picker.items[index].state == .on)
        precondition(view.art.walkFrames.count == 24 && view.art.huntPoses.flatMap { $0 }.count == 40)
        precondition(makeView().art.companion.id == choice.id)
    }
    prefs.removePersistentDomain(forName: domain)
    print("Passed companion menu, animation frames, saved selection and fallback")
    exit(0)
}
if CommandLine.arguments.count == 3 && CommandLine.arguments[1] == "--preview" {
    let suite = "netpet.preview." + UUID().uuidString
    let prefs = UserDefaults(suiteName: suite)!
    defer { prefs.removePersistentDomain(forName: suite) }
    if let choice = ProcessInfo.processInfo.environment["PET_COMPANION"] { prefs.set(choice, forKey: "companionID") }
    let view = PetView(frame: NSRect(origin: .zero, size: petSize), life: PetLife(defaults: prefs), companionDefaults: prefs)
    switch ProcessInfo.processInfo.environment["CAT_STATE"] {
    case "sleep": view.nap()
    case "play": view.play()
    case "feed": view.feed()
    case "pet": view.pat()
    default: break
    }
    view.rates = (2_480_000, 83_200)
    if ProcessInfo.processInfo.environment["NETPET_CATCH"] == "1" { view.reelIn(); view.animate(0.5, reduced: false) }
    let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
    view.cacheDisplay(in: view.bounds, to: bitmap)
    try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
    prefs.removePersistentDomain(forName: suite)
    exit(0)
}
app.setActivationPolicy(.accessory)
// Retain pet progress and display choices when upgrading from the first public release.
let preferences = UserDefaults.standard
if !preferences.bool(forKey: "didMigrateFirstRelease") {
    let previous = preferences.persistentDomain(forName: "org.mili-desktop.cat") ?? [:]
    let keys = ["moonCat.life.v1", "petDisplay", "visitMinutes", "roamScalePercent", "freeRoam",
                "origin", "float", "cat.recentBodies", "cat.autonomousOpenings"]
    for key in keys where preferences.object(forKey: key) == nil {
        if let value = previous[key] { preferences.set(value, forKey: key) }
    }
    preferences.set(true, forKey: "didMigrateFirstRelease")
}
let delegate = AppDelegate()
app.delegate = delegate
app.run()
