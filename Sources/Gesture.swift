import AppKit

enum BodyPose:String, Codable, CaseIterable {
    case listen, peek, creep, coil, hop, tap, peer, stride
}

struct BodyStep:Codable {
    let pose:BodyPose
    let time:Double
    let travel:Double?
    let strength:Double?

    var seconds:Double {
        let maximum = pose == .hop ? 0.95 : 4
        return min(maximum,max(pose == .hop ? 0.4 : 0.35,time))
    }
    var intensity:Double { min(1,max(0.05,strength ?? 0.55)) }
    var distance:Double {
        let limit:Double
        switch pose {
        case .stride,.creep: limit=min(2,seconds*(pose == .stride ? 1.7 : 0.65))
        case .hop: limit=1.15
        default: limit=0.12
        }
        return min(limit,max(-limit,travel ?? 0))
    }
}

struct GestureFrame {
    var pose:Int?
    var distance=0.0
    var height=0.0
    var compression=0.0
    var tilt=0.0
    var articulation=0
}

struct BodyPhrase {
    let steps:[BodyStep]
    var duration:Double { steps.reduce(0){$0+$1.seconds} }
    var signature:String { steps.map{$0.pose.rawValue}.joined(separator:"/") }
    init?(_ raw:[BodyStep]?) {
        guard let raw=raw,(1...8).contains(raw.count),
              raw.allSatisfy({$0.time.isFinite && ($0.travel ?? 0).isFinite && ($0.strength ?? 0).isFinite}) else {return nil}
        steps=raw
    }
    func frame(at elapsed:Double,reduced:Bool) -> GestureFrame {
        var t=max(0,elapsed), travel=0.0
        for (i,step) in steps.enumerated() {
            if t>step.seconds && i+1<steps.count {
                t-=step.seconds
                travel+=step.distance
                continue
            }
            let u=unit(t/step.seconds), pulse=sin(Double.pi*u), power=step.intensity
            var f=GestureFrame()
            f.articulation=Int((4*pulse*power).rounded())
            f.distance=travel+step.distance*ease(u)
            switch step.pose {
            case .stride,.creep:
                f.pose=abs(step.distance)<0.02 ? 2 : nil
                f.compression=step.pose == .creep ? 0.11*power*pulse : 0
            case .listen: f.pose=0; f.tilt = -5*power*pulse
            case .peek: f.pose=1; f.tilt=7*power*pulse
            case .coil: f.pose=3; f.compression=0.14*power*pulse
            case .tap: f.pose=6; f.tilt=5*power*pulse
            case .peer: f.pose=7; f.tilt = -7*power*pulse
            case .hop:
                let flight=unit((u-0.23)/0.53)
                f.pose=u<0.23 ? 3 : u<0.76 ? 4 : 5
                f.distance=travel+step.distance*ease(flight)
                f.height=4*flight*(1-flight)*(0.13+0.53*power)
                f.compression=u<0.23 ? 0.09*sin(.pi*u/0.23) : 0.09*sin(.pi*unit((u-0.76)/0.24))
            }
            if reduced {f.tilt=0; f.height*=0.12; f.distance*=0.35; f.compression*=0.25}
            return f
        }
        return GestureFrame()
    }
}

final class GesturePlayback {
    private(set) var phrase:BodyPhrase
    private let reaction:BodyPhrase?
    let aim:String?
    private(set) var reacted=false
    private(set) var finished=false
    private var anchor:NSPoint?
    private var sign=1.0
    private var elapsed=0.0
    private var previouslyNear:Bool?
    private var wantsReaction=false
    init(phrase:BodyPhrase,reaction:BodyPhrase?,aim:String?) {
        self.phrase=phrase; self.reaction=reaction; self.aim=aim
    }
    func reposition() {anchor=nil; previouslyNear=nil; wantsReaction=false}
    func advance(dt:Double, origin:NSPoint, limits:NSRect, size:NSSize, pointer:NSPoint?, reduced:Bool)
        -> (GestureFrame,NSPoint,Bool) {
        let near=pointer.map{hypot($0.x-origin.x-size.width/2,$0.y-origin.y-size.height/2)<size.width*0.88} ?? false
        if previouslyNear == false && near {wantsReaction=true}
        previouslyNear=near
        if let reaction=reaction, !reacted && wantsReaction && phrase.frame(at:elapsed,reduced:reduced).height<0.015 {
            reacted=true; phrase=reaction; elapsed=0; anchor=origin
        }
        if anchor==nil {
            anchor=origin
            let space=limits.maxX-origin.x >= origin.x-limits.minX ? 1.0 : -1.0
            let toward=pointer.map{$0.x>=origin.x+size.width/2 ? 1.0 : -1.0}
            switch aim {
            case "left": sign = -1
            case "right": sign=1
            case "cursor": sign=toward ?? space
            case "away": sign=toward.map{ -$0 } ?? space
            default: sign=space
            }
        }
        elapsed+=max(0,min(dt,0.15))
        let f=phrase.frame(at:elapsed,reduced:reduced)
        let start=anchor ?? origin
        let p=NSPoint(x:min(limits.maxX,max(limits.minX,start.x+sign*f.distance*size.width)),
                      y:min(limits.maxY,max(limits.minY,start.y+f.height*size.height)))
        finished=elapsed>=phrase.duration
        return (f,p,sign>0)
    }
}
