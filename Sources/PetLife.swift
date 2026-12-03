import Foundation

enum CatActivity { case improvising, paperball, hidebox, bubbles, idle, sitting, watching, hunting, grooming, playing, purring, eating, fishing, asleep }

private struct CatSave: Codable {
    var fullness = 56.0
    var energy = 78.0
    var bond = 0
    var fish = 2
    var updated: Double
    var sleepUntil = 0.0
}

final class PetLife {
    private let defaults: UserDefaults
    private let key = "moonCat.life.v1"
    private var stats: CatSave
    var usesDirector = false
    var directedUntil = 0.0
    private(set) var interactions = 0
    private var lastSaved: Double
    private var nextIdle: Double
    private var lastAction = -Double.infinity
    private var ends = 0.0
    private var idleTurns = 0
    private(set) var activity: CatActivity = .idle
    private(set) var words = "我叫杨铁柱，摸摸头？"
    private var wordsUntil: Double
    var fish: Int { stats.fish }
    var bond: Int { stats.bond }
    var fullness: Int { Int(stats.fullness.rounded()) }
    var energy: Int { Int(stats.energy.rounded()) }
    var relationship: String { bond >= 35 ? "形影不离" : bond >= 10 ? "老朋友" : "刚认识" }
    var status: String {
        switch activity {
        case .improvising: return "正即兴活动"
        case .paperball: return "正追着纸团跑"
        case .hidebox: return "正躲在纸箱里"
        case .bubbles: return "正忙着戳泡泡"
        case .sitting: return "正安静地陪着你"
        case .watching: return "正侧头张望"
        case .hunting: return "正盯着萤火虫"
        case .asleep: return "正蜷着打盹"
        case .eating: return "正嚼着小鱼"
        case .purring: return "在你手下呼噜"
        case .playing: return "正扑毛线球"
        case .fishing: return "正忙着收竿"
        case .grooming: return "正在洗脸"
        case .idle: return fullness < 32 ? "有点饿了" : "正陪你守着月牙湾"
        }
    }

    init(defaults: UserDefaults = .standard, now: Double = Date().timeIntervalSince1970) {
        self.defaults = defaults
        let saved = defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(CatSave.self, from: $0) }
        stats = saved ?? CatSave(updated: now)
        lastSaved = now
        nextIdle = now + 22
        wordsUntil = now + 8
        if saved != nil { words = "你回来啦。" }
        if stats.sleepUntil > now {
            activity = .asleep
            ends = stats.sleepUntil
            words = "呼……"
        }
        advance(to: now)
    }

    private func advance(to now: Double) {
        let elapsed = max(0, min(7200, now - stats.updated))
        let resting = max(0, min(elapsed, min(now, stats.sleepUntil) - (now - elapsed)))
        stats.fullness = max(0, stats.fullness - elapsed / 150)
        stats.energy = min(100, max(0, stats.energy + resting / 4 - (elapsed - resting) / 140))
        stats.updated = now
    }
    func save() {
        if let data = try? JSONEncoder().encode(stats) { defaults.set(data, forKey: key) }
        lastSaved = stats.updated
    }
    func say(_ text: String, now: Double, seconds: Double = 4) {
        words = text
        wordsUntil = now + seconds
    }
    private func start(_ state: CatActivity, for duration: Double, _ text: String, now: Double) {
        activity = state
        ends = now + duration
        nextIdle = ends + 32
        say(text, now: now)
    }
    func perform(_ state: CatActivity, seconds: Double, now: Double) {
        start(state, for:seconds, "", now:now)
    }
    func beginToy(_ toy:CatToy, seconds:Double, manual:Bool, now:Double) {
        if activity == .asleep { toggleSleep(now) }
        if manual { interactions += 1 }
        perform(toy.activity,seconds:seconds,now:now)
    }
    func tick(_ now: Double) {
        advance(to: now)
        if activity != .idle && now >= ends {
            activity = .idle
            stats.sleepUntil = 0
        }
        if now >= wordsUntil { words = "" }
        if !usesDirector && now >= directedUntil && activity == .idle && now >= nextIdle {
            idleTurns += 1
            if energy < 32 || idleTurns.isMultiple(of: 4) {
                sleep(now)
            } else if fullness < 32 && idleTurns % 3 == 1 {
                start(.idle, for: 4, "鱼篓里还有小鱼吗？", now: now)
            } else if idleTurns % 3 == 2 {
                start(.playing, for: 6, "谁把毛线滚过来啦？", now: now)
            } else {
                start(.grooming, for: 6, "洗洗脸，再陪你。", now: now)
            }
        }
        if now - lastSaved >= 60 { save() }
    }
    private func ready(_ now: Double) -> Bool {
        tick(now)
        guard now - lastAction >= 1.1 else { return false }
        interactions += 1
        lastAction = now
        if activity == .asleep {
            say("呼……轻点叫醒我。", now: now)
            return false
        }
        return true
    }
    func pet(_ now: Double) {
        if activity == .asleep { toggleSleep(now); return }
        guard ready(now) else { return }
        stats.bond = min(9999, bond + 1)
        start(.purring, for: 3, bond >= 10 ? "是你的手！再摸摸。" : "呼噜噜……", now: now)
        save()
    }
    func feed(_ now: Double) {
        guard ready(now) else { return }
        guard fish > 0 else { say("鱼篓空啦，一起钓吧。", now: now); return }
        guard fullness < 94 else { say("饱啦，给下顿留一条。", now: now); return }
        stats.fish -= 1
        stats.fullness = min(100, stats.fullness + 22)
        stats.bond = min(9999, bond + 2)
        start(.eating, for: 4, "啊呜，鱼尾也要吃。", now: now)
        save()
    }
    func hunt(_ now: Double) -> Bool {
        guard activity != .hunting, activity != .fishing, ready(now) else { return false }
        start(.hunting, for: Pounce.duration + 0.25, "嘘，那里有一点光。", now: now)
        return true
    }
    func finishHunt(_ now: Double) {
        guard activity == .hunting else { return }
        start(.idle, for:0, "刚才明明抓住了呀。", now:now)
    }
    func play(_ now: Double) {
        guard ready(now) else { return }
        guard energy >= 10 else { say("眼皮好重，想睡会儿。", now: now); return }
        stats.energy -= 8
        stats.fullness = max(0, stats.fullness - 3)
        stats.bond = min(9999, bond + 2)
        start(.playing, for: 6, "抓住你了，毛线球！", now: now)
        save()
    }
    @discardableResult func catchFish(_ now: Double) -> Bool {
        guard ready(now), activity != .fishing else { return false }
        guard fish < 99 else { say("鱼篓满啦，开饭吧。", now: now); return false }
        stats.fish += 1
        start(.fishing, for: 2, "钓到了！鱼篓里有" + String(fish) + "条。", now: now)
        save()
        return true
    }
    private func sleep(_ now: Double) {
        let duration = max(90, (100 - stats.energy) * 4)
        stats.sleepUntil = now + duration
        start(.asleep, for: duration, "我眯一会儿……", now: now)
        save()
    }
    func toggleSleep(_ now: Double) {
        interactions += 1
        advance(to: now)
        if activity == .asleep {
            stats.sleepUntil = 0
            start(.idle, for: 0, "嗯？我在呢。", now: now)
            save()
        } else { sleep(now) }
    }
}
