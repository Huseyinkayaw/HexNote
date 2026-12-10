import AppKit

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate, NSTextViewDelegate, NSWindowDelegate, NSMenuDelegate, NSMenuItemValidation {
    var window: NSWindow!
    var textView: NSTextView!
    var scrollView: NSScrollView!
    var saveTimer: Timer?
    var statusItem: NSStatusItem!
    let defaults = UserDefaults.standard
    let store = NoteStore()
    let loginItem = LoginItem()
    var saveErrorShown = false
    static let showNotification = Notification.Name("local.hexnote.show")

    /// Pencere katman kilidi
    enum PinMode: String { case back, top, none }

    var pinMode: PinMode {
        // Varsayılan: arkada kilitli (masaüstü notu gibi)
        get { PinMode(rawValue: defaults.string(forKey: "pinMode") ?? "") ?? .back }
        set { defaults.set(newValue.rawValue, forKey: "pinMode"); applyFloating() }
    }

    func applicationDidFinishLaunching(_ note: Notification) {
        // Tek kopya: iki HexNote aynı dosyaya yazıp birbirinin notunu ezmesin
        let me = NSRunningApplication.current
        if let id = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: { $0.processIdentifier != me.processIdentifier }) {
            DistributedNotificationCenter.default().postNotificationName(Self.showNotification, object: nil, userInfo: nil, deliverImmediately: true)
            NSApp.terminate(nil)
            return
        }
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(showWindow),
                                                            name: Self.showNotification, object: nil)
        // Kapanma / oturum kapatma öncesi son kayıt
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(saveNowObjc),
                                                          name: NSWorkspace.willPowerOffNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(saveNowObjc),
                                                          name: NSWorkspace.willSleepNotification, object: nil)
        loginItem.refreshPathIfNeeded()
        NSApp.setActivationPolicy(.accessory)   // Dock'ta yok, sadece menü çubuğunda
        buildMainMenu()
        buildStatusItem()
        buildWindow()
        showWindow()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow(); return true
    }

    func applicationWillTerminate(_ note: Notification) { saveNow() }

    // MARK: Window

    func buildWindow() {
        let scroll = NSTextView.scrollableTextView()
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false

        textView = (scroll.documentView as! NSTextView)
        textView.isRichText = false
        textView.allowsUndo = true
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.font = NSFont.systemFont(ofSize: CGFloat(fontSize))
        textView.textContainerInset = NSSize(width: 14, height: 34)
        textView.string = store.load()
        textView.delegate = self

        scrollView = scroll
        makeLockButton()
        applyAppearance()
    }

    @objc func showWindow() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    @objc func toggleWindow() {
        // Menüdeki etiketle aynı mantık: görünüyorsa gizle, değilse göster
        if window.isVisible { saveNow(); window.orderOut(nil) } else { showWindow() }
    }

    func windowDidResignKey(_ note: Notification) { saveNow() }

    // MARK: Otomatik kayıt

    func textDidChange(_ note: Notification) {
        saveTimer?.invalidate()
        saveTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { [weak self] _ in self?.saveNow() }
    }

    @objc func saveNowObjc() { saveNow() }

    func saveNow() {
        saveTimer?.invalidate()
        saveTimer = nil
        guard let tv = textView else { return }
        if !store.save(tv.string) && !saveErrorShown {
            saveErrorShown = true
            let a = NSAlert()
            a.alertStyle = .warning
            a.messageText = "Not kaydedilemedi"
            a.informativeText = "Disk dolu olabilir veya klasöre yazılamıyor:\n\(store.file.path)\nYazdıkların pencerede duruyor; ⇧⌘C ile kopyalayıp güvenceye alabilirsin."
            a.runModal()
        }
    }

    // MARK: Yazı boyutu

    var fontSize: Int {
        get { let v = defaults.integer(forKey: "fontSize"); return v == 0 ? 14 : v }
        set { defaults.set(newValue, forKey: "fontSize"); textView?.font = NSFont.systemFont(ofSize: CGFloat(newValue)) }
    }
    @objc func biggerFont() { fontSize = min(fontSize + 1, 40) }
    @objc func smallerFont() { fontSize = max(fontSize - 1, 9) }

    // MARK: Görünüm (düz / cam)

    /// Pencere arka planı. Cam türleri macOS'un kendi malzemeleriyle çizilir.
    enum Appearance: String, CaseIterable {
        case solid, widget, clearWidget, glass, clearGlass, frosted
        var title: String {
            switch self {
            case .solid: return "Düz (varsayılan)"
            case .widget: return "Widget — masaüstü widget'ları gibi"
            case .clearWidget: return "Şeffaf Widget — pil widget'ı gibi"
            case .glass: return "Cam"
            case .clearGlass: return "Şeffaf Cam"
            case .frosted: return "Buzlu Cam — klasik bulanık"
            }
        }
    }

    var appearance: Appearance {
        get { Appearance(rawValue: defaults.string(forKey: "appearance") ?? "") ?? .solid }
        set { defaults.set(newValue.rawValue, forKey: "appearance"); applyAppearance() }
    }

    @objc func pickAppearance(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let a = Appearance(rawValue: raw) { appearance = a }
    }

    func appearanceMenuItems() -> [NSMenuItem] {
        Appearance.allCases.map { a in
            let i = NSMenuItem(title: a.title, action: #selector(pickAppearance(_:)), keyEquivalent: "")
            i.target = self
            i.representedObject = a.rawValue
            i.state = appearance == a ? .on : .off
            return i
        }
    }

    /// Cam ile pencere kenarı arasındaki şeffaf pay. Cam kenara yapışık olursa kenar parlaması kesilip
    /// siyah şerit gibi görünüyor (HexDock'taki "şimdi çalıyor" kutusunda da aynı çözüm).
    static let glassPad: CGFloat = 10
    static let glassRadius: CGFloat = 22

    /// Kenarları yuvarlak maske. Arkadaki masaüstünü bulanıklaştıran görünümler (NSVisualEffectView) katman
    /// kırpmasına uymaz, köşede kare çıkıntı kalır; Apple'ın önerdiği yol maskImage.
    static func roundedMask(_ r: CGFloat) -> NSImage {
        let side = 2 * r + 1
        let img = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: r, yRadius: r).fill()
            return true
        }
        img.capInsets = NSEdgeInsets(top: r, left: r, bottom: r, right: r)
        img.resizingMode = .stretch
        return img
    }

    /// Görünüme uygun pencereyi BAŞTAN kurar. Var olan bir klasik pencereyi sonradan çerçevesiz yapmak
    /// macOS'ta düzgün çalışmıyor (cam pencereden taşıp köşeler kesiliyordu); HexDock'taki gibi en baştan
    /// çerçevesiz pencere + kenarlardan boşluklu cam kullanılıyor.
    func applyAppearance() {
        guard let scroll = scrollView else { return }
        let old = window
        let wasVisible = old?.isVisible ?? true
        let oldFrame = old?.frame
        let glassy = appearance != .solid

        scroll.removeFromSuperview()
        lockButton.removeFromSuperview()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.drawsBackground = false
        // Yazı alanı kendi opak arka planını çizer; camda kapatılmazsa cam hiç görünmez.
        textView.drawsBackground = !glassy

        let w = NoteWindow(contentRect: NSRect(x: 40, y: 120, width: 440, height: 560),
                           styleMask: glassy ? [.borderless, .resizable, .miniaturizable]
                                             : [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                           backing: .buffered, defer: false)
        w.isReleasedWhenClosed = false
        w.minSize = NSSize(width: 200, height: 150)
        w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        if glassy {
            w.isOpaque = false
            w.backgroundColor = .clear
            w.hasShadow = false   // masaüstü widget'larında pencere gölgesi yok
            let p = Self.glassPad, r = Self.glassRadius
            let container = ResizeContainer(edge: p + 4)
            // Tüm cam görünümleri sabit malzeme: durum hep "aktif", tıklayınca/odak değişince görünüm DEĞİŞMEZ.
            // (Liquid Glass odak durumuna göre kendini farklı çizdiği için kullanılmıyor.)
            let v: NSVisualEffectView = appearance == .clearWidget ? WidgetGlass() : NSVisualEffectView()
            v.blendingMode = .behindWindow
            v.state = .active
            v.maskImage = Self.roundedMask(r)   // köşede kare çıkıntı kalmasın
            switch appearance {
            case .widget:
                // Masaüstü widget'larına en yakın: koyu HUD camı (koyulaştırır, rengi doygunlaştırır).
                v.material = .hudWindow
                v.appearance = NSAppearance(named: .vibrantDark)
                let edges = EdgeShade(radius: r)   // kenarlarda içe doğru yumuşak kararma
                v.addSubview(edges)
                pin(edges, to: v, inset: 0)
            case .clearWidget:
                // macOS 27 şeffaf widget'ı (Piller): tam bulanıklık + renk doygunluğu, gri örtü yok;
                // üstte koyuluk. Duvar kâğıdından sayısal ölçüm (Piller widget'ı): bulanıklık 6, doygunluk 2,3 (ayar 2,6), koyuluk %69 → göze göre %64. Bkz. WidgetGlass.
                v.material = .hudWindow
                v.appearance = NSAppearance(named: .vibrantDark)
            case .glass:
                v.material = .sidebar             // açık/koyu temaya uyan kenar çubuğu camı
            case .clearGlass:
                v.material = .fullScreenUI        // daha ince cam; arkası daha çok görünür
                v.alphaValue = 0.88               // çok hafif bulanıklık
            default:
                v.material = .popover             // buzlu cam: en okunaklı
            }
            let surface: NSView = v
            // Çok ince, dikkat çekmeyen kenar çizgisi: yalnızca kenarı belli eder.
            let rim: (CGFloat, CGFloat) = (0.5, 0.09)
            let clearWidget = appearance == .clearWidget

            // HexDock'taki gibi: cam şeffaf bir kabın içinde, dört kenardan sabit boşlukla.
            // Cam, camın kendi yuvarlak şekliyle kırpılır: içteki kenar parlaması kalır, dışarı taşan gölge
            // (pencere öne gelince koyulaşan) çizilmez — widget'larda olduğu gibi.
            let clip = NSView()
            clip.wantsLayer = true
            clip.layer?.cornerRadius = r
            clip.layer?.cornerCurve = .continuous
            clip.layer?.masksToBounds = true
            // Şeffaf widget: kenarda 1 pt koyu çizgi (widget'taki gibi); diğerlerinde ince açık çizgi.
            clip.layer?.borderWidth = clearWidget ? 1 : rim.0
            clip.layer?.borderColor = (clearWidget ? NSColor.black.withAlphaComponent(0.45)
                                                   : NSColor.white.withAlphaComponent(rim.1)).cgColor
            container.addSubview(clip)
            pin(clip, to: container, inset: p)
            clip.addSubview(surface)
            pin(surface, to: clip, inset: 0)
            if appearance == .clearGlass || clearWidget {
                // Hafif koyuluk (yazının altında).
                let dim = NSView()
                dim.wantsLayer = true
                dim.layer?.backgroundColor = NSColor.black.withAlphaComponent(clearWidget ? 0.64 : 0.15).cgColor
                clip.addSubview(dim)
                pin(dim, to: clip, inset: 0)
            }
            if clearWidget {
                // Üst kenarda ince ışık parlaması (widget'ın üst kenarı gibi), aşağı doğru hızla söner.
                let shine = TopShine()
                clip.addSubview(shine)
                pin(shine, to: clip, inset: 0)
            }
            // Yazı camın İÇİNDE değil üstünde: camın saydamlığı yazıyı soldurmasın.
            clip.addSubview(scroll)
            pin(scroll, to: clip, inset: 0)

            // Üst şerit: pencereyi buradan tutup taşırsın; kilit butonu sağında.
            let bar = DragBar()
            bar.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(bar)
            lockButton.translatesAutoresizingMaskIntoConstraints = false
            bar.addSubview(lockButton)
            NSLayoutConstraint.activate([
                bar.leadingAnchor.constraint(equalTo: clip.leadingAnchor),
                bar.trailingAnchor.constraint(equalTo: clip.trailingAnchor),
                bar.topAnchor.constraint(equalTo: clip.topAnchor),
                bar.heightAnchor.constraint(equalToConstant: 30),
                lockButton.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -10),
                lockButton.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
                lockButton.widthAnchor.constraint(equalToConstant: 26),
                lockButton.heightAnchor.constraint(equalToConstant: 22),
            ])
            w.contentView = container
        } else {
            // Klasik macOS penceresi (eski görünüm).
            w.title = "HexNote"
            w.titlebarAppearsTransparent = true
            let container = NSView()
            container.addSubview(scroll)
            pin(scroll, to: container, inset: 0)
            w.contentView = container
            lockButton.translatesAutoresizingMaskIntoConstraints = true
            lockButton.frame = NSRect(x: 0, y: 0, width: 30, height: 22)
            let holder = NSView(frame: NSRect(x: 0, y: 0, width: 38, height: 22))
            holder.addSubview(lockButton)
            let acc = NSTitlebarAccessoryViewController()
            acc.view = holder
            acc.layoutAttribute = .trailing
            w.addTitlebarAccessoryViewController(acc)
        }

        // Konum/boyut: eski pencereden devral; ilk açılışta kaydedilmiş olanı kullan.
        old?.setFrameAutosaveName("")
        if let f = oldFrame { w.setFrame(f, display: false) }
        w.setFrameAutosaveName("HexNoteMainWindow")
        w.delegate = self
        window = w
        applyFloating()
        if wasVisible { w.makeKeyAndOrderFront(nil) }
        w.makeFirstResponder(textView)
        old?.delegate = nil
        old?.orderOut(nil)
        old?.close()
    }

    func pin(_ v: NSView, to parent: NSView, inset: CGFloat) {
        v.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            v.leadingAnchor.constraint(equalTo: parent.leadingAnchor, constant: inset),
            v.trailingAnchor.constraint(equalTo: parent.trailingAnchor, constant: -inset),
            v.topAnchor.constraint(equalTo: parent.topAnchor, constant: inset),
            v.bottomAnchor.constraint(equalTo: parent.bottomAnchor, constant: -inset),
        ])
    }

    // MARK: Ayar eylemleri

    @objc func pinBack() { pinMode = pinMode == .back ? .none : .back }
    @objc func pinTop()  { pinMode = pinMode == .top ? .none : .top }
    @objc func pinNone() { pinMode = .none }

    // MARK: Katman kilidi (başlık çubuğundaki kilit düğmesi)

    var lockButton: NSButton!

    func makeLockButton() {
        lockButton = NSButton(frame: NSRect(x: 0, y: 0, width: 30, height: 22))
        lockButton.bezelStyle = .accessoryBarAction
        lockButton.isBordered = false
        lockButton.imagePosition = .imageOnly
        lockButton.target = self
        lockButton.action = #selector(showLockMenu)
    }

    func lockMenuItems() -> [NSMenuItem] {
        let items: [(String, Selector, PinMode, String)] = [
            ("Arkada Kilitle (masaüstünde dursun)", #selector(pinBack), .back, "b"),
            ("Üstte Kilitle (her zaman önde)", #selector(pinTop), .top, "t"),
            ("Kilit Yok (normal pencere)", #selector(pinNone), .none, ""),
        ]
        return items.map { title, sel, mode, key in
            let i = NSMenuItem(title: title, action: sel, keyEquivalent: key)
            i.keyEquivalentModifierMask = [.command, .shift]
            i.target = self
            i.state = pinMode == mode ? .on : .off
            return i
        }
    }

    @objc func showLockMenu() {
        let m = NSMenu()
        lockMenuItems().forEach { m.addItem($0) }
        m.popUp(positioning: nil, at: NSPoint(x: 0, y: lockButton.bounds.height + 4), in: lockButton)
    }

    func applyFloating() {
        guard let w = window else { return }
        w.hidesOnDeactivate = false   // başka uygulamaya geçince gizlenmesin
        switch pinMode {
        case .back:
            // Duvar kâğıdı ve masaüstü simgelerinin hemen üstü: her uygulama önüne geçer,
            // ama not hep orada durur; tıklayıp yazabilirsin. "Masaüstünü göster"de de yerinde kalır.
            w.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
            w.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        case .top:
            w.level = .floating
            w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        case .none:
            w.level = .normal
            w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        }
        guard let b = lockButton else { return }
        let (sym, tint, tip): (String, NSColor, String) = {
            switch pinMode {
            case .back: return ("lock.fill", .controlAccentColor, "Arkada kilitli — masaüstünde duruyor. Değiştirmek için tıkla.")
            case .top:  return ("pin.fill", .systemOrange, "Üstte kilitli — her zaman önde. Değiştirmek için tıkla.")
            case .none: return ("lock.open", .secondaryLabelColor, "Kilit yok — normal pencere. Değiştirmek için tıkla.")
            }
        }()
        b.image = NSImage(systemSymbolName: sym, accessibilityDescription: tip)
        b.contentTintColor = tint
        b.toolTip = tip
    }

    @objc func toggleLogin() {
        if !loginItem.set(!loginItem.isEnabled) {
            let a = NSAlert(); a.messageText = "Girişte başlat ayarı değiştirilemedi"; a.runModal()
        }
    }

    @objc func copyAll() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(textView.string, forType: .string)
    }

    @objc func clearAll() {
        showWindow()
        let a = NSAlert()
        a.messageText = "Tüm not silinsin mi?"
        a.informativeText = "Geri almak için ⌘Z kullanabilirsin."
        a.addButton(withTitle: "Temizle")
        a.addButton(withTitle: "Vazgeç")
        if a.runModal() == .alertFirstButtonReturn {
            textView.selectAll(nil)
            textView.insertText("", replacementRange: textView.selectedRange())
            saveNow()
        }
    }

    @objc func revealNotesFile() { saveNow(); NSWorkspace.shared.activateFileViewerSelecting([store.file]) }

    // MARK: Menü çubuğu simgesi (üstte)

    func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let b = statusItem.button {
            b.image = NSImage(systemSymbolName: "note.text", accessibilityDescription: "HexNote")
            b.image?.isTemplate = true
        }
        let m = NSMenu()
        m.delegate = self
        statusItem.menu = m
    }

    // Menü her açıldığında güncel tik durumlarıyla yeniden kurulur
    func menuNeedsUpdate(_ m: NSMenu) {
        m.removeAllItems()
        func add(_ title: String, _ sel: Selector, _ key: String = "", on: Bool? = nil) {
            let i = m.addItem(withTitle: title, action: sel, keyEquivalent: key)
            i.target = self
            if let on { i.state = on ? .on : .off }
        }
        let visible = window.isVisible
        add(visible ? "Notu Gizle" : "Notu Göster", #selector(toggleWindow))
        add("Tüm Notu Kopyala", #selector(copyAll))
        m.addItem(.separator())

        let header = m.addItem(withTitle: "Ayarlar", action: nil, keyEquivalent: "")
        header.isEnabled = false
        add("Girişte Başlat", #selector(toggleLogin), on: loginItem.isEnabled)
        lockMenuItems().forEach { $0.keyEquivalent = ""; m.addItem($0) }
        add("Yazıyı Büyüt", #selector(biggerFont))
        add("Yazıyı Küçült", #selector(smallerFont))
        let look = m.addItem(withTitle: "Görünüm", action: nil, keyEquivalent: "")
        let lookMenu = NSMenu()
        appearanceMenuItems().forEach { lookMenu.addItem($0) }
        look.submenu = lookMenu
        m.addItem(.separator())
        add("Not Dosyasını Finder'da Göster", #selector(revealNotesFile))
        add("Notu Temizle…", #selector(clearAll))
        m.addItem(.separator())
        let q = m.addItem(withTitle: "HexNote'tan Çık", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        q.target = NSApp
    }

    // MARK: Uygulama menüsü (kısayollar için)

    func buildMainMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem(); main.addItem(appItem)
        let appMenu = NSMenu()
        let login = appMenu.addItem(withTitle: "Girişte Başlat", action: #selector(toggleLogin), keyEquivalent: ""); login.target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "HexNote'u Gizle", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "HexNote'tan Çık", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        let editItem = NSMenuItem(); main.addItem(editItem)
        let edit = NSMenu(title: "Düzen")
        edit.addItem(withTitle: "Geri Al", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = edit.addItem(withTitle: "Yinele", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(.separator())
        edit.addItem(withTitle: "Kes", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Kopyala", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Yapıştır", action: #selector(NSTextView.pasteAsPlainText(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Tümünü Seç", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        edit.addItem(.separator())
        let ca = edit.addItem(withTitle: "Tüm Notu Kopyala", action: #selector(copyAll), keyEquivalent: "c")
        ca.keyEquivalentModifierMask = [.command, .shift]; ca.target = self
        let clear = edit.addItem(withTitle: "Notu Temizle…", action: #selector(clearAll), keyEquivalent: ""); clear.target = self
        edit.addItem(.separator())
        let find = edit.addItem(withTitle: "Bul…", action: #selector(NSTextView.performFindPanelAction(_:)), keyEquivalent: "f")
        find.tag = Int(NSFindPanelAction.showFindPanel.rawValue)
        editItem.submenu = edit

        let viewItem = NSMenuItem(); main.addItem(viewItem)
        let view = NSMenu(title: "Görünüm")
        let big = view.addItem(withTitle: "Yazıyı Büyüt", action: #selector(biggerFont), keyEquivalent: "+"); big.target = self
        let small = view.addItem(withTitle: "Yazıyı Küçült", action: #selector(smallerFont), keyEquivalent: "-"); small.target = self
        view.addItem(.separator())
        appearanceMenuItems().forEach { view.addItem($0) }
        view.addItem(.separator())
        lockMenuItems().forEach { view.addItem($0) }
        viewItem.submenu = view

        let winItem = NSMenuItem(); main.addItem(winItem)
        let win = NSMenu(title: "Pencere")
        win.addItem(withTitle: "Kapat", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        win.addItem(withTitle: "Küçült", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        let show = win.addItem(withTitle: "Notu Göster", action: #selector(showWindow), keyEquivalent: "1"); show.target = self
        winItem.submenu = win
        NSApp.windowsMenu = win

        NSApp.mainMenu = main
    }

    // Menüdeki tik işaretleri
    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(toggleLogin): item.state = loginItem.isEnabled ? .on : .off
        case #selector(pinBack): item.state = pinMode == .back ? .on : .off
        case #selector(pinTop): item.state = pinMode == .top ? .on : .off
        case #selector(pinNone): item.state = pinMode == .none ? .on : .off
        case #selector(pickAppearance(_:)): item.state = (item.representedObject as? String) == appearance.rawValue ? .on : .off
        default: break
        }
        return true
    }
}

/// Çerçevesiz (cam) görünümde de klavye odağı alabilen pencere.
final class NoteWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    /// Çerçevesiz pencerede kapatma düğmesi yok; ⌘W yine de notu kaydedip pencereyi gizlesin.
    override func performClose(_ sender: Any?) {
        if styleMask.contains(.titled) { super.performClose(sender); return }
        (NSApp.delegate as? AppDelegate)?.saveNow()
        orderOut(sender)
    }
}

/// Kenarlarda içe doğru yumuşak kararma (widget'lardaki gibi). Tıklamaları engellemez.
final class EdgeShade: NSView {
    let radius: CGFloat
    private let shape = CAShapeLayer()
    init(radius: CGFloat) {
        self.radius = radius
        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = true
        layer?.cornerRadius = radius
        layer?.cornerCurve = .continuous
        shape.fillRule = .evenOdd
        shape.fillColor = NSColor.black.cgColor
        shape.shadowColor = NSColor.black.cgColor
        shape.shadowOpacity = 0.6
        shape.shadowRadius = 9
        shape.shadowOffset = .zero
        layer?.addSublayer(shape)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layout() {
        super.layout()
        // Görünümün dışındaki halka dolu; gölgesi içeri düşer → kenarlarda kararma. Halka kırpıldığı için görünmez.
        let path = CGMutablePath()
        path.addRect(bounds.insetBy(dx: -60, dy: -60))
        path.addRoundedRect(in: bounds, cornerWidth: radius, cornerHeight: radius)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        shape.frame = bounds
        shape.path = path
        CATransaction.commit()
    }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// Çerçevesiz (cam) pencereyi kenar ve köşelerinden boyutlandırır.
/// Kenardaki şeffaf pay tıklamayı alsın diye gözle görülmeyecek kadar az opaktır (tamamen saydam pikseller
/// tıklamayı masaüstüne geçirir, o yüzden boyutlandırma hiç başlamıyordu).
final class ResizeContainer: NSView {
    let edge: CGFloat
    private var dragEdges: (l: Bool, r: Bool, b: Bool, t: Bool) = (false, false, false, false)
    private var startMouse = NSPoint.zero
    private var startFrame = NSRect.zero

    init(edge: CGFloat) {
        self.edge = edge
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.withAlphaComponent(0.003).cgColor
    }
    required init?(coder: NSCoder) { fatalError() }

    private func edges(at p: NSPoint) -> (l: Bool, r: Bool, b: Bool, t: Bool) {
        (p.x < edge, p.x > bounds.width - edge, p.y < edge, p.y > bounds.height - edge)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        let e = edges(at: local)
        if bounds.contains(local) && (e.l || e.r || e.b || e.t) { return self }
        return super.hitTest(point)
    }

    override func resetCursorRects() {
        let w = bounds.width, h = bounds.height, e = edge
        if #available(macOS 15.0, *) {
            addCursorRect(NSRect(x: 0, y: e, width: e, height: h - 2 * e), cursor: .frameResize(position: .left, directions: .all))
            addCursorRect(NSRect(x: w - e, y: e, width: e, height: h - 2 * e), cursor: .frameResize(position: .right, directions: .all))
            addCursorRect(NSRect(x: e, y: 0, width: w - 2 * e, height: e), cursor: .frameResize(position: .bottom, directions: .all))
            addCursorRect(NSRect(x: e, y: h - e, width: w - 2 * e, height: e), cursor: .frameResize(position: .top, directions: .all))
            addCursorRect(NSRect(x: 0, y: 0, width: e, height: e), cursor: .frameResize(position: .bottomLeft, directions: .all))
            addCursorRect(NSRect(x: w - e, y: 0, width: e, height: e), cursor: .frameResize(position: .bottomRight, directions: .all))
            addCursorRect(NSRect(x: 0, y: h - e, width: e, height: e), cursor: .frameResize(position: .topLeft, directions: .all))
            addCursorRect(NSRect(x: w - e, y: h - e, width: e, height: e), cursor: .frameResize(position: .topRight, directions: .all))
        } else {
            addCursorRect(NSRect(x: 0, y: 0, width: e, height: h), cursor: .resizeLeftRight)
            addCursorRect(NSRect(x: w - e, y: 0, width: e, height: h), cursor: .resizeLeftRight)
            addCursorRect(NSRect(x: 0, y: 0, width: w, height: e), cursor: .resizeUpDown)
            addCursorRect(NSRect(x: 0, y: h - e, width: w, height: e), cursor: .resizeUpDown)
        }
    }
    override func setFrameSize(_ newSize: NSSize) { super.setFrameSize(newSize); window?.invalidateCursorRects(for: self) }

    override func mouseDown(with event: NSEvent) {
        guard let w = window else { return }
        dragEdges = edges(at: convert(event.locationInWindow, from: nil))
        startMouse = NSEvent.mouseLocation
        startFrame = w.frame
    }

    override func mouseDragged(with event: NSEvent) {
        guard let w = window, dragEdges.l || dragEdges.r || dragEdges.b || dragEdges.t else { return }
        let m = NSEvent.mouseLocation
        let dx = m.x - startMouse.x, dy = m.y - startMouse.y
        var f = startFrame
        let minW = w.minSize.width, minH = w.minSize.height
        if dragEdges.r { f.size.width = max(minW, startFrame.width + dx) }
        if dragEdges.l { f.size.width = max(minW, startFrame.width - dx); f.origin.x = startFrame.maxX - f.width }
        if dragEdges.t { f.size.height = max(minH, startFrame.height + dy) }
        if dragEdges.b { f.size.height = max(minH, startFrame.height - dy); f.origin.y = startFrame.maxY - f.height }
        w.setFrame(f, display: true)
    }

    override func mouseUp(with event: NSEvent) { dragEdges = (false, false, false, false) }
}

/// Sistem camının yalnızca bulanıklık + doygunluk katmanını bırakır; griye çeviren renk örtüsünü
/// ve siyahları açan "lighten" katmanını gizler. Böylece masaüstü widget'ları gibi: arka plan
/// bulanık ama rengini korur, siyah siyah kalır. Koyuluğu üstteki ayrı katman verir.
final class WidgetGlass: NSVisualEffectView {
    private func stripTint() {
        func walk(_ l: CALayer) {
            for s in l.sublayers ?? [] {
                if s is CATextLayer { continue }
                let name = String(describing: type(of: s))
                if name.contains("Backdrop") {
                    // Widget ölçümü: arkadaki şekiller seçilecek kadar az bulanıklık, daha doygun renk (sistem: 30 / 1,6).
                    s.setValue(6, forKeyPath: "filters.gaussianBlur.inputRadius")
                    // Sistem arka planı 1/8 çözünürlükte örnekler (scale 0.125); az bulanıklıkta bu
                    // bloklu/pikselli görünür. Yarım çözünürlükte örnekle: kenarlar pürüzsüz kalır.
                    s.setValue(0.5, forKey: "scale")
                    s.setValue(2.6, forKeyPath: "filters.colorSaturate.inputAmount")
                    continue
                }
                if s.sublayers?.isEmpty == false && s.backgroundColor == nil && s.compositingFilter == nil { walk(s); continue }
                if !s.isHidden { s.isHidden = true }
            }
        }
        if let l = layer { walk(l) }
    }
    override func layout() { super.layout(); stripTint() }
    override func updateLayer() { super.updateLayer(); stripTint() }
    override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); stripTint() }
    override func viewDidChangeEffectiveAppearance() { super.viewDidChangeEffectiveAppearance(); stripTint() }
}

/// Üst kenarda ince ışık parlaması; tıklamaları almaz.
final class TopShine: NSView {
    private let grad = CAGradientLayer()
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        grad.colors = [NSColor.white.withAlphaComponent(0.22).cgColor, NSColor.white.withAlphaComponent(0.06).cgColor,
                       NSColor.white.withAlphaComponent(0).cgColor]
        grad.locations = [0, 0.4, 1]
        grad.startPoint = CGPoint(x: 0.5, y: 1)   // AppKit katmanında y yukarı
        grad.endPoint = CGPoint(x: 0.5, y: 0)
        layer?.addSublayer(grad)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layout() {
        super.layout()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        grad.frame = CGRect(x: 0, y: bounds.height - 6, width: bounds.width, height: 6)
        CATransaction.commit()
    }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// Cam görünümünde pencereyi taşımak için üst şerit.
final class DragBar: NSView {
    override var mouseDownCanMoveWindow: Bool { true }
    override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
