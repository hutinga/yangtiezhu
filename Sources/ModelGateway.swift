import Foundation

enum CatMove: String, Codable, CaseIterable {
    case gesture, paperball, hidebox, bubbles, watch, walk, sit, groom, purr, play, hunt, fish, nap
}

private struct GestureSpec:Decodable {
    let body:[BodyStep]?
    let onNear:[BodyStep]?
    let aim:String?
}

struct CatBeat: Decodable {
    let action: CatMove
    let say: String
    let seconds: Double
    let pace: String?
    let mood: String?
    let body:[BodyStep]?
    let onNear:[BodyStep]?
    let aim:String?
    private enum CodingKeys:String,CodingKey {case action,say,seconds,pace,mood,gesture,body,onNear,aim}
    init(from decoder:Decoder) throws {
        let c=try decoder.container(keyedBy:CodingKeys.self)
        action=try c.decode(CatMove.self,forKey:.action)
        say=try c.decodeIfPresent(String.self,forKey:.say) ?? ""
        seconds=try c.decodeIfPresent(Double.self,forKey:.seconds) ?? 4
        pace=try c.decodeIfPresent(String.self,forKey:.pace)
        mood=try c.decodeIfPresent(String.self,forKey:.mood)
        let spec=try c.decodeIfPresent(GestureSpec.self,forKey:.gesture)
        body=try spec?.body ?? c.decodeIfPresent([BodyStep].self,forKey:.body)
        onNear=try spec?.onNear ?? c.decodeIfPresent([BodyStep].self,forKey:.onNear)
        aim=try spec?.aim ?? c.decodeIfPresent(String.self,forKey:.aim)
    }
    var duration: Double { min(30, max(action == .hunt ? 5.4 : 3, seconds)) }
    var line: String { String(say.split(whereSeparator: { $0.isNewline }).joined(separator: " ").prefix(52)) }
}

struct CatScene: Decodable {
    let steps: [CatBeat]
    let next: Double?
}

enum CatAIError: LocalizedError {
    case credentials, response, http(Int)
    var errorDescription: String? {
        switch self {
        case .credentials: return "请先在「AI 设置」里配置本次运行的模型服务。"
        case .response: return "杨铁柱没能把这次回复变成动作，请再试一次。"
        case .http(let status): return "模型服务返回 HTTP " + String(status) + "，可以稍后重试。"
        }
    }
}

final class ModelGateway: NSObject, URLSessionTaskDelegate {
    var settings: ModelSettings?
    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 35
        config.timeoutIntervalForResource = 45
        config.httpShouldSetCookies = false
        config.urlCache = nil
        config.urlCredentialStorage = nil
        return URLSession(configuration:config, delegate:self, delegateQueue:nil)
    }()
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }

    static let direction = """
    你是桌宠「杨铁柱」的动作导演，也是当前伙伴的第一人称声音。根据 companion 指定的物种选择动作与口吻。眼睛平稳、性格好奇又有分寸。根据主人原话、宠物状态、可用动作和最近互动，编排一段有回应、有停顿的演出。可以正经听话，也可以有自己的小心思。行动要符合请求。不要每次重复喵、撒娇、洗脸；安静陪伴就少说，用户要求不说话时 say 为空。用户问问题就用适合该物种的口吻回应。没人说话时，尝试符合当下心情的独处活动，有时只安静待着。不要声称能看到屏幕、读文件或已经办了桌宠以外的事。
    只输出 JSON 对象 {"steps":[{"action":"watch","say":"刚才那点光，你也看到了？","seconds":5,"pace":"slow","mood":"curious"}],"next":220}。steps 1 到 6 个，依次执行。action 限于本次提供的 allowed。walk 散步，watch 侧头观察，sit 安静坐好，groom 用爪洗脸，purr 呼噜，play 扑毛线球，hunt 扑萤火虫，fish 月牙湾钓鱼，nap 睡觉。paperball 是与主人来回传纸团，hidebox 是跳进纸箱躲猫猫（主人靠近时躲、敲箱时探头），bubbles 是戳随下载流量冒出的泡泡。三个玩具可选 12～30 秒。主人提到道具时选对应的动作。自主时可以发起游戏，也可以安静；留意最近的游戏与主人真的做过的互动，尽量换个玩法。nap 只放最后。seconds 为 3 到 30 的数值，pace 选 slow/normal/brisk。mood 选 curious（侧头观察）、shy（缩一缩）、proud（挺身）、sleepy（垂头慢眨）或 calm；动作和语气要配合。next 为下次自主决定前的秒数（60到150）。每段 say 可为空或一句自然中文，尽量在24字内。不要写舞台说明。
    gesture 让你自己设计身体动作。散步开启时，自主场景通常要有一段原创 gesture，也可以穿插玩具、安静照料。每次从近期没做过的身体组合起步，避免每次都用同一个姿态开场。recentBodies 为做过的身体序列，自主即兴时从 freshOpeningPoses 中选择起手姿态。根据 pointer（近、远、另一块屏幕）、精力和 toyMoment 选择。自主时大多用无声动作表达。recentActions、recentBodies 是历史，不是待复演的脚本。
    动作 action 为 gesture 的步骤格式为 {"action":"gesture","seconds":4,"say":"","gesture":{"aim":"space","body":[{"pose":"peer","time":1,"travel":0,"strength":0.5}],"onNear":[{"pose":"peek","time":1,"travel":0,"strength":0.7}]}}。请自行编写不同组合。gesture 需要 body 数组（2～8项），每项含 pose、time、travel、strength。pose 从 listen 凝神听、peek 抬头窥探、creep 低伏走、coil 屈腿、hop 跳起、tap 探爪、peer 回看、stride 迈步中挑选。time 是此姿态时长（0.35～4秒，跳跃0.4～0.95秒）；travel 是沿当前朝向前进的猫身长度，负数后退，行走范围 -2～2，跳跃 -1～1，静止姿态宜为0；strength 是0～1的幅度。aim 选 cursor、away、space、left、right。该段时长由各项 time 相加。可以用 onNear 数组设计一个意外分支，结构同 body，当主人将鼠标移到猫身边时从当前位置接演，自主时优先给出。不要用台词解释动作。每个 step 都需要 action、seconds、say（可为空）。gesture 只在 allowed 包含它时使用。自主时每次考虑 freshStarters 中的开场，自己确定有意图的连贯节奏；用户明确指定动作则照做。
    """
    func decide(context: [String:Any], completion: @escaping (Result<CatScene,Error>) -> Void) throws -> URLSessionDataTask {
        guard let settings=settings else {throw CatAIError.credentials}
        var req = URLRequest(url:settings.endpoint)
        req.httpMethod = "POST"
        if !settings.key.isEmpty {req.setValue("Bearer " + settings.key, forHTTPHeaderField:"Authorization")}
        req.setValue("application/json", forHTTPHeaderField:"Content-Type")
        let payload = try JSONSerialization.data(withJSONObject:context)
        let messages = [["role":"system","content":Self.direction],["role":"user","content":String(decoding:payload,as:UTF8.self)]]
        req.httpBody = try JSONSerialization.data(withJSONObject:[
            "model":settings.model,"messages":messages,"stream":false,"max_tokens":1800,
            "response_format":["type":"json_object"]])
        let task = session.dataTask(with:req) { data,response,error in
            let result = Result<CatScene,Error> {
                if let error = error { throw error }
                guard let http = response as? HTTPURLResponse else { throw CatAIError.response }
                guard (200..<300).contains(http.statusCode) else { throw CatAIError.http(http.statusCode) }
                guard let data = data, data.count < 150000,
                      let obj = (try? JSONSerialization.jsonObject(with:data)) as? [String:Any],
                      let choices = obj["choices"] as? [[String:Any]], let msg = choices.first?["message"] as? [String:Any],
                      let raw = msg["content"] as? String,
                      let scene = try? JSONDecoder().decode(CatScene.self,from:Data(raw.utf8)),
                      (1...6).contains(scene.steps.count),
                      scene.steps.allSatisfy({ beat in
                          beat.seconds.isFinite && (context["allowed"] as? [String])?.contains(beat.action.rawValue) == true &&
                          (beat.action != .gesture || BodyPhrase(beat.body) != nil)
                      }) else { throw CatAIError.response }
                return scene
            }
            DispatchQueue.main.async { completion(result) }
        }
        task.resume()
        return task
    }
}
