import AppKit

final class CatDirector: NSObject {
    private let pet: PetView
    private let outings: Outings
    private let gateway = ModelGateway()
    private let chat = CatConversation()
    private var task: URLSessionDataTask?
    private var generation = 0
    private var observed = 0
    private var userLine: String?
    private var pending: [CatBeat] = []
    private var due = Date.distantFuture
    private var nextIdle = Date().addingTimeInterval(12)
    private var failures = 0
    private var history: [[String:String]] = []
    private var recent: [String] = []
    private var recentBodies:[String]
    private var openings:[String]
    private var firstBeat=false
    private var watchingGesture=false
    private var lastTouch = 0
    private var lastReplyAt = Date.distantPast
    private var touchNote = ""
    private var fromUser = false
    private var awake = true
    private let defaults: UserDefaults
    private weak var automaticItem:NSMenuItem?
    private var automatic: Bool
    private var firstReply = ""
    init(pet: PetView, outings: Outings, defaults: UserDefaults = .standard) {
        self.pet=pet; self.outings=outings; self.defaults=defaults
        recentBodies=Array((defaults.stringArray(forKey:"cat.recentBodies") ?? []).suffix(8))
        openings=Array((defaults.stringArray(forKey:"cat.autonomousOpenings") ?? []).suffix(4))
        automatic=false
        super.init()
        pet.life.usesDirector = automatic
        outings.onToyContact = { [weak self] note in self?.touchNote = note }
        chat.onMessage = { [weak self] text in self?.ask(text) }
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.screensDidSleepNotification,NSWorkspace.sessionDidResignActiveNotification] {
            center.addObserver(self,selector:#selector(pause),name:name,object:nil)
        }
        for name in [NSWorkspace.screensDidWakeNotification,NSWorkspace.sessionDidBecomeActiveNotification] {
            center.addObserver(self,selector:#selector(resume),name:name,object:nil)
        }
    }
    func addMenu(_ menu:NSMenu) {
        menu.addItem(withTitle:"AI 设置…",action:#selector(configure),keyEquivalent:"").target=self
        menu.addItem(withTitle:"和杨铁柱说话…",action:#selector(openChat),keyEquivalent:"").target=self
        let item=menu.addItem(withTitle:"AI 自主陪伴",action:#selector(toggle(_:)),keyEquivalent:"")
        item.target=self; item.state=automatic ? .on : .off
        automaticItem=item
    }
    @objc private func configure() {
        let choice=editModelSettings(gateway.settings)
        switch choice {
        case .cancel: return
        case .save(let settings): gateway.settings=settings
        case .disconnect: gateway.settings=nil
        }
        cancel()
        history.removeAll()
        automatic=false
        automaticItem?.state = .off
        pet.life.usesDirector=false
        chat.setStatus(gateway.settings == nil ? "已断开模型服务" : "已设置模型，可以发消息了")
    }
    @objc private func openChat() {
        if gateway.settings==nil {configure()}
        if gateway.settings != nil {chat.show()}
    }
    @objc private func toggle(_ item:NSMenuItem) {
        if gateway.settings==nil {configure()}
        guard gateway.settings != nil else {return}
        automatic.toggle()
        item.state=automatic ? .on : .off
        pet.life.usesDirector=automatic
        if !fromUser { cancel() }
        nextIdle=Date().addingTimeInterval(10)
        chat.setStatus(automatic ? "自主陪伴已开启" : "自主陪伴已关闭，仍可发消息")
    }
    @objc private func pause() { awake=false; cancel(); chat.setStatus("已暂停，唤醒后可继续聊天") }
    @objc private func resume() { awake=true; nextIdle=Date().addingTimeInterval(45) }
    private func cancel() {
        if watchingGesture { finishGesture() }
        generation += 1
        task?.cancel(); task=nil
        pending.removeAll()
        chat.setBusy(false)
        pet.life.directedUntil=0
        outings.paceFactor=1
        userLine=nil; fromUser=false
    }
    func ask(_ line:String?) {
        if let line=line, line.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty { return }
        cancel()
        userLine=line
        fromUser=line != nil
        observed=pet.life.interactions
        let mine=generation
        if fromUser { chat.setBusy(true); chat.setStatus("杨铁柱正在听你说…") }
        let life=pet.life
        if fromUser { outings.endToy() }
        var moves=CatMove.allCases.map(\.rawValue)
        if !outings.roamingEnabled { moves.removeAll { $0=="walk" || $0=="gesture" } }
        if life.fish>=99 {moves.removeAll{$0=="fish"}}
        if life.energy<10 { moves.removeAll{$0=="play"} }
        let state: [String:Any]=["activity":life.status,"energy":life.energy,"fullness":life.fullness,"fish":life.fish,
                                  "friendship":life.relationship,"hour":Calendar.current.component(.hour,from:Date())]
        let fresh=moves.filter{$0=="gesture" || !openings.suffix(2).contains($0)}
        let recentFirst=recentBodies.suffix(3).compactMap{$0.split(separator:"/").first.map(String.init)}
        let freshPoses=BodyPose.allCases.map(\.rawValue).filter{!recentFirst.contains($0)}
        var context: [String:Any]=["companion":pet.art.companion.title,"event":line == nil ? "自己决定接下来做什么" : "主人和你说话","state":state,"recentActions":recent,"recentBodies":recentBodies,"freshOpeningPoses":freshPoses,"freshStarters":fresh,"pointer":outings.pointerContext,"lastInteraction":touchNote,"toyMoment":outings.toyMoment,"allowed":moves]
        if let line=line {context["utterance"]=String(line.prefix(500)); context["recentConversation"]=history}
        do {
            task=try gateway.decide(context:context) { [weak self] result in
                guard let self=self, self.generation==mine else {return}
                self.task=nil
                guard self.observed==self.pet.life.interactions else {self.interrupted(); return}
                if !self.fromUser && self.outings.isVisiting {self.interrupted(); return}
                switch result {
                case .success(let scene):
                    self.failures=0; self.lastReplyAt=Date(); self.pet.life.usesDirector=self.automatic
                    self.pending=scene.steps
                    if !self.fromUser, let i=self.pending.firstIndex(where:{fresh.contains($0.action.rawValue)}) {
                        self.pending.removeFirst(i)
                    }
                    self.firstBeat=true
                    self.firstReply=""
                    self.nextIdle=Date().addingTimeInterval(min(150,max(60,scene.next ?? 90)))
                    self.chat.setBusy(false)
                    self.runNext()
                case .failure(let error): self.failed(error)
                }
            }
        } catch { failed(error) }
    }
    private func interrupted() {
        if fromUser {chat.setStatus("正在回应你的直接互动，上一段动作已收起。")}
        cancel()
        nextIdle=Date().addingTimeInterval(90)
    }
    private func failed(_ error:Error) {
        let line = userLine
        cancel()
        failures=min(4,failures+1)
        pet.life.usesDirector=false
        nextIdle=Date().addingTimeInterval(min(1800,90*pow(2,Double(failures))))
        let text = (error as? CatAIError)?.errorDescription ?? "暂时连不上模型服务，稍后可重试。"
        chat.setStatus(text)
        if let line=line {chat.restore(line); outings.sayBesideCat("模型服务暂时没接通，稍后再试。",seconds:5)}
    }
    private func finishGesture() {
        if let play=outings.gesture,play.reacted {
            touchNote="鼠标凑近，杨铁柱改成了 "+play.phrase.signature
            rememberBody(play.phrase)
        }
        outings.endGesture()
        watchingGesture=false
    }
    private func rememberBody(_ phrase:BodyPhrase) {
        recentBodies.append(phrase.signature)
        recentBodies=Array(recentBodies.suffix(8))
        defaults.set(recentBodies,forKey:"cat.recentBodies")
    }
    private func runNext() {
        if watchingGesture {finishGesture()}
        guard !pending.isEmpty else {cancel(); return}
        let step=pending.removeFirst()
        let now=pet.wallTime
        var duration=step.duration
        if pet.life.activity == .asleep && step.action != .nap {
            guard fromUser else {cancel(); return}
            pet.life.toggleSleep(now)
        }
        switch step.action {
        case .gesture:
            if outings.roamingEnabled, let body=BodyPhrase(step.body) {
                let reaction=BodyPhrase(step.onNear)
                // The animation clock completes the beat. Wall time only bounds a suspended or missing panel.
                duration=body.duration+(reaction?.duration ?? 0)+3
                outings.beginGesture(GesturePlayback(phrase:body,reaction:reaction,aim:step.aim))
                pet.life.perform(.improvising,seconds:duration,now:now)
                rememberBody(body)
                watchingGesture=true
            } else {pet.life.perform(.watching,seconds:duration,now:now)}
        case .paperball, .hidebox, .bubbles:
            if let toy=CatToy(rawValue:step.action.rawValue) {
                duration=max(12,duration)
                outings.startToy(toy,seconds:duration,pace:step.pace,mood:step.mood,manual:false)
            }
        case .walk: pet.life.perform(outings.roamingEnabled ? .idle : .sitting, seconds:duration, now:now)
        case .sit: pet.life.perform(.sitting,seconds:duration,now:now)
        case .watch: pet.life.perform(.watching,seconds:duration,now:now)
        case .groom: pet.life.perform(.grooming,seconds:duration,now:now)
        case .purr: pet.life.perform(.purring,seconds:duration,now:now)
        case .play:
            if pet.life.energy>=10 {pet.life.play(now); duration=6}
            else {pet.life.perform(.sitting,seconds:duration,now:now)}
        case .hunt: outings.performHunt(); duration=Pounce.duration+0.65
        case .fish:
            if pet.life.fish<99 { pet.reelIn() }; duration=3
        case .nap:
            pending.removeAll()
            if pet.life.activity != .asleep { pet.life.toggleSleep(now) }
        }
        observed=pet.life.interactions
        lastTouch=observed
        pet.aiMood=step.mood ?? "calm"
        pet.moodStart=ProcessInfo.processInfo.systemUptime
        pet.life.directedUntil=now+duration
        outings.paceFactor=step.pace=="slow" ? 0.62 : step.pace=="brisk" ? 1.32 : 1
        pet.life.say(step.line,now:now,seconds:min(9,duration))
        outings.sayBesideCat(step.line,seconds:min(9,duration))
        if fromUser {
            if !step.line.isEmpty { chat.append("杨铁柱",step.line); firstReply += step.line }
            chat.setStatus("杨铁柱"+pet.life.status)
            if pending.isEmpty, let line=userLine {
                history.append(["主人":line,"杨铁柱":firstReply,"动作":step.action.rawValue])
                history=Array(history.suffix(4))
            }
        }
        if firstBeat && !fromUser {
            openings.append(step.action.rawValue)
            openings=Array(openings.suffix(4))
            defaults.set(openings,forKey:"cat.autonomousOpenings")
        }
        firstBeat=false
        recent.append(step.action.rawValue)
        recent=Array(recent.suffix(7))
        due=Date().addingTimeInterval(duration)
        pet.needsDisplay=true
    }
    func tick() {
        if lastTouch != pet.life.interactions {
            lastTouch=pet.life.interactions
            touchNote="刚才主人与杨铁柱互动，杨铁柱"+pet.life.status
            if automatic && failures == 0 && task == nil && !fromUser {
                let earliest=max(Date().addingTimeInterval(12),lastReplyAt.addingTimeInterval(60))
                nextIdle=min(nextIdle,earliest)
            }
        }
        if task != nil || userLine != nil || !pending.isEmpty || pet.life.directedUntil > 0 {
            if pet.life.interactions != observed {interrupted(); return}
            let gestureEnded=watchingGesture && (outings.gesture?.finished ?? true)
            if task == nil && (gestureEnded || Date()>=due) {runNext()}
            return
        }
        guard automatic, awake, Date()>=nextIdle, pet.life.activity == .idle, !outings.isVisiting,
              [CGEventType.mouseMoved, .keyDown, .leftMouseDown, .scrollWheel].contains(where:{CGEventSource.secondsSinceLastEventType(.combinedSessionState,eventType:$0) < 300}) else {return}
        ask(nil)
    }
}
