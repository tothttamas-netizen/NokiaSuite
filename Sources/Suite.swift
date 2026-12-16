import AVFoundation
import AppKit
import Contacts
import UniformTypeIdentifiers

let suite = Suite()
func field(_ t: String, _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ font: CGFloat) -> NSTextField {
  let f = NSTextField(wrappingLabelWithString: t)
  f.frame = NSRect(x: x, y: y, width: w, height: h)
  f.font = .systemFont(ofSize: font, weight: font > 19 ? .bold : .medium)
  return f
}
func pick(_ ext: String, _ name: String, _ data: Data) throws -> Bool {
  let p = NSSavePanel()
  p.nameFieldStringValue = name + "." + ext
  guard p.runModal() == .OK, let u = p.url else { return false }
  try data.write(to: u, options: .atomic)
  return true
}
func readFile() -> Data? {
  let p = NSOpenPanel()
  guard p.runModal() == .OK, let url = p.url,
    let n = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, n < 16_000_000
  else { return nil }
  return try? Data(contentsOf: url)
}
class Suite: NSObject {
  let root = NSView(frame: NSRect(x: 0, y: 0, width: 1050, height: 610)),
    pane = NSView(frame: NSRect(x: 210, y: 0, width: 840, height: 610))
  let footer = field("", 30, 12, 780, 42, 13)
  let pages = [
    "Készülék", "Logóstúdió", "Telefonkönyv", "Üzenetek", "Dallamok", "NetMonitor Pro",
    "Biztonsági mentés", "Virtuális Nokia", "Óra és hívások", "Java • JAR/JAD",
  ]
  let icons = [
    "iphone", "square.grid.3x3", "person.2", "message", "music.note",
    "antenna.radiowaves.left.and.right", "externaldrive", "rectangle.portrait", "clock",
    "shippingbox",
  ]
  var nav = [NSButton](), original = NSView(), page = 0, busy = false, data = Archive(),
    player: AVAudioPlayer?
  var output = NSTextView(), input = NSTextField(), query = NSTextField(),
    report = "Az élő adatokhoz válaszd a Lekérdezés gombot.", bars = "–", signal = "–", op = "–",
    clock = "–", phoneLogo: NSImage?, lastPhone = "", logText = ""
  func install() {
    original = win.contentView!
    win.setContentSize(NSSize(width: 1050, height: 610))
    win.contentView = root
    root.frame = NSRect(x: 0, y: 0, width: 1050, height: 610)
    win.title = "NokiaSuite 2.2.5  •  6310i"
    original.autoresizingMask = []
    original.frame = NSRect(x: 0, y: 90, width: 840, height: 500)
    let side = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: 210, height: 610))
    side.material = .sidebar
    side.state = .active
    root.addSubview(side)
    root.addSubview(pane)
    pane.frame = NSRect(x: 210, y: 0, width: 840, height: 610)
    side.addSubview(field("NokiaSuite", 20, 546, 185, 40, 26))
    let sub = field("6310i   /   BLUETOOTH", 21, 521, 180, 22, 11)
    sub.textColor = .secondaryLabelColor
    side.addSubview(sub)
    for i in pages.indices {
      let b = NSButton(title: "  " + pages[i], target: self, action: #selector(go(_:)))
      b.tag = i
      b.image = NSImage(systemSymbolName: icons[i], accessibilityDescription: nil)
      b.imagePosition = .imageLeft
      b.alignment = .left
      b.isBordered = false
      b.font = .systemFont(ofSize: 14, weight: .medium)
      b.frame = NSRect(x: 14, y: 466 - i * 43, width: 186, height: 39)
      b.wantsLayer = true
      b.layer?.cornerRadius = 8
      side.addSubview(b)
      nav.append(b)
    }
    side.addSubview(field("2.2.5    •    macOS", 20, 20, 180, 20, 12))
    let menu = NSMenu()
    let first = NSMenuItem()
    let edit = NSMenuItem()
    menu.addItem(first)
    menu.addItem(edit)
    first.submenu = NSMenu(title: "NokiaSuite")
    first.submenu?.addItem(
      withTitle: "Kilépés", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    edit.submenu = NSMenu(title: "Szerkesztés")
    for (name, sel, k) in [
      ("Másolás", "copy:", "c"), ("Kivágás", "cut:", "x"), ("Beillesztés", "paste:", "v"),
      ("Mind kijelölése", "selectAll:", "a"), ("Visszavonás", "undo:", "z"),
    ] {
      edit.submenu?.addItem(withTitle: name, action: NSSelectorFromString(sel), keyEquivalent: k)
    }
    app.mainMenu = menu
    show(7)
  }
  @objc func go(_ b: NSButton) { if !busy && ui.monitor.isEnabled { show(b.tag) } }
  func btn(_ title: String, _ id: Int, _ x: Int, _ y: Int, _ w: Int) {
    let b = NSButton(title: title, target: self, action: #selector(run(_:)))
    b.tag = id
    b.frame = NSRect(x: x, y: y, width: w, height: 34)
    pane.addSubview(b)
  }
  func row(_ arr: [String], _ start: Int, _ y: Int) {
    let w = 790 / arr.count
    for (i, t) in arr.enumerated() { btn(t, start + i, 25 + i * w, y, w) }
  }
  func box(_ hint: String, _ x: Int, _ y: Int, _ w: Int) -> NSTextField {
    let f = NSTextField(frame: NSRect(x: x, y: y, width: w, height: 28))
    f.placeholderString = hint
    f.bezelStyle = .roundedBezel
    pane.addSubview(f)
    return f
  }
  func text(_ s: String, _ y: Int = 160, _ h: Int = 298, _ edit: Bool = false) {
    let sc = NSScrollView(frame: NSRect(x: 30, y: y, width: 780, height: h))
    sc.hasVerticalScroller = true
    sc.borderType = .bezelBorder
    output = NSTextView(frame: NSRect(x: 0, y: 0, width: 756, height: h))
    output.isRichText = false
    output.isEditable = edit
    output.isVerticallyResizable = true
    output.autoresizingMask = [.width]
    output.textContainer?.widthTracksTextView = true
    output.textContainerInset = NSSize(width: 13, height: 13)
    output.font = .monospacedSystemFont(ofSize: 14, weight: .regular)
    output.string = s
    output.allowsUndo = true
    sc.documentView = output
    pane.addSubview(sc)
  }
  func show(_ n: Int) {
    if page == 7 { hand.stop() }
    footer.frame = NSRect(x: 30, y: 12, width: 780, height: 42)
    if page == 4 { data.tone = output.string }
    if page == 3 {
      lastPhone = query.stringValue
      logText = input.stringValue
    }
    if ui.radio != nil { ui.endMonitor("Mérés leállítva.") }
    page = n
    for v in pane.subviews { v.removeFromSuperview() }
    for b in nav {
      b.layer?.backgroundColor =
        b.tag == n ? NSColor.controlAccentColor.withAlphaComponent(0.18).cgColor : nil
    }
    footer.isHidden = false
    footer.stringValue = ""
    footer.textColor = .secondaryLabelColor
    pane.addSubview(footer)
    if n == 7 {
      hand.mount()
      return
    }
    if n == 1 {
      pane.addSubview(original)
      footer.isHidden = true
      row(
        ["Szabadkéz", "Vonal", "Téglalap", "Ellipszis", "Kitöltés", "Negatív", "Tükör", "180°"],
        100, 62)
      input = box("Felirat", 30, 24, 185)
      btn("Felirat", 108, 220, 21, 106)
      btn("Gyűjteménybe", 109, 330, 21, 148)
      btn("Következő logó", 110, 485, 21, 158)
      btn("Előnézet", 111, 650, 21, 160)
      return
    }
    footer.isHidden = false
    if n == 5 {
      pane.addSubview(field("NetMonitor Pro", 30, 530, 530, 52, 30))
      pane.addSubview(
        field("GSM   /   Nokia 6310i     •     A mérés lapváltáskor leáll.", 30, 485, 770, 30, 14))
      ui.monitor.frame = NSRect(x: 578, y: 535, width: 235, height: 40)
      ui.monitor.title = "Mérés indítása"
      pane.addSubview(ui.monitor)
      ui.readout.frame = NSRect(x: 30, y: 310, width: 780, height: 155)
      ui.chart.frame = NSRect(x: 30, y: 213, width: 780, height: 55)
      for v in [ui.readout, ui.chart] {
        v.isHidden = false
        pane.addSubview(v)
      }
      if ui.readout.stringValue.isEmpty {
        ui.readout.stringValue =
          "Hálózat    —\n\nLAC        —          Cell ID    —\n\nTérerő     —          Cellaváltások    —"
      }
      pane.addSubview(field("TÉRERŐ   /   UTOLSÓ 48 MÉRÉS", 30, 274, 700, 25, 12))
      if ui.chart.stringValue.isEmpty {
        ui.chart.stringValue = "A grafikon az első méréssel indul."
      }
      row(["CSV mentése", "Mérési előzmények", "Új napló"], 120, 106)
      footer.stringValue = "A Mérés indítása gombbal kapcsolódhatsz a Nokiához."
      return
    }
    pane.addSubview(field(pages[n], 30, 535, 770, 48, 30))
    let tips = [
      "Modem és Nokia PhoNet   •   A két akkukijelzés külön mérési skála.", "",
      "A szerkesztés a Macen történik. Új névjegyet külön jóváhagyással írhatsz a telefonba.",
      "Olvasott és elküldött SMS-ek az aktuális tárból. Egy üzenet legfeljebb 70 UCS-2 karakter.",
      "RTTTL   •   Küldés után a telefonon válaszd a Mentés lehetőséget, majd itt az Ellenőrzést.",
      "", "A csomag a beolvasott adatokat és a szerkesztett tartalmat őrzi, titkosítás nélkül.",
      "Az utolsó lekérdezés adatai. A tárcsázáshoz külön jóváhagyás szükséges.",
      "A szinkronizálás a Mac helyi idejét használja.",
      "JAD készítése és ellenőrzés • legfeljebb 30 kB. Közvetlen telepítés jelenleg nem érhető el.",
    ]
    pane.addSubview(field(tips[n], 30, 475, 780, 52, 14))
    switch n {
    case 0:
      text(report, 145, 310)
      row(["Lekérdezés", "Akku és óra", "IMEI megjelenítése", "Akkunapló CSV"], 0, 84)
    case 2:
      text("", 208, 246)
      query = box("Keresés név vagy szám alapján", 30, 172, 780)
      query.target = self
      query.action = #selector(filter)
      row(["Telefon", "SIM", "vCard be", "vCard ki", "Duplák", "Szerkesztés"], 20, 126)
      row(["Macen hozzáadás", "Telefonra másolás…", "SIM-re másolás…", "Lista frissítése"], 27, 79)
      filter()
    case 3:
      text(data.sms.joined(separator: "\n\n"), 225, 230)
      query = box("+36…", 30, 180, 195)
      input = box("Üzenet", 230, 180, 580)
      query.stringValue = lastPhone
      input.stringValue = logText
      row(
        ["SMS-ek olvasása", "Beszélgetések", "HTML mentése", "Nyomtatás / PDF", "Küldés…"], 40, 117)
    case 4:
      text(data.tone, 270, 180, true)
      row(["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B", "Szünet"], 60, 215)
      btn("Saját dallamok", 90, 25, 83, 180)
      btn("Összes saját csengőhang törlése…", 93, 210, 83, 360)
      btn("Küldés a Nokiára…", 91, 580, 83, 235)
      row(
        ["Lejátszás", "Stop", "Import", "RTTTL ki", "WAV ki", "Archiválás", "Következő"], 73, 140)
    case 6:
      text(summary(), 190, 265)
      row(["Beolvasás", "Mentés…", "Betöltés…", "Logók PNG-be"], 80, 122)
    case 9:
      text(
        "Válaszd ki a JAR fájlt. Ha van hozzá JAD, a ⌘ billentyűvel jelöld ki azt is.\n\nJAD nélkül a program a JAR belső leírásából készít új JAD-ot.\n\nA Nokia 6310i gyári telepítési útja a PC Suite Application Installer vagy a telefon WAP-letöltése. Ezen a lapon a fájlokat ellenőrizheted, a program nem futtatja őket.",
        185, 270)
      btn("JAR / JAD kiválasztása…", 92, 25, 114, 250)
    case 8:
      text(report, 240, 215)
      input = box("Ébresztés   HH:mm", 30, 190, 255)
      query = box("Telefonszám", 300, 190, 510)
      row(
        ["Óra olvasása", "Óra szinkron…", "Ébresztés…", "Hívás…", "Fogadás…", "Bontás…"], 160, 126)
    default: break
    }
  }
  func summary() -> String {
    "NokiaSuite    /    Helyi archívum\n\nNévjegyek   \(data.contacts.count)\nÜzenetek    \(data.sms.count)\nLogók       \(data.logos.count) + szerkesztőrács\nDallamok    \(data.tones.count) + aktuális dallam\nGSM-minták  \(data.network.count)\nAkkuadatok  \(data.battery.count)\n\nA betöltés a Mac munkaterületét cseréli le. Nem ír a telefonra.\nA naptár és a telefon beállításai nem részei a mentésnek."
  }
  @objc func filter() {
    let q = query.stringValue
    output.string = data.contacts.enumerated().map {
      "\($0.offset+1)   \($0.element.source)    \($0.element.name)    \($0.element.number)"
    }.filter { q.isEmpty || $0.localizedCaseInsensitiveContains(q) }.joined(separator: "\n")
  }
  func say(_ t: String) {
    if page == 1 { ui.status.stringValue = t } else { footer.stringValue = t }
  }
  func ask(_ t: String, _ m: String) -> Bool { ui.ask(t, m) }
  func link(_ id: UInt8, _ task: (Link) -> Void) {
    say("Kapcsolódás… Engedélyezd a Macet a telefonon.")
    win.displayIfNeeded()
    let l = Link()
    defer { l.close() }
    guard l.connect(id), id != 14 || l.frame(208, [4]) != nil else {
      say("Kapcsolódási hiba. Ellenőrizd a Nokiát.")
      return
    }
    say("Lekérdezés folyamatban…")
    task(l)
  }
}
