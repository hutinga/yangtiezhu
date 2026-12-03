import AppKit

struct Companion: Decodable {
    let id: String
    let title: String
    static let all: [Companion] = {
        let url = Bundle.main.url(forResource: "companions", withExtension: "json")!
        return try! JSONDecoder().decode([Companion].self, from: Data(contentsOf: url))
    }()

    func image(_ name: String) throws -> NSImage {
        let folder = id == "bobtail" ? nil : "companions/" + id
        guard let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: folder),
              let image = NSImage(contentsOf: url) else { throw CocoaError(.fileReadCorruptFile) }
        return image
    }
}

struct CompanionArt {
    let companion: Companion
    let seated, blinking, eating, washing, playing, sleeping: NSImage
    let walkFrames: [NSImage]
    let huntPoses: [[NSImage]]

    init(_ companion: Companion) throws {
        self.companion = companion
        seated = try companion.image("seated")
        blinking = try companion.image("blinking")
        eating = try companion.image("snack")
        washing = try companion.image("wash")
        playing = try companion.image("yarn")
        sleeping = try companion.image("sleep")
        func poses(_ name: String, _ pose: Int, _ count: Int) throws -> [NSImage] {
            try (0..<count).map { sub in
                try companion.image(name + String(pose) + (sub == 0 ? "" : "-" + String(sub)))
            }
        }
        walkFrames = try (0..<8).flatMap { try poses("walk", $0, 3) }
        huntPoses = try (0..<8).map { try poses("hunt", $0, 5) }
    }
}

extension PetView {
    func addCompanions(to parent: NSMenu) {
        let menu = NSMenu()
        for companion in Companion.all {
            let item = menu.addItem(withTitle: companion.title, action: #selector(selectCompanion(_:)), keyEquivalent: "")
            item.representedObject = companion.id
            item.target = self
            let thumbnail = try? companion.image("seated")
            thumbnail?.size = NSSize(width: 37, height: 28)
            item.image = thumbnail
            item.state = art.companion.id == companion.id ? .on : .off
        }
        parent.addItem(withTitle: "更换宠物", action: nil, keyEquivalent: "").submenu = menu
    }

    @objc private func selectCompanion(_ item: NSMenuItem) {
        guard let id = item.representedObject as? String,
              let choice = Companion.all.first(where: { $0.id == id }) else { return }
        do {
            art = try CompanionArt(choice)
            companionDefaults.set(id, forKey: "companionID")
            for sibling in item.menu?.items ?? [] { sibling.state = sibling === item ? .on : .off }
            needsDisplay = true
        } catch {
            let alert = NSAlert()
            alert.messageText = "无法加载" + choice.title
            alert.informativeText = "请重新安装完整的杨铁柱安装包。"
            alert.runModal()
        }
    }
}
