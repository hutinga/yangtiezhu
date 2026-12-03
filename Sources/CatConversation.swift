import AppKit

final class CatConversation: NSObject {
    private(set) var panel: NSPanel!
    private let history = NSTextView()
    private let entry = NSTextField()
    private let submit = NSButton(title:"发送",target:nil,action:nil)
    private let status = NSTextField(labelWithString:"")
    private var entries: [String] = []
    var onMessage: ((String)->Void)?
    private var pending = false
    override init() {
        super.init()
        let frame = NSRect(x:0,y:0,width:396,height:278)
        panel = NSPanel(contentRect:frame, styleMask:[.titled,.closable,.utilityWindow], backing:.buffered,defer:false)
        panel.title = "和杨铁柱说话"
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.collectionBehavior = [.moveToActiveSpace,.fullScreenAuxiliary]
        let content = panel.contentView!
        let scroll = NSScrollView(frame:NSRect(x:16,y:80,width:364,height:185))
        scroll.hasVerticalScroller = true
        scroll.borderType = .noBorder
        history.frame = NSRect(x:0,y:0,width:344,height:185)
        history.isEditable = false
        history.isSelectable = true
        history.isVerticallyResizable = true
        history.textContainer?.widthTracksTextView = true
        history.autoresizingMask = [.width]
        history.font = .systemFont(ofSize:14)
        history.textContainerInset = NSSize(width:8,height:6)
        scroll.documentView = history
        content.addSubview(scroll)
        entry.frame = NSRect(x:16,y:39,width:296,height:28)
        entry.placeholderString = "先洗洗脸，再坐下来陪我"
        entry.setAccessibilityLabel("给杨铁柱的话")
        entry.target = self
        entry.action = #selector(send)
        content.addSubview(entry)
        submit.frame = NSRect(x:317,y:36,width:67,height:33)
        submit.bezelStyle = .rounded
        submit.target = self
        submit.action = #selector(send)
        content.addSubview(submit)
        status.frame = NSRect(x:18,y:12,width:362,height:18)
        status.font = .systemFont(ofSize:11)
        status.textColor = .secondaryLabelColor
        content.addSubview(status)
        setStatus("右键杨铁柱，选择「AI 设置」连接模型服务")
    }
    func show() {
        if !panel.isVisible, let screen = NSScreen.screens.first(where:{$0.frame.contains(NSEvent.mouseLocation)}) {
            panel.setFrameOrigin(NSPoint(x:screen.visibleFrame.midX-panel.frame.width/2,y:screen.visibleFrame.midY-panel.frame.height/2))
        }
        NSApp.activate(ignoringOtherApps:true)
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(entry)
    }
    @objc private func send() {
        let text = entry.stringValue.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !pending, !text.isEmpty else { return }
        guard text.count <= 500 else { setStatus("请把这句话缩短到 500 字以内。"); return }
        append("你",text)
        entry.stringValue = ""
        onMessage?(text)
    }
    func append(_ who:String,_ text:String) {
        guard !text.isEmpty else { return }
        entries.append(who+"　"+text)
        entries = Array(entries.suffix(24))
        history.string = entries.joined(separator:"\n\n")
        history.scrollToEndOfDocument(nil)
    }
    func restore(_ text:String) { if entry.stringValue.isEmpty {entry.stringValue=text} }
    func setBusy(_ value:Bool) { pending=value; submit.isEnabled = !value }
    func setStatus(_ text:String) { status.stringValue=text; status.toolTip=text }
}
