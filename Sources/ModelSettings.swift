import AppKit

struct ModelSettings {
    let endpoint: URL
    let model: String
    let key: String

    init(address: String, model: String, key: String) throws {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parts = URLComponents(string: trimmed),
              let host = parts.host, !host.isEmpty, let url = parts.url,
              parts.user == nil, parts.password == nil,
              parts.query == nil, parts.fragment == nil,
              !parts.path.isEmpty, parts.path != "/" else { throw SettingsError.address }
        let local = ["127.0.0.1", "localhost", "::1", "[::1]"].contains(host.lowercased())
        guard parts.scheme?.lowercased() == "https" || (local && parts.scheme?.lowercased() == "http")
        else { throw SettingsError.transport }
        self.model = model.trimmingCharacters(in: .whitespacesAndNewlines)
        self.key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !self.model.isEmpty, self.model.count <= 256 else { throw SettingsError.model }
        guard self.key.rangeOfCharacter(from: .controlCharacters) == nil else { throw SettingsError.key }
        self.endpoint = url
    }
}

enum SettingsError: LocalizedError {
    case address, transport, model, key
    var errorDescription: String? {
        switch self {
        case .address: return "请输入完整的聊天接口地址，移除地址中的账号、密码、查询参数和片段。"
        case .transport: return "远程服务需要 HTTPS。本机服务可使用 HTTP 回环地址。"
        case .model: return "请输入服务支持的模型名称（最多 256 个字符）。"
        case .key: return "密钥只能占一行。"
        }
    }
}

enum SettingsChoice {
    case save(ModelSettings), disconnect, cancel
}

func editModelSettings(_ current: ModelSettings?) -> SettingsChoice {
    let dialog = NSAlert()
    dialog.messageText = "AI 设置"
    let note = "配置仅在本次运行有效。发送对话或开启自主陪伴时，杨铁柱会将互动上下文发给此服务。"
    dialog.informativeText = note
    dialog.addButton(withTitle: "使用此服务")
    dialog.addButton(withTitle: "取消")
    if current != nil { dialog.addButton(withTitle: "断开服务") }

    let address = NSTextField(string: current?.endpoint.absoluteString ?? "")
    address.placeholderString = "https://example.org/v1/chat/completions"
    let model = NSTextField(string: current?.model ?? "")
    model.placeholderString = "填写服务端的模型名称"
    let key = NSSecureTextField()
    key.placeholderString = current == nil ? "服务无需密钥时可留空" : "如需认证，请重新填写"
    let view = NSView(frame: NSRect(x: 0, y: 0, width: 376, height: 159))
    let fields: [(String,NSTextField)] = [("聊天接口",address),("模型",model),("API 密钥",key)]
    for (i, pair) in fields.enumerated() {
        let y = CGFloat(2-i)*54
        let label = NSTextField(labelWithString: pair.0)
        label.frame = NSRect(x: 0, y: y+28, width: 376, height: 19)
        view.addSubview(label)
        pair.1.frame = NSRect(x: 0, y: y, width: 376, height: 26)
        pair.1.setAccessibilityLabel(pair.0)
        view.addSubview(pair.1)
    }
    address.nextKeyView = model
    model.nextKeyView = key
    dialog.accessoryView = view
    dialog.window.initialFirstResponder = address
    NSApp.activate(ignoringOtherApps: true)
    while true {
        switch dialog.runModal() {
        case .alertFirstButtonReturn:
            do {
                return .save(try ModelSettings(address: address.stringValue, model: model.stringValue, key: key.stringValue))
            } catch {
                dialog.informativeText = error.localizedDescription
            }
        case .alertThirdButtonReturn: return .disconnect
        default: return .cancel
        }
    }
}
