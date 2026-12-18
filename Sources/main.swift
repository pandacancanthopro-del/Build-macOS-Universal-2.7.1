import AppKit
import WebKit
import AVFoundation
import Speech
import UniformTypeIdentifiers

// Offline licensing: Ed25519 signature checked locally; private signing key is NOT shipped in the app.
import CryptoKit
import IOKit

struct OfflineLicense {
    static let publicKeyBase64 = "6WEwHCajzhXH1epBKREzkLLHJChKZzfAqrh3hUIaCzU="
    static let bundleID = "vn.vitinhtrinhnuisap.youtubemultiscreen"
    static var machineCode: String {
        // IOKit defines the default port as 0 on both macOS 11 and macOS 12+.
        // Avoid the macOS 12-only kIOMainPortDefault symbol, without changing the UUID or hash.
        let service = IOServiceGetMatchingService(0, IOServiceMatching("IOPlatformExpertDevice"))
        defer { if service != 0 { IOObjectRelease(service) } }
        guard service != 0,
              let value = IORegistryEntryCreateCFProperty(service, "IOPlatformUUID" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? String else { return "UNKNOWN" }
        let digest = SHA256.hash(data: Data(value.utf8))
        return digest.prefix(12).map { String(format:"%02X", $0) }.joined()
    }
    static var path: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("YouTubeMultiScreenPro", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("license.key")
    }
    static func valid(_ key: String) -> Bool {
        let parts = key.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ".")
        guard parts.count == 2,
              let payload = Data(base64Encoded: String(parts[0])),
              let signature = Data(base64Encoded: String(parts[1])),
              let publicBytes = Data(base64Encoded: publicKeyBase64),
              let pub = try? Curve25519.Signing.PublicKey(rawRepresentation: publicBytes),
              pub.isValidSignature(signature, for: payload),
              let obj = try? JSONSerialization.jsonObject(with: payload) as? [String: String],
              obj["product"] == bundleID,
              obj["machine"] == machineCode else { return false }
        return true
    }
    static func ensureActivated() -> Bool {
        if let existing = try? String(contentsOf: path, encoding: .utf8), valid(existing) { return true }
        while true {
            let alert = NSAlert()
            alert.messageText = "Kích hoạt YouTube MultiScreen Pro"
            alert.informativeText = "Mã máy: \(machineCode)\nGửi mã máy này cho tác giả để nhận KEY offline. KEY chỉ dùng trên máy này."
            alert.alertStyle = .informational
            let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 400, height: 26))
            field.placeholderString = "Dán KEY kích hoạt"
            alert.accessoryView = field
            alert.addButton(withTitle: "KÍCH HOẠT")
            alert.addButton(withTitle: "SAO CHÉP MÃ MÁY")
            alert.addButton(withTitle: "THOÁT")
            let choice = alert.runModal()
            if choice == .alertSecondButtonReturn {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(machineCode, forType: .string)
                continue
            }
            if choice != .alertFirstButtonReturn { return false }
            let input = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if valid(input) {
                do { try input.write(to: path, atomically: true, encoding: .utf8); return true }
                catch { NSAlert(error: error).runModal() }
            } else {
                let error = NSAlert()
                error.messageText = "KEY không hợp lệ hoặc không đúng mã máy"
                error.informativeText = "Vui lòng kiểm tra KEY và mã máy đã gửi cho tác giả."
                error.runModal()
            }
        }
    }
}


struct Song: Codable { var title: String; var url: String }

final class TVWindow: NSWindow, WKNavigationDelegate, WKScriptMessageHandler {
    let web = WKWebView(frame: .zero, configuration: {
        let c = WKWebViewConfiguration()
        c.defaultWebpagePreferences.allowsContentJavaScript = true
        c.userContentController.add(WeakMessageHandler(), name: "player")
        return c
    }())
    var avPlayer: AVPlayer?
    var avView: NSView?
    var onEnded: (() -> Void)?
    var onPlaybackError: ((Int) -> Void)?
    var onProgress: ((Double, Double) -> Void)?
    var captionsEnabled = false
    private var currentId: String?
    private var volume: Double = 0.7
    private var observer: NSObjectProtocol?
    init(screen: NSScreen) {
        super.init(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        backgroundColor = .black; level = .normal; collectionBehavior = [.fullScreenAuxiliary]
        setFrame(screen.frame, display: true); contentView = NSView(frame: screen.frame)
        web.frame = contentView!.bounds; web.autoresizingMask = [.width, .height]
        contentView?.addSubview(web); web.navigationDelegate = self
        web.configuration.userContentController.removeScriptMessageHandler(forName: "player")
        web.configuration.userContentController.add(self, name: "player")
        web.loadHTMLString("<html><body style='background:#05080e;color:white;display:grid;place-items:center;height:100vh;font:32px sans-serif'>ĐANG CHỜ VIDEO</body></html>", baseURL: URL(string:"https://example.com"))
        makeKeyAndOrderFront(nil)
    }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if let v = message.body as? String {
            if v == "ended" { onEnded?() }
            else if v.hasPrefix("error:"), let code = Int(v.dropFirst(6)) { onPlaybackError?(code) }
            else if v.hasPrefix("progress:") {
                let values = v.dropFirst(9).split(separator: ",")
                if values.count == 2, let t = Double(values[0]), let d = Double(values[1]) { onProgress?(t,d) }
            }
        }
    }
    func play(_ url: String) {
        if let id = videoId(url) {
            currentId = id; avPlayer?.pause(); avView?.removeFromSuperview(); avView = nil; web.isHidden = false
            let html = """
            <!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"></head>
            <body style="margin:0;background:black;overflow:hidden"><div id="p"></div>
            <script src="https://www.youtube.com/iframe_api"></script><script>
            var player; function onYouTubeIframeAPIReady(){player=new YT.Player('p',{width:'100%',height:'100%',videoId:'\(id)',playerVars:{autoplay:1,playsinline:1,rel:0,cc_load_policy:\(captionsEnabled ? 1 : 0),origin:'https://example.com'},events:{onReady:e=>{e.target.playVideo();e.target.setVolume(\(Int(volume*100)));if(!\(captionsEnabled ? "true" : "false")){try{e.target.unloadModule('captions');e.target.setOption('captions','track',{})}catch(x){}};},onApiChange:e=>{if(!\(captionsEnabled ? "true" : "false")){try{e.target.unloadModule('captions');e.target.setOption('captions','track',{})}catch(x){}}},onError:e=>{window.webkit.messageHandlers.player.postMessage('error:'+e.data)},onStateChange:e=>{if(e.data===0)window.webkit.messageHandlers.player.postMessage('ended')}}});}
            setInterval(()=>{if(player && typeof player.getCurrentTime==='function'){
              try{window.webkit.messageHandlers.player.postMessage('progress:'+player.getCurrentTime()+','+player.getDuration())}catch(e){}
            }},750);
            function captions(on){if(!player)return;try{if(on){player.loadModule('captions')}else{player.unloadModule('captions')}}catch(e){}}
            function jump(t){if(player)player.seekTo(t,true)}
            function cmd(c){if(!player)return; if(c==='pause')player.pauseVideo(); if(c==='play')player.playVideo(); if(c==='stop')player.stopVideo();}
            function vol(v){if(player)player.setVolume(v);}
            function seek(s){if(player)player.seekTo(Math.max(0,player.getCurrentTime()+s),true);}
            </script><style>html,body,#p,iframe{width:100%;height:100%;margin:0}</style></body></html>
            """
            web.loadHTMLString(html, baseURL: URL(string:"https://example.com"))
        } else if let local = URL(string: url), local.isFileURL {
            currentId = nil; web.isHidden = true
            avPlayer?.pause(); avView?.removeFromSuperview()
            let player = AVPlayer(url: local); player.volume = Float(volume); avPlayer = player
            let layer = AVPlayerLayer(player: player); layer.videoGravity = .resizeAspect
            let view = PlayerSurface(layer: layer); view.frame = contentView!.bounds; view.autoresizingMask = [.width,.height]
            contentView?.addSubview(view); avView = view
            if let old = observer { NotificationCenter.default.removeObserver(old) }
            observer = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: player.currentItem, queue: .main) { [weak self] _ in self?.onEnded?() }
            player.play()
        }
    }
    func command(_ command: String) {
        if avPlayer != nil && currentId == nil {
            switch command { case "play": avPlayer?.play(); case "pause": avPlayer?.pause(); case "stop": avPlayer?.pause(); avPlayer?.seek(to: .zero); default: break }
        } else { web.evaluateJavaScript("cmd('\(command)')", completionHandler: nil) }
    }
    func seek(_ seconds: Int) {
        if let p = avPlayer, currentId == nil { let now = CMTimeGetSeconds(p.currentTime()); p.seek(to: CMTime(seconds:max(0,now+Double(seconds)),preferredTimescale:600)) }
        else { web.evaluateJavaScript("seek(\(seconds))",completionHandler:nil) }
    }
    func setCaptions(_ enabled: Bool) {
        captionsEnabled = enabled
        if currentId != nil { web.evaluateJavaScript("captions(\(enabled ? "true" : "false"))", completionHandler:nil) }
    }
    func jump(to seconds: Double) {
        if let p = avPlayer, currentId == nil { p.seek(to: CMTime(seconds:seconds, preferredTimescale:600)) }
        else { web.evaluateJavaScript("jump(\(seconds))", completionHandler:nil) }
    }
    func setVolume(_ value: Double) { volume = value; avPlayer?.volume = Float(value); web.evaluateJavaScript("vol(\(Int(value*100)))",completionHandler:nil) }
    override func close() { avPlayer?.pause(); if let old = observer { NotificationCenter.default.removeObserver(old) }; super.close() }
}
final class PlayerSurface: NSView {
    init(layer: AVPlayerLayer) { super.init(frame:.zero); wantsLayer = true; self.layer = layer }
    required init?(coder: NSCoder) { fatalError() }
}
final class WeakMessageHandler: NSObject, WKScriptMessageHandler { func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {} }
func videoId(_ raw: String) -> String? {
    guard let url = URL(string: raw), let host = url.host?.lowercased() else { return nil }
    var id: String?
    if host == "youtu.be" { id = url.pathComponents.dropFirst().first }
    else if host == "youtube.com" || host == "www.youtube.com" || host == "m.youtube.com" || host == "music.youtube.com" {
        if url.path == "/watch" { id = URLComponents(url:url,resolvingAgainstBaseURL:false)?.queryItems?.first(where:{$0.name == "v"})?.value }
        else if url.path.hasPrefix("/shorts/") || url.path.hasPrefix("/embed/") { id = url.pathComponents.dropFirst(2).first }
    }
    guard let v = id, v.range(of:"^[A-Za-z0-9_-]{11}$",options:.regularExpression) != nil else { return nil }
    return v
}

final class MainController: NSObject, NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate, NSSplitViewDelegate {
    var speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "vi-VN"))
    var speechEngine = AVAudioEngine()
    var speechTapInstalled = false
    var speechRequest: SFSpeechAudioBufferRecognitionRequest?
    var speechTask: SFSpeechRecognitionTask?
    var speechButton: NSButton?
    var splitView: NSSplitView?
    var splitLocked = false
    var splitRestored = false
    var lockButton: NSButton?
    var window: NSWindow!
    var browser: WKWebView!
    var tv: TVWindow?
    var queue: [Song] = []
    var queueTable: NSTableView!
    var browserSoundEnabled = false
    var browserMuteTimer: Timer?
    var thumbnails: [String: NSImage] = [:]
    var requestedThumbnails = Set<String>()
    var screens: NSPopUpButton!
    var urlField: NSTextField!
    var status: NSTextField!
    var preview: NSTextField!
    var previewWeb: WKWebView!
    var previewHolder: NSView!
    var previewLayer: AVPlayerLayer?
    var progressSlider: NSSlider!
    var timeLabel: NSTextField!
    var captionsCheck: NSButton!
    var progressTimer: Timer?
    var progressTime: Double = 0
    var progressDuration: Double = 0
    var effectButtons: NSStackView!
    var effectSelector: NSPopUpButton!
    var customEffects: [String: String] = [:]
    var effectPlayer: AVAudioPlayer?
    var activeEffects: [AVAudioPlayer] = []
    var fadeTimer: Timer?
    var fadeTarget: Double = 0.7
    var ducked = false
    var originalVolume: Double = 0.7
    var queueSearch: NSSearchField!
    var filteredRows: [Int] = []
    var pendingSong: Song?
    var connectionTimer: Timer?
    var networkWasOffline = false
    var effectSlider: NSSlider!
    var musicSlider: NSSlider!
    var current: Song?
    var effectPaths: [String: String] = [:]
    var names = ["👏 Vỗ tay","😄 Tiếng cười","🎉 Reo hò","🎵 Mở màn","🔔 Chuyển tiết mục"]
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        guard OfflineLicense.ensureActivated() else { NSApp.terminate(nil); return }
        window = NSWindow(contentRect:NSRect(x:80,y:70,width:1320,height:830),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        window.title = "YouTube MultiScreen Pro macOS 2.7.1 — Universal Legacy"; window.minSize = NSSize(width:960,height:620)
        let root = NSView(); window.contentView = root
        let top = NSStackView(); top.orientation = .vertical; top.spacing = 6; top.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(top)
        NSLayoutConstraint.activate([top.topAnchor.constraint(equalTo:root.topAnchor,constant:10),top.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:10),top.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-10)])
        let r1 = NSStackView(); r1.spacing = 7; r1.alignment = .centerY; top.addArrangedSubview(r1)
        r1.addArrangedSubview(label("Màn hình xuất:")); screens = NSPopUpButton(); screens.addItems(withTitles:NSScreen.screens.enumerated().map { "Màn \($0.offset+1): \(Int($0.element.frame.width)) × \(Int($0.element.frame.height))" }); r1.addArrangedSubview(screens)
        button("ÂM THANH MAC: BẬT/TẮT",r1,#selector(toggleBrowserSound)); button("GIỚI THIỆU",r1,#selector(showAbout)); button("BẬT LED OUT",r1,#selector(openTV)); button("TẮT LED OUT",r1,#selector(closeTV)); button("PHÁT VIDEO ĐANG XEM",r1,#selector(sendCurrent)); button("CHỌN MP4",r1,#selector(pickMP4))
        let r2 = NSStackView(); r2.spacing = 7; r2.alignment = .centerY; top.addArrangedSubview(r2)
        urlField = NSTextField(); urlField.placeholderString = "Dán URL YouTube hoặc tìm trong trình duyệt bên dưới"; r2.addArrangedSubview(urlField); urlField.widthAnchor.constraint(greaterThanOrEqualToConstant:340).isActive = true
        let mic = NSButton(title:"🎙 TÌM BẰNG GIỌNG NÓI",target:self,action:#selector(toggleVoiceSearch))
        mic.bezelStyle = .rounded; mic.toolTip = "Nhấn để nói tên bài hát bằng tiếng Việt"; speechButton = mic; r2.addArrangedSubview(mic)
        button("🔎 TÌM YOUTUBE",r2,#selector(searchYouTube)); button("MỞ LINK",r2,#selector(openLink)); button("GỬI VIDEO",r2,#selector(sendLink)); button("+ DANH SÁCH CHỜ",r2,#selector(addLink)); button("LẤY LINK ĐANG XEM",r2,#selector(getCurrent))
        let r3 = NSStackView(); r3.spacing = 7; r3.alignment = .centerY; top.addArrangedSubview(r3)
        button("▶ PHÁT TV",r3,#selector(playTV)); button("⏸ TẠM DỪNG",r3,#selector(pauseTV)); button("■ DỪNG",r3,#selector(stopTV)); button("-10 GIÂY",r3,#selector(back10)); button("+10 GIÂY",r3,#selector(forward10))
        r3.addArrangedSubview(label("Âm lượng nhạc:")); musicSlider = NSSlider(value:70,minValue:0,maxValue:100,target:self,action:#selector(changeVolume)); musicSlider.widthAnchor.constraint(equalToConstant:115).isActive = true; r3.addArrangedSubview(musicSlider)
        button("TẮT TIẾNG",r3,#selector(mute)); button("BẬT TIẾNG",r3,#selector(unmute))
        button("FADE IN",r3,#selector(fadeIn)); button("FADE OUT",r3,#selector(fadeOut)); button("MC: GIẢM/PHỤC HỒI",r3,#selector(toggleDuck))
        let r4 = NSStackView(); r4.spacing = 6; r4.alignment = .centerY; top.addArrangedSubview(r4)
        r4.addArrangedSubview(label("HIỆU ỨNG SÂN KHẤU:"))
        effectButtons = NSStackView(); effectButtons.spacing = 4
        let effectsScroll=NSScrollView(); effectsScroll.hasHorizontalScroller=true; effectsScroll.hasVerticalScroller=false
        effectsScroll.documentView=effectButtons
        effectsScroll.widthAnchor.constraint(equalToConstant:460).isActive=true
        effectsScroll.heightAnchor.constraint(equalToConstant:43).isActive=true
        r4.addArrangedSubview(effectsScroll)
        button("+ THÊM ÂM THANH",r4,#selector(addEffect))
        button("DỪNG HIỆU ỨNG",r4,#selector(stopEffect))
        button("KIỂM TRA TRƯỚC SỰ KIỆN",r4,#selector(preflight))
        let r5 = NSStackView(); r5.spacing = 7; r5.alignment = .centerY; top.addArrangedSubview(r5)
        r5.addArrangedSubview(label("Chọn hiệu ứng:"))
        effectSelector = NSPopUpButton(); effectSelector.addItems(withTitles:names); r5.addArrangedSubview(effectSelector)
        button("▶ PHÁT HIỆU ỨNG ĐÃ CHỌN",r5,#selector(playSelectedEffect))
        button("XÓA HIỆU ỨNG THÊM",r5,#selector(removeEffect))
        r5.addArrangedSubview(label("Âm lượng hiệu ứng:"))
        effectSlider = NSSlider(value:70,minValue:0,maxValue:100,target:self,action:#selector(effectVolume)); effectSlider.widthAnchor.constraint(equalToConstant:140).isActive = true; r5.addArrangedSubview(effectSlider)
        captionsCheck = NSButton(checkboxWithTitle:"Hiện phụ đề trên TV (mặc định tắt)",target:self,action:#selector(toggleCaptions))
        captionsCheck.state = .off; r5.addArrangedSubview(captionsCheck)
        let r6 = NSStackView(); r6.spacing = 7; r6.alignment = .centerY; top.addArrangedSubview(r6)
        r6.addArrangedSubview(label("THỜI LƯỢNG TV:"))
        progressSlider = NSSlider(value:0,minValue:0,maxValue:1,target:self,action:#selector(scrubVideo))
        progressSlider.isContinuous = false
        progressSlider.widthAnchor.constraint(greaterThanOrEqualToConstant:400).isActive = true
        r6.addArrangedSubview(progressSlider)
        timeLabel = label("00:00 / 00:00"); r6.addArrangedSubview(timeLabel)
        restoreEffects()
        refreshEffectButtons()
        let split = NSSplitView(); split.isVertical = true; split.dividerStyle = .paneSplitter; split.translatesAutoresizingMaskIntoConstraints = false; root.addSubview(split)
        splitView = split; split.delegate = self
        let splitControls = NSStackView(); splitControls.spacing = 8; splitControls.translatesAutoresizingMaskIntoConstraints = false; root.addSubview(splitControls)
        let lock = NSButton(title:"🔓 GHIM VỊ TRÍ CHIA",target:self,action:#selector(toggleSplitLock)); lock.bezelStyle = .rounded; lockButton = lock; splitControls.addArrangedSubview(lock)
        let reset = NSButton(title:"CHIA MẶC ĐỊNH",target:self,action:#selector(resetSplit)); reset.bezelStyle = .rounded; splitControls.addArrangedSubview(reset)
        NSLayoutConstraint.activate([splitControls.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-12),splitControls.bottomAnchor.constraint(equalTo:root.bottomAnchor,constant:-5)])
        NSLayoutConstraint.activate([split.topAnchor.constraint(equalTo:top.bottomAnchor,constant:12),split.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:10),split.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-10),split.bottomAnchor.constraint(equalTo:root.bottomAnchor,constant:-34)])
        let config = WKWebViewConfiguration(); config.defaultWebpagePreferences.allowsContentJavaScript = true
        let muteScript = WKUserScript(source: """
            (function(){
              function enforce(){if(!window.__ytmsControllerAudio){document.querySelectorAll('video,audio').forEach(function(v){v.muted=true;});}}
              window.__ytmsControllerAudio=false;
              setInterval(enforce,800); enforce();
            })();
            """, injectionTime: .atDocumentEnd, forMainFrameOnly: false)
        config.userContentController.addUserScript(muteScript)
        browser = WKWebView(frame:.zero,configuration:config); browser.load(URLRequest(url:URL(string:"https://www.youtube.com")!)); split.addArrangedSubview(browser)
        let right = NSStackView(); right.orientation = .vertical; right.spacing = 8; right.edgeInsets = NSEdgeInsets(top:0,left:6,bottom:0,right:0)
        split.addArrangedSubview(right)
        right.addArrangedSubview(label("XEM TRƯỚC MÀN HÌNH TV (TRẠNG THÁI)"))
        previewHolder = NSView(); previewHolder.wantsLayer = true
        previewHolder.layer?.backgroundColor = NSColor.black.cgColor
        previewHolder.heightAnchor.constraint(equalToConstant:200).isActive = true
        right.addArrangedSubview(previewHolder)
        previewWeb = WKWebView(frame:.zero, configuration:WKWebViewConfiguration())
        previewWeb.translatesAutoresizingMaskIntoConstraints = false
        previewHolder.addSubview(previewWeb)
        NSLayoutConstraint.activate([
            previewWeb.leadingAnchor.constraint(equalTo:previewHolder.leadingAnchor),
            previewWeb.trailingAnchor.constraint(equalTo:previewHolder.trailingAnchor),
            previewWeb.topAnchor.constraint(equalTo:previewHolder.topAnchor),
            previewWeb.bottomAnchor.constraint(equalTo:previewHolder.bottomAnchor)
        ])
        previewWeb.loadHTMLString("<html><body style='background:#000;color:#ddd;display:grid;place-items:center;height:90vh;font:16px sans-serif'>CHƯA PHÁT VIDEO</body></html>",baseURL:nil)
        preview = label("CHƯA PHÁT VIDEO"); right.addArrangedSubview(preview)
        right.addArrangedSubview(label("DANH SÁCH CHỜ — KÉO LINK/FILE VÀO ĐÂY, KÉO BÀI ĐỂ ĐỔI THỨ TỰ"))
        queueSearch = NSSearchField(); queueSearch.placeholderString = "Tìm nhanh bài trong danh sách"; queueSearch.target = self; queueSearch.action = #selector(searchQueue); right.addArrangedSubview(queueSearch)
        let qr = NSStackView(); qr.spacing = 5; right.addArrangedSubview(qr)
        button("XEM TRƯỚC BÀI CHỌN",qr,#selector(stageSelected)); button("ĐƯA LÊN TV",qr,#selector(commitStaged)); button("LƯU DANH SÁCH",qr,#selector(saveQueue)); button("+ BÀI ĐANG XEM",qr,#selector(addCurrent)); button("+ FILE NHẠC/VIDEO",qr,#selector(addMediaToQueue)); button("▶ PHÁT",qr,#selector(playSelected)); button("▲ LÊN",qr,#selector(moveUp)); button("▼ XUỐNG",qr,#selector(moveDown)); button("XÓA",qr,#selector(removeSelected))
        queueTable = NSTableView(); let column = NSTableColumn(identifier:NSUserInterfaceItemIdentifier("song")); column.title="Bài hát"; column.width=350; queueTable.addTableColumn(column); queueTable.headerView = nil; queueTable.dataSource=self; queueTable.delegate=self; queueTable.rowHeight=58; queueTable.registerForDraggedTypes([.string, .fileURL, NSPasteboard.PasteboardType("vn.vitinhtrinhnuisap.queue.row")]); queueTable.setDraggingSourceOperationMask(.move, forLocal:true); queueTable.setDraggingSourceOperationMask(.copy, forLocal:false)
        let scroll = NSScrollView(); scroll.documentView=queueTable; scroll.hasVerticalScroller=true; scroll.heightAnchor.constraint(greaterThanOrEqualToConstant:200).isActive = true; right.addArrangedSubview(scroll)
        right.widthAnchor.constraint(greaterThanOrEqualToConstant:340).isActive = true
        // The split position is restored after the first layout pass.
        splitLocked = UserDefaults.standard.bool(forKey:"ytms.split.locked")
        lockButton?.title = splitLocked ? "🔒 BỎ GHIM VỊ TRÍ" : "🔓 GHIM VỊ TRÍ CHIA"
        DispatchQueue.main.async { [weak self] in self?.restoreSplitPosition() }
        status = label("Sẵn sàng • macOS Native • YouTube + MP4"); status.translatesAutoresizingMaskIntoConstraints = false; root.addSubview(status)
        NSLayoutConstraint.activate([status.bottomAnchor.constraint(equalTo:root.bottomAnchor,constant:-8),status.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:12)])
        let paths = ["applause","laughter","cheer","intro","transition"]
        for (i,p) in paths.enumerated() { effectPaths[names[i]] = Bundle.main.resourcePath.map { $0 + "/Effects/\(p).wav" } ?? "" }
        if NSScreen.screens.count > 1 { screens.selectItem(at:1) }
        restoreQueue(); refreshQueue()
        connectionTimer = Timer.scheduledTimer(timeInterval:15,target:self,selector:#selector(checkConnection),userInfo:nil,repeats:true)
        progressTimer = Timer.scheduledTimer(timeInterval:0.5,target:self,selector:#selector(updateLocalProgress),userInfo:nil,repeats:true)
        window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps:true)
    }
    // 2.7: Adjustable split divider, saved as a fraction of available width.
    func restoreSplitPosition() {
        guard let split = splitView, split.subviews.count == 2, split.bounds.width > 0 else { return }
        let saved = UserDefaults.standard.object(forKey:"ytms.split.ratio") as? Double ?? 0.43
        let width = split.bounds.width - split.dividerThickness
        split.setPosition(max(300, min(width - 340, width * CGFloat(max(0.25,min(0.75,saved))))), ofDividerAt:0)
        splitRestored = true
    }
    func splitView(_ splitView: NSSplitView, constrainSplitPosition proposedPosition: CGFloat, ofSubviewAt dividerIndex: Int) -> CGFloat {
        if splitLocked, let first = splitView.subviews.first { return first.frame.width }
        return proposedPosition
    }
    func splitView(_ splitView: NSSplitView, canCollapseSubview subview: NSView) -> Bool { false }
    func splitView(_ splitView: NSSplitView, constrainMinCoordinate proposedMinimumPosition: CGFloat, ofSubviewAt dividerIndex: Int) -> CGFloat { 300 }
    func splitView(_ splitView: NSSplitView, constrainMaxCoordinate proposedMaximumPosition: CGFloat, ofSubviewAt dividerIndex: Int) -> CGFloat { max(300,splitView.bounds.width - 340 - splitView.dividerThickness) }
    func splitView(_ splitView: NSSplitView, shouldAdjustSizeOfSubview view: NSView) -> Bool { !splitLocked }
    func splitViewDidResizeSubviews(_ notification: Notification) {
        guard splitRestored, let split = splitView, split.bounds.width > 0, let first = split.subviews.first else { return }
        UserDefaults.standard.set(Double(first.frame.width / split.bounds.width),forKey:"ytms.split.ratio")
    }
    @objc func toggleSplitLock() {
        splitLocked.toggle()
        UserDefaults.standard.set(splitLocked,forKey:"ytms.split.locked")
        lockButton?.title = splitLocked ? "🔒 BỎ GHIM VỊ TRÍ" : "🔓 GHIM VỊ TRÍ CHIA"
        show(splitLocked ? "Đã ghim tỷ lệ chia màn hình" : "Đã mở khóa thanh phân chia")
    }
    @objc func resetSplit() {
        UserDefaults.standard.set(0.43,forKey:"ytms.split.ratio")
        restoreSplitPosition()
    }
    // Speech permission and microphone permission are both required on macOS.
    @objc func toggleVoiceSearch() {
        if speechEngine.isRunning { stopVoiceSearch(); return }
        SFSpeechRecognizer.requestAuthorization { [weak self] authorization in
            guard authorization == .authorized else {
                DispatchQueue.main.async { self?.show("Cần cho phép Nhận dạng giọng nói trong Cài đặt hệ thống") }; return
            }
            AVCaptureDevice.requestAccess(for:.audio) { allowed in
                DispatchQueue.main.async {
                    guard allowed else { self?.show("Cần cấp quyền Micro cho ứng dụng"); return }
                    self?.startVoiceSearch()
                }
            }
        }
    }
    func startVoiceSearch() {
        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            show("Nhận dạng tiếng Việt chưa khả dụng; kiểm tra mạng và cài đặt macOS"); return
        }
        stopVoiceSearch()
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        speechRequest = request
        let input = speechEngine.inputNode
        let format = input.outputFormat(forBus:0)
        input.installTap(onBus:0,bufferSize:1024,format:format) { buffer,_ in request.append(buffer) }
        speechTapInstalled = true
        speechEngine.prepare()
        do { try speechEngine.start() } catch {
            input.removeTap(onBus:0); speechTapInstalled = false; speechRequest = nil
            show("Không thể mở micro: \(error.localizedDescription)"); return
        }
        speechButton?.title = "⏹ DỪNG MICRO"
        show("Đang nghe tên bài hát tiếng Việt…")
        speechTask = recognizer.recognitionTask(with:request) { [weak self] result,error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if let result = result {
                    self.urlField.stringValue = result.bestTranscription.formattedString
                    if result.isFinal { self.stopVoiceSearch(); self.show("Đã nhận dạng. Kiểm tra tên bài rồi tìm trên YouTube.") }
                }
                if let error = error { self.stopVoiceSearch(); self.show("Nhận dạng giọng nói: \(error.localizedDescription)") }
            }
        }
    }
    func stopVoiceSearch() {
        if speechEngine.isRunning { speechEngine.stop() }
        if speechTapInstalled { speechEngine.inputNode.removeTap(onBus:0); speechTapInstalled = false }
        speechRequest?.endAudio(); speechTask?.cancel()
        speechTask = nil; speechRequest = nil
        speechButton?.title = "🎙 TÌM BẰNG GIỌNG NÓI"
    }
    func label(_ text:String)->NSTextField { let x=NSTextField(labelWithString:text); x.font=NSFont.systemFont(ofSize:12); return x }
    func button(_ title:String,_ row:NSStackView,_ action:Selector) { let b=NSButton(title:title,target:self,action:action); b.bezelStyle = .rounded; row.addArrangedSubview(b) }
    func show(_ text:String) { status.stringValue=text }
    @objc func toggleBrowserSound() {
        browserSoundEnabled.toggle()
        browser.evaluateJavaScript("window.__ytmsControllerAudio=\(browserSoundEnabled ? "true" : "false");document.querySelectorAll('video,audio').forEach(function(v){v.muted=\(browserSoundEnabled ? "false" : "true")})",completionHandler:nil)
        show(browserSoundEnabled ? "Đã bật âm thanh video duyệt trên Mac" : "Đã tắt âm thanh video duyệt trên Mac; TV không bị ảnh hưởng")
    }
    @objc func showAbout() {
        let alert = NSAlert()
        alert.messageText = "YouTube MultiScreen Pro 2.7.1 Universal Legacy"
        alert.informativeText = "Phát triển: Vi Tính Trinh Núi Sập\nYouTube: Vi Tính Trinh Núi Sập\nFacebook: Vi Tính Trinh Núi Sập (chưa thiết lập liên kết)\nZalo: 0939 953988\nMục tiêu macOS 11 trở lên • Intel và Apple Silicon\nKEY offline theo mã máy"
        alert.addButton(withTitle: "Đóng")
        alert.runModal()
    }
    func loadThumbnail(for url: String) {
        guard let id=videoId(url), thumbnails[id] == nil, !requestedThumbnails.contains(id),
              let imageURL=URL(string:"https://i.ytimg.com/vi/\(id)/mqdefault.jpg") else { return }
        requestedThumbnails.insert(id)
        URLSession.shared.dataTask(with:imageURL) { [weak self] data,_,_ in
            guard let data=data, let img=NSImage(data:data) else { return }
            DispatchQueue.main.async { self?.thumbnails[id]=img; self?.queueTable?.reloadData() }
        }.resume()
    }
    func ensureTV() -> TVWindow? { if let t=tv { return t }; let idx = screens.indexOfSelectedItem; guard NSScreen.screens.indices.contains(idx) else { return nil }; let t=TVWindow(screen:NSScreen.screens[idx]); t.onEnded = { [weak self] in self?.nextSong() }
        t.onPlaybackError = { [weak self] code in self?.handlePlaybackError(code) }
        t.onProgress = { [weak self] elapsed,duration in self?.updateProgress(elapsed,duration) }
        t.setCaptions(captionsCheck.state == .on)
        tv=t; show("LED OUT: ĐANG MỞ"); return t }
    func handlePlaybackError(_ code: Int) {
        let msg: String
        switch code {
        case 101, 150: msg = "Chủ video không cho phép phát trên ứng dụng nhúng. Không thể bỏ giới hạn này."
        case 153: msg = "YouTube yêu cầu thông tin nhận dạng trình phát (HTTP Referer)."
        case 100: msg = "Video đã xóa, riêng tư hoặc không tồn tại."
        default: msg = "YouTube không phát được video (mã lỗi \(code))."
        }
        show(msg)
        let alert = NSAlert()
        alert.messageText = "Không thể phát video trên TV"
        alert.informativeText = msg + "\nBạn có thể mở trên YouTube để xem hoặc chọn video khác cho LED OUT."
        alert.addButton(withTitle: "MỞ TRÊN YOUTUBE")
        alert.addButton(withTitle: "ĐÓNG")
        if alert.runModal() == .alertFirstButtonReturn,
           let url = current?.url, let link = URL(string: url),
           link.scheme == "https", ["youtube.com","www.youtube.com","m.youtube.com","youtu.be"].contains(link.host ?? "") {
            NSWorkspace.shared.open(link)
        }
    }
    @objc func openTV() { _=ensureTV() }
    @objc func closeTV() {
        tv?.close(); tv=nil; preview.stringValue="CHƯA PHÁT VIDEO"
        previewWeb.loadHTMLString("<html><body style='background:black'></body></html>",baseURL:nil)
        previewLayer?.removeFromSuperlayer(); previewLayer=nil
        updateProgress(0,0); show("LED OUT: TẮT")
    }
    func play(_ song:Song) {
        guard let t=ensureTV() else { return }
        current=song; updateProgress(0,0)
        t.setCaptions(captionsCheck.state == .on)
        t.play(song.url); t.setVolume(musicSlider.doubleValue/100)
        updatePreview(song)
        preview.stringValue = "ĐANG PHÁT: \(song.title)"
        show("Đang phát: \(song.title)")
    }
    @objc func sendLink() { let u=urlField.stringValue.trimmingCharacters(in:.whitespacesAndNewlines); guard videoId(u) != nil || u.hasPrefix("file://") else { show("Liên kết không hợp lệ. Chỉ hỗ trợ YouTube hoặc MP4."); return }; play(Song(title:u,url:u)) }
    @objc func sendCurrent() { browser.evaluateJavaScript("location.href") { [weak self] value,_ in if let url=value as? String,videoId(url) != nil { self?.play(Song(title:url,url:url)) } else { self?.show("Hãy mở trang video YouTube cụ thể trước.") } } }
    @objc func searchYouTube() {
        let term = urlField.stringValue.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !term.isEmpty else { show("Hãy nhập hoặc nói tên bài hát trước khi tìm"); return }
        var components = URLComponents(string:"https://www.youtube.com/results")!
        components.queryItems = [URLQueryItem(name:"search_query",value:term)]
        if let url = components.url { browser.load(URLRequest(url:url)); show("Đang tìm trên YouTube: \(term)") }
    }
    @objc func openLink() { guard let u=URL(string:urlField.stringValue),u.scheme=="https",["youtube.com","www.youtube.com","youtu.be","m.youtube.com"].contains(u.host ?? "") else { show("Chỉ mở link YouTube HTTPS"); return }; browser.load(URLRequest(url:u)) }
    @objc func getCurrent() { browser.evaluateJavaScript("location.href") { [weak self] value,_ in if let v=value as? String { self?.urlField.stringValue=v } } }
    @objc func pickMP4() { let p=NSOpenPanel(); p.allowedContentTypes=[.mpeg4Movie, .quickTimeMovie, UTType(filenameExtension: "m4v")!]; if p.runModal() == .OK,let u=p.url { play(Song(title:u.lastPathComponent,url:u.absoluteString)) } }
    @objc func playTV() { tv?.command("play") }; @objc func pauseTV() { tv?.command("pause") }; @objc func stopTV() { tv?.command("stop") }
    @objc func back10() { tv?.seek(-10) }; @objc func forward10() { tv?.seek(10) }
    @objc func changeVolume() { fadeTimer?.invalidate(); tv?.setVolume(musicSlider.doubleValue/100) }; @objc func mute() { tv?.setVolume(0) }; @objc func unmute() { changeVolume() }
    @objc func addLink() { let u=urlField.stringValue; if videoId(u) != nil { queue.append(Song(title:u,url:u)); refreshQueue(); loadThumbnail(for:u) } else { show("Cần link video YouTube hợp lệ") } }
    @objc func addCurrent() { browser.evaluateJavaScript("location.href") { [weak self] value,_ in guard let s=self,let u=value as? String,videoId(u) != nil else { self?.show("Hãy mở video cụ thể"); return }; s.queue.append(Song(title:u,url:u)); s.refreshQueue(); s.loadThumbnail(for:u) } }
    @objc func playSelected() { if let i=selectedQueueIndex() { play(queue[i]) } }
    @objc func removeSelected() { if let i=selectedQueueIndex() { queue.remove(at:i); refreshQueue() } }
    @objc func moveUp() { guard let i=selectedQueueIndex(),i>0 else { return }; queue.swapAt(i,i-1); refreshQueue() }
    @objc func moveDown() { guard let i=selectedQueueIndex(),i<queue.count-1 else { return }; queue.swapAt(i,i+1); refreshQueue() }
    func nextSong() { if !queue.isEmpty { play(queue.removeFirst()); refreshQueue() } }
    func updatePreview(_ song:Song) {
        previewLayer?.removeFromSuperlayer(); previewLayer=nil
        if let id = videoId(song.url) {
            // Separate muted YouTube player: visual preview, not a pixel-perfect mirror.
            let html = """
            <html><head><meta name="viewport" content="width=device-width,initial-scale=1"></head>
            <body style="margin:0;background:#000;overflow:hidden"><div id="p"></div>
            <script src="https://www.youtube.com/iframe_api"></script><script>
            var p;function onYouTubeIframeAPIReady(){p=new YT.Player('p',{width:'100%',height:'100%',videoId:'\(id)',playerVars:{autoplay:1,mute:1,controls:0,playsinline:1,cc_load_policy:0,origin:'https://example.com'},events:{onReady:e=>{e.target.mute();e.target.playVideo();}}});}
            function sync(t){if(p && p.getCurrentTime){try{if(Math.abs(p.getCurrentTime()-t)>1.5)p.seekTo(t,true)}catch(e){}}}
            </script><style>html,body,#p,iframe{width:100%;height:100%;margin:0}</style></body></html>
            """
            previewWeb.isHidden=false
            previewWeb.loadHTMLString(html,baseURL:URL(string:"https://example.com"))
        } else if let player=tv?.avPlayer {
            previewWeb.isHidden=true
            let layer=AVPlayerLayer(player:player); layer.videoGravity = .resizeAspect
            previewHolder.wantsLayer=true; previewHolder.layer?.addSublayer(layer)
            layer.frame=previewHolder.bounds
            previewLayer=layer
        }
    }
    func updateProgress(_ elapsed:Double,_ duration:Double) {
        guard elapsed.isFinite, duration.isFinite else { return }
        progressTime=max(0,elapsed); progressDuration=max(0,duration)
        progressSlider.maxValue=max(1,progressDuration)
        progressSlider.doubleValue=min(progressTime,progressSlider.maxValue)
        timeLabel.stringValue="\(formatTime(progressTime)) / \(formatTime(progressDuration))"
    }
    func formatTime(_ seconds:Double)->String {
        let t=Int(max(0,seconds)); return String(format:"%02d:%02d",t/60,t%60)
    }
    @objc func updateLocalProgress() {
        if let player=tv?.avPlayer {
            let t=CMTimeGetSeconds(player.currentTime())
            let d=CMTimeGetSeconds(player.currentItem?.duration ?? .zero)
            updateProgress(t.isFinite ? t : 0,d.isFinite ? d : 0)
        } else if videoId(current?.url ?? "") != nil {
            previewWeb.evaluateJavaScript("typeof sync==='function' ? sync(\(progressTime)) : null",completionHandler:nil)
        }
        if let layer=previewLayer { layer.frame=previewHolder.bounds }
    }
    @objc func scrubVideo() { tv?.jump(to:progressSlider.doubleValue) }
    @objc func toggleCaptions() { tv?.setCaptions(captionsCheck.state == .on) }
    func restoreEffects() {
        customEffects=UserDefaults.standard.dictionary(forKey:"CustomStageEffects") as? [String:String] ?? [:]
        for (name,path) in customEffects where FileManager.default.fileExists(atPath:path) {
            if !names.contains(name) { names.append(name) }
            effectPaths[name]=path
        }
    }
    func refreshEffectButtons() {
        for view in effectButtons.arrangedSubviews { effectButtons.removeArrangedSubview(view); view.removeFromSuperview() }
        effectSelector.removeAllItems(); effectSelector.addItems(withTitles:names)
        for (i,name) in names.enumerated() {
            let b=NSButton(title:name,target:self,action:#selector(playEffect(_:)))
            b.tag=i; b.bezelStyle = .rounded
            effectButtons.addArrangedSubview(b)
        }
    }
    @objc func addEffect() {
        let panel=NSOpenPanel(); panel.allowedContentTypes=["mp3","wav","m4a","aiff","aac"].compactMap { UTType(filenameExtension:$0) }
        panel.allowsMultipleSelection=true
        if panel.runModal() == .OK {
            for url in panel.urls {
                let name="🔊 \(url.deletingPathExtension().lastPathComponent)"
                if !names.contains(name) { names.append(name) }
                effectPaths[name]=url.path; customEffects[name]=url.path
            }
            UserDefaults.standard.set(customEffects,forKey:"CustomStageEffects")
            refreshEffectButtons(); show("Đã thêm \(panel.urls.count) hiệu ứng")
        }
    }
    @objc func removeEffect() {
        let index=effectSelector.indexOfSelectedItem
        guard names.indices.contains(index) else { return }
        let name=names[index]
        guard customEffects[name] != nil else { show("Không xóa hiệu ứng mặc định"); return }
        customEffects.removeValue(forKey:name); effectPaths.removeValue(forKey:name)
        names.remove(at:index)
        UserDefaults.standard.set(customEffects,forKey:"CustomStageEffects")
        refreshEffectButtons(); show("Đã xóa hiệu ứng: \(name)")
    }
    @objc func playSelectedEffect() {
        let i=effectSelector.indexOfSelectedItem
        guard names.indices.contains(i) else { show("Hãy chọn hiệu ứng cần phát"); return }
        playEffectNamed(names[i])
    }
    func playEffectNamed(_ name:String) {
        guard let path=effectPaths[name], FileManager.default.fileExists(atPath:path) else { show("Không tìm thấy tệp hiệu ứng: \(name)"); return }
        do {
            activeEffects.removeAll(where: { !$0.isPlaying })
            let player=try AVAudioPlayer(contentsOf:URL(fileURLWithPath:path))
            player.volume=Float(effectSlider.doubleValue/100)
            player.prepareToPlay()
            if player.play() { activeEffects.append(player); show("Đang phát hiệu ứng: \(name)") }
            else { show("Không phát được hiệu ứng: \(name)") }
        } catch { show("Lỗi âm thanh: \(error.localizedDescription)") }
    }
    @objc func playEffect(_ sender:NSButton) { guard names.indices.contains(sender.tag) else { return }; playEffectNamed(names[sender.tag]) }
    @objc func stopEffect() { activeEffects.forEach { $0.stop() }; activeEffects.removeAll(); effectPlayer?.stop() }; @objc func effectVolume() { activeEffects.forEach { $0.volume=Float(effectSlider.doubleValue/100) } }
    @objc func addMediaToQueue() {
        let panel=NSOpenPanel()
        panel.allowedContentTypes=["mp3","m4a","aac","wav","aiff","mp4","mov","m4v"].compactMap { UTType(filenameExtension:$0) }
        panel.allowsMultipleSelection=true
        if panel.runModal() == .OK { addDroppedItems(panel.urls.map { $0.absoluteString }) }
    }
    func addDroppedItems(_ items:[String], at insertion:Int? = nil) {
        var position = min(max(insertion ?? queue.count,0),queue.count)
        var added=0
        for raw in items {
            let value=raw.trimmingCharacters(in:.whitespacesAndNewlines)
            if videoId(value) != nil {
                queue.insert(Song(title:value,url:value),at:position)
                loadThumbnail(for:value)
            } else if let url=URL(string:value), url.isFileURL,
                      ["mp3","m4a","aac","wav","aiff","mp4","mov","m4v"].contains(url.pathExtension.lowercased()) {
                queue.insert(Song(title:url.lastPathComponent,url:url.absoluteString),at:position)
            } else { continue }
            position += 1; added += 1
        }
        refreshQueue()
        show(added > 0 ? "Đã thêm \(added) bài vào danh sách" : "Chỉ nhận link video YouTube hoặc file nhạc/video hỗ trợ")
    }
    func tableView(_ tableView:NSTableView, pasteboardWriterForRow row:Int)->NSPasteboardWriting? {
        guard filteredRows.indices.contains(row) else { return nil }
        let item=NSPasteboardItem()
        item.setString(String(filteredRows[row]),forType:NSPasteboard.PasteboardType("vn.vitinhtrinhnuisap.queue.row"))
        return item
    }
    func tableView(_ tableView:NSTableView, validateDrop info:NSDraggingInfo, proposedRow row:Int, proposedDropOperation operation:NSTableView.DropOperation)->NSDragOperation {
        tableView.setDropRow(row,dropOperation:.above)
        let pb=info.draggingPasteboard
        if queueSearch.stringValue.isEmpty, info.draggingSource as? NSTableView === tableView,
           pb.string(forType:NSPasteboard.PasteboardType("vn.vitinhtrinhnuisap.queue.row")) != nil { return .move }
        if pb.canReadObject(forClasses:[NSURL.self,NSString.self],options:nil) { return .copy }
        return []
    }
    func tableView(_ tableView:NSTableView, acceptDrop info:NSDraggingInfo, row:Int, dropOperation:NSTableView.DropOperation)->Bool {
        let pb=info.draggingPasteboard
        if queueSearch.stringValue.isEmpty, info.draggingSource as? NSTableView === tableView,
           let text=pb.string(forType:NSPasteboard.PasteboardType("vn.vitinhtrinhnuisap.queue.row")),
           let old=Int(text), queue.indices.contains(old), queueSearch.stringValue.isEmpty {
            let item=queue.remove(at:old)
            let destination=min(max(row > old ? row-1 : row,0),queue.count)
            queue.insert(item,at:destination)
            refreshQueue()
            queueTable.selectRowIndexes(IndexSet(integer:destination),byExtendingSelection:false)
            show("Đã đổi vị trí bài hát")
            return true
        }
        let urls=(pb.readObjects(forClasses:[NSURL.self],options:nil) as? [URL] ?? []).filter { $0.isFileURL }
        if !urls.isEmpty { addDroppedItems(urls.map { $0.absoluteString },at:queueSearch.stringValue.isEmpty ? row : queue.count); return true }
        if let text=pb.string(forType:.string) {
            let links=text.components(separatedBy:.newlines).filter { !$0.trimmingCharacters(in:.whitespaces).isEmpty }
            addDroppedItems(links,at:queueSearch.stringValue.isEmpty ? row : queue.count)
            return true
        }
        return false
    }
    func numberOfRows(in tableView:NSTableView)->Int { filteredRows.count }
    func tableView(_ tableView:NSTableView,viewFor tableColumn:NSTableColumn?,row:Int)->NSView? {
        guard filteredRows.indices.contains(row) else { return nil }
        let song=queue[filteredRows[row]]
        let cell=NSView(frame:NSRect(x:0,y:0,width:350,height:56))
        let thumb=NSImageView(frame:NSRect(x:4,y:4,width:78,height:48))
        thumb.imageScaling = .scaleProportionallyUpOrDown
        thumb.wantsLayer = true
        thumb.layer?.cornerRadius = 5
        thumb.layer?.masksToBounds = true
        if let id=videoId(song.url) { thumb.image=thumbnails[id]; loadThumbnail(for:song.url) }
        else { thumb.image=NSWorkspace.shared.icon(forFile:URL(string:song.url)?.path ?? "") }
        cell.addSubview(thumb)
        let title=NSTextField(labelWithString:"\(filteredRows[row]+1). \(song.title)")
        title.frame=NSRect(x:90,y:9,width:255,height:37)
        title.maximumNumberOfLines=2
        title.lineBreakMode = .byTruncatingTail
        cell.addSubview(title)
        return cell
    }
    // 2.6: queue persistence and filtered view; never auto-play on restore.
    func selectedQueueIndex() -> Int? { let r=queueTable.selectedRow; return filteredRows.indices.contains(r) ? filteredRows[r] : nil }
    func refreshQueue() {
        let q=queueSearch?.stringValue.trimmingCharacters(in:.whitespacesAndNewlines).lowercased() ?? ""
        filteredRows=queue.indices.filter { q.isEmpty || queue[$0].title.lowercased().contains(q) || queue[$0].url.lowercased().contains(q) }
        queueTable?.reloadData()
        saveQueue()
    }
    @objc func searchQueue() { refreshQueue() }
    @objc func saveQueue() {
        if let data=try? JSONEncoder().encode(queue) { UserDefaults.standard.set(data,forKey:"YTMSPQueue26") }
    }
    func restoreQueue() {
        if let data=UserDefaults.standard.data(forKey:"YTMSPQueue26"),let songs=try? JSONDecoder().decode([Song].self,from:data) {
            queue=songs.filter { videoId($0.url) != nil || (URL(string:$0.url)?.isFileURL == true) }
            for song in queue { if videoId(song.url) != nil { loadThumbnail(for:song.url) } }
            show("Đã khôi phục \(queue.count) bài; không tự phát")
        }
    }
    @objc func stageSelected() {
        guard let i=selectedQueueIndex() else { show("Hãy chọn một bài trong danh sách"); return }
        pendingSong=queue[i]
        preview.stringValue="CHỜ ĐƯA LÊN TV: \(queue[i].title)"
        // Do not load the selected YouTube video into a second autoplaying player.
        // The active TV program remains unchanged until explicitly committed.
        if let id=videoId(queue[i].url),let url=URL(string:"https://img.youtube.com/vi/\(id)/hqdefault.jpg") {
            previewWeb.loadHTMLString("<html><body style='background:#000;color:white;font:18px sans-serif;text-align:center'><img style='max-width:95%;max-height:80vh' src='\(url.absoluteString)'><p>ĐÃ CHUẨN BỊ — CHƯA PHÁT LÊN TV</p></body></html>",baseURL:URL(string:"https://img.youtube.com"))
        } else {
            previewWeb.loadHTMLString("<html><body style='background:#000;color:white;text-align:center;font:18px sans-serif'>ĐÃ CHUẨN BỊ FILE — CHƯA PHÁT LÊN TV</body></html>",baseURL:nil)
        }
        previewWeb.isHidden=false
        show("Đã chuẩn bị; TV vẫn phát bài hiện tại")
    }
    @objc func commitStaged() {
        guard let song=pendingSong else { show("Chưa chọn bài xem trước"); return }
        pendingSong=nil; play(song)
    }
    func fade(to target:Double, duration:Double=2.5) {
        fadeTimer?.invalidate()
        let start=musicSlider.doubleValue/100.0
        let steps=25
        var tick=0
        fadeTimer=Timer.scheduledTimer(withTimeInterval:duration/Double(steps),repeats:true) { [weak self] timer in
            guard let self=self else { timer.invalidate(); return }
            tick += 1
            let value=max(0,min(1,start+(target-start)*Double(tick)/Double(steps)))
            self.musicSlider.doubleValue=value*100
            self.tv?.setVolume(value)
            if tick>=steps { timer.invalidate(); self.fadeTimer=nil }
        }
    }
    @objc func fadeOut() { fade(to:0) }
    @objc func fadeIn() { fade(to:0.7) }
    @objc func toggleDuck() {
        if !ducked { originalVolume=musicSlider.doubleValue/100; fade(to:min(0.15,originalVolume)); ducked=true; show("MC: đang giảm âm lượng nhạc") }
        else { fade(to:originalVolume); ducked=false; show("Đã khôi phục âm lượng trước khi MC nói") }
    }
    @objc func preflight() {
        let hasTV=NSScreen.screens.count>1
        let effects=effectPaths.filter { FileManager.default.fileExists(atPath:$0.value) }.count
        let missingFiles=queue.filter { song in
            guard let u=URL(string:song.url),u.isFileURL else { return false }
            return !FileManager.default.fileExists(atPath:u.path)
        }.count
        let report="Màn hình: \(NSScreen.screens.count) (\(hasTV ? "có màn hình phụ" : "chưa thấy màn hình phụ"))\nHiệu ứng có file: \(effects)/\(effectPaths.count)\nFile nhạc/video bị thiếu: \(missingFiles)\nDanh sách: \(queue.count) bài\n\nChú ý: chưa xác minh được âm thanh HDMI và kết nối YouTube bằng kiểm tra này. Hãy thử phát thực tế trước sự kiện."
        let alert=NSAlert(); alert.messageText="KIỂM TRA TRƯỚC SỰ KIỆN"; alert.informativeText=report; alert.addButton(withTitle:"ĐÓNG"); alert.runModal()
    }
    @objc func checkConnection() {
        // Passive connectivity indicator: do not change TV content or replay automatically.
        guard let url=URL(string:"https://www.youtube.com/generate_204") else { return }
        var request=URLRequest(url:url); request.timeoutInterval=5
        URLSession.shared.dataTask(with:request) { [weak self] _,response,error in
            let online=(error == nil && (response as? HTTPURLResponse).map { (200...399).contains($0.statusCode) } == true)
            DispatchQueue.main.async {
                guard let self=self else { return }
                if !online && !self.networkWasOffline { self.networkWasOffline=true; self.show("Mất kết nối YouTube; giữ nguyên danh sách và nội dung TV") }
                else if online && self.networkWasOffline { self.networkWasOffline=false; self.show("Mạng đã kết nối lại; sẵn sàng phát khi bạn chọn") }
            }
        }.resume()
    }
    func applicationWillTerminate(_ notification:Notification) { saveQueue(); progressTimer?.invalidate(); browserMuteTimer?.invalidate(); fadeTimer?.invalidate(); connectionTimer?.invalidate() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool { true }
}
let app=NSApplication.shared
let delegate=MainController()
app.delegate=delegate
app.run()
