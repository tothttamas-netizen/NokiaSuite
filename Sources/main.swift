import AppKit
import UniformTypeIdentifiers

let app = NSApplication.shared
let win = NSWindow(
  contentRect: NSRect(x: 0, y: 0, width: 840, height: 500),
  styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
class Grid: NSView {
  override var isFlipped: Bool { true }
  var bits = [UInt8](repeating: 0, count: 234) { didSet { needsDisplay = true } }
  var pen = true, sx = 0, sy = 0, tool = 0, base = [UInt8]()
  var history = [[UInt8]]()
  func save() {
    history.append(bits)
    if history.count > 60 { history.removeFirst() }
  }
  func index(_ x: Int, _ y: Int) -> Int { x + 78 * (y / 8) }
  func bit(_ x: Int, _ y: Int) -> Bool { bits[index(x, y)] & (1 << (y % 8)) != 0 }
  override func draw(_ dirty: NSRect) {
    NSColor(calibratedRed: 0.76, green: 0.84, blue: 0.62, alpha: 1).setFill()
    bounds.fill()
    for y in 0..<21 {
      for x in 0..<78 {
        (bit(x, y)
          ? NSColor(calibratedRed: 0.08, green: 0.16, blue: 0.19, alpha: 1)
          : NSColor.white.withAlphaComponent(0.13)).setFill()
        NSRect(x: x * 10, y: y * 10, width: 9, height: 9).fill()
      }
    }
  }
  func paint(_ e: NSEvent, _ start: Bool) {
    if tool > 0 {
      shape(e, start)
      return
    }
    let p = convert(e.locationInWindow, from: nil)
    guard bounds.contains(p) else { return }
    let x = Int(p.x / 10)
    let y = Int(p.y / 10)
    if start {
      save()
      pen = !bit(x, y)
    }
    let i = index(x, y)
    let mask: UInt8 = 1 << (y % 8)
    if pen { bits[i] |= mask } else { bits[i] &= ~mask }
  }
  override func mouseDown(with e: NSEvent) { paint(e, true) }
  override func mouseDragged(with e: NSEvent) { paint(e, false) }
  func png() -> Data? {
    let r = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: 78, pixelsHigh: 21, bitsPerSample: 8, samplesPerPixel: 1,
      hasAlpha: false, isPlanar: false, colorSpaceName: .deviceWhite, bytesPerRow: 78,
      bitsPerPixel: 8)!
    for y in 0..<21 { for x in 0..<78 { r.bitmapData![y * 78 + x] = bit(x, y) ? 0 : 255 } }
    return r.representation(using: .png, properties: [:])
  }
  func decode(_ r: NSBitmapImageRep) -> [UInt8] {
    var a = [UInt8](repeating: 0, count: 234)
    for y in 0..<21 {
      for x in 0..<78 {
        if let c = r.colorAt(x: x * r.pixelsWide / 78, y: y * r.pixelsHigh / 21)?.usingColorSpace(
          .deviceGray), c.whiteComponent * c.alphaComponent + 1 - c.alphaComponent < 0.5
        {
          a[index(x, y)] |= 1 << (y % 8)
        }
      }
    }
    return a
  }
}
func erasePacket(_ code: [UInt8]) -> [UInt8] {
  return [0, 1, 1, 37, 1, 85, 0, 0, 85, 1, 12, 8] + code + [3, 85, 85]
}
func packet(_ code: [UInt8], _ bits: [UInt8]) -> [UInt8] {
  var data: [UInt8] = [0, 1, 1, 37, 1, 85, 0, 0, 85, 2, 12, 8]
  data += code
  data += [3, 85, 85, 26, 244, 78, 21, 0, 234, 0, 234]
  return data + bits + [0, 0]
}
func valid(_ a: [UInt8]) -> Bool {
  a.count >= 18 && a[3] == 36
    && ((a[9] == 1 && a.count == 18) || (a[9] == 2 && a.count >= 260 && a[20] == 78 && a[21] == 21))
}
class UI: NSObject, NSApplicationDelegate {
  let grid = Grid(frame: NSRect(x: 30, y: 142, width: 780, height: 210))
  var status = NSTextField(), info = NSTextField()
  var monitor = NSButton(), readout = NSTextField(), chart = NSTextField()
  var timer: Timer?, radio: Link?, samples = "", lastCell = "", changes = 0
  func endMonitor(_ text: String) {
    timer?.invalidate()
    timer = nil
    radio?.close()
    radio = nil
    buttons.forEach { $0.isEnabled = true }
    monitor.title = "Mérés indítása"
    monitor.isEnabled = true

    suite.footer.stringValue = text
  }
  func sample() {
    guard let r = radio else { return }
    monitor.isEnabled = false
    defer { monitor.isEnabled = true }
    guard let a = r.frame(10, [0, 1, 0, 0, 0]), a.count >= 9, a[3] == 1 else {
      endMonitor("A hálózati válasz hiányzik. Indítsd újra a NetMonitort.")
      return
    }
    let i = 7 + Int(a[7])
    var row = ",,,"
    var lines = ["GSM    •    Nincs hálózati regisztráció"]
    if a[8] <= 1 && a.count >= i + 10 {
      let c = Array(a[(i + 7)...(i + 9)])
      let net =
        String(format: "%X%X%X-%X%X", c[0] & 15, c[0] >> 4, c[1] & 15, c[2] & 15, c[2] >> 4)
        + (c[1] >> 4 == 15 ? "" : String(c[1] >> 4))
      let lac = Int(a[i + 1]) * 256 + Int(a[i + 2])
      let cid = Int(a[i + 5]) * 256 + Int(a[i + 6])
      row = net + "," + String(lac) + "," + String(cid) + ","
      let key = "\(net)/\(lac)/\(cid)"
      if !lastCell.isEmpty && key != lastCell { changes += 1 }
      lastCell = key
      lines = [
        "GSM  " + net + "    •    " + (a[8] == 0 ? "Saját hálózat" : "Roaming"),
        String(format: "LAC   %5d  (0x%04X)     Cell ID   %5d  (0x%04X)", lac, lac, cid, cid),
      ]
    }
    var strength = "–"
    if let b = r.frame(10, [0, 1, 0, 11, 0, 2, 0, 0, 0]), b.count > 8, b[3] == 12, b[8] <= 100 {
      let v = Int(b[8])
      strength = "\(v)%"
      samples.append(Array("▁▂▃▄▅▆▇█")[min(7, v * 8 / 101)])
    } else {
      samples.append("·")
    }
    suite.data.network.append(
      stamp() + "," + row + strength.replacingOccurrences(of: "%", with: "") + "," + String(changes)
    )
    samples = String(samples.suffix(48))
    lines.append("Térerő  " + strength + "      Cellaváltások  \(changes)")
    readout.stringValue = lines.joined(separator: "\n\n")
    chart.stringValue = samples
    suite.footer.stringValue =
      "Élő mérés   ·   "
      + DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
      + "   ·   Frissítés 3 másodpercenként"
    if CommandLine.arguments.contains("--radio-test") {
      print(lines)
      fflush(stdout)
    }
  }
  @objc func toggleRadio() {
    if radio != nil {
      endMonitor("Mérés leállítva. Az utolsó minta látható.")
      return
    }
    monitor.isEnabled = false
    buttons.forEach { $0.isEnabled = false }
    suite.footer.stringValue = "NetMonitor   ·   Engedélyezd a Mac kapcsolódását a Nokián."
    win.displayIfNeeded()
    let r = Link()
    radio = r
    guard r.connect(14), r.frame(208, [4]) != nil else {
      endMonitor("A Nokia nem elérhető. Ellenőrizd a Bluetooth-kapcsolatot.")
      return
    }
    samples = ""
    lastCell = ""
    changes = 0
    readout.isHidden = false
    chart.isHidden = false
    monitor.title = "Mérés leállítása"
    sample()
    if radio != nil {
      timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
        self?.sample()
      }
    }
  }
  func applicationWillTerminate(_ notification: Notification) {
    hand.stop()
    timer?.invalidate()
    radio?.close()
  }
  var buttons = [NSButton]()
  func label(_ text: String, _ y: Int, _ size: CGFloat) -> NSTextField {
    let v = NSTextField(labelWithString: text)
    v.frame = NSRect(x: 30, y: y, width: 780, height: Int(size) + 12)
    v.font = .systemFont(ofSize: size, weight: size > 18 ? .bold : .medium)
    win.contentView!.addSubview(v)
    return v
  }
  func ask(_ title: String, _ message: String) -> Bool {
    let a = NSAlert()
    a.messageText = title
    a.informativeText = message
    a.addButton(withTitle: "Mégse")
    a.addButton(withTitle: "Folytatás")
    return a.runModal() == .alertSecondButtonReturn
  }
  func applicationDidFinishLaunching(_ n: Notification) {
    win.title = "Nokia Manager 1.3"
    win.contentView!.addSubview(grid)
    _ = label("6310i    /    Operátorlogó", 442, 26)
    info = label(
      "Bluetooth   ·   A telefon adatainak lekéréséhez kattints az Állapot gombra.", 405, 14)
    _ = label("78 × 21 pixel     •     Kattintás és húzás a rajzoláshoz vagy radírozáshoz", 365, 13)
    status = label("Helyi szerkesztés   ·   A telefonra csak külön megerősítéssel írunk.", 17, 13)
    for (i, title) in [
      "Állapot", "Logó olvasása", "Kép importálása", "PNG mentése", "Visszavonás", "Ürítés",
      "Feltöltés…",
    ].enumerated() {
      let b = NSButton(title: title, target: self, action: #selector(action(_:)))
      b.tag = i
      b.frame = NSRect(
        x: [25, 117, 239, 379, 505, 618, 699][i], y: 91,
        width: [92, 122, 140, 126, 113, 81, 116][i], height: 34)
      buttons.append(b)
      win.contentView!.addSubview(b)
    }
    let erase = NSButton(
      title: "Logó törlése a telefonról…", target: self, action: #selector(action(_:)))
    erase.frame = NSRect(x: 591, y: 44, width: 224, height: 34)
    erase.tag = 7
    buttons.append(erase)
    win.contentView!.addSubview(erase)
    monitor = NSButton(title: "NetMonitor", target: self, action: #selector(toggleRadio))
    monitor.frame = NSRect(x: 25, y: 44, width: 170, height: 34)

    readout = NSTextField(wrappingLabelWithString: "")
    readout.frame = NSRect(x: 30, y: 193, width: 780, height: 155)
    readout.font = .monospacedSystemFont(ofSize: 20, weight: .medium)
    chart = NSTextField(labelWithString: "")
    chart.frame = NSRect(x: 30, y: 142, width: 780, height: 45)
    chart.font = .monospacedSystemFont(ofSize: 20, weight: .bold)
    chart.textColor = .systemTeal

    if CommandLine.arguments.contains("--radio-test") {
      toggleRadio()
      if radio != nil {
        sample()
        endMonitor("OK")
        exit(0)
      }
      print(status.stringValue)
      exit(1)
    }
    if CommandLine.arguments.contains("--hit-test") {
      let v = win.contentView!
      precondition(monitor.superview == nil)
      for x in [610, 700, 795] { precondition(v.hitTest(NSPoint(x: x, y: 61)) === erase) }
      print("Hit test OK")
      exit(0)
    }
    suite.install()
    if CommandLine.arguments.contains("--layout") {
      for i in [1, 7] {
        suite.show(i)
        win.displayIfNeeded()
        let v = suite.root
        print("size", v.bounds, suite.original.frame, suite.pane.frame)
        if i == 1 {
          for b in buttons {
            let r = b.convert(b.bounds, to: v)
            print(b.title, r)
            precondition(v.bounds.contains(r))
            precondition(v.hitTest(NSPoint(x: r.midX, y: r.midY)) === b)
          }
        }
        if i == 7 && CommandLine.arguments.contains("--lcd-test") {
          hand.battery = 7
          hand.signal = 7
          hand.net = "Demo"
          hand.clock = "13:28"
          hand.connected = true
          let z = hand.zoom
          let bmp = z.bitmapImageRepForCachingDisplay(in: z.bounds)!
          z.cacheDisplay(in: z.bounds, to: bmp)
          try! bmp.representation(using: .png, properties: [:])!.write(
            to: URL(fileURLWithPath: "lcd-test.png"))
        }
        if i == 7 && CommandLine.arguments.contains("--live") {
          hand.toggleLive()
          print(
            "live", suite.footer.stringValue, hand.connected, hand.battery, hand.signal, hand.clock)
        }
        let r = v.bitmapImageRepForCachingDisplay(in: v.bounds)!
        v.cacheDisplay(in: v.bounds, to: r)
        try! r.representation(using: .png, properties: [:])!.write(
          to: URL(fileURLWithPath: "view\(i).png"))
      }
      hand.stop()
      exit(0)
    }
    if CommandLine.arguments.contains("--pages") {
      for i in suite.pages.indices {
        suite.show(i)
        precondition(suite.pane.subviews.count > 1)
        if i == 4 {
          let b = suite.pane.subviews.compactMap { $0 as? NSButton }.first { $0.tag == 93 }!
          precondition(suite.root.hitTest(NSPoint(x: 600, y: 100)) === b)
          print("Delete button hit test OK")
        }
        if i == 1 {
          precondition(grid.window === win && monitor.window == nil && readout.window == nil)
        }
        if i == 5 {
          precondition(
            grid.window == nil && monitor.window === win && readout.window === win
              && chart.window === win && buttons.allSatisfy { $0.window == nil })
          precondition(suite.pane.hitTest(NSPoint(x: 900, y: 555)) === monitor)
          print("Separate views OK")
        }
      }
      print("10 pages OK")
      exit(0)
    }
    win.center()
    win.makeKeyAndOrderFront(nil)
    app.activate(ignoringOtherApps: true)
    if CommandLine.arguments.contains("--start-live") {
      DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
        if suite.page == 7 && hand.link == nil { hand.toggleLive() }
      }
    }
  }
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
  @objc func action(_ sender: NSButton) {
    switch sender.tag {
    case 2:
      let p = NSOpenPanel()
      p.allowedContentTypes = [.png, .jpeg, .bmp, .tiff]
      if p.runModal() == .OK, let u = p.url, let raw = try? Data(contentsOf: u),
        let r = NSBitmapImageRep(data: raw)
      {
        grid.save()
        grid.bits = grid.decode(r)
        status.stringValue = "Kép átméretezve 78 × 21 pixelre."
      }
    case 3:
      let p = NSSavePanel()
      p.allowedContentTypes = [.png]
      p.nameFieldStringValue = "Operatorlogo.png"
      if p.runModal() == .OK, let u = p.url, let data = grid.png() {
        do {
          try data.write(to: u, options: .atomic)
          status.stringValue = "Mentve   ·   " + u.lastPathComponent
        } catch { status.stringValue = error.localizedDescription }
      }
    case 4: if let old = grid.history.popLast() { grid.bits = old }
    case 5:
      grid.save()
      grid.bits = Array(repeating: 0, count: 234)
    default:
      if sender.tag == 7 {
        guard
          ask(
            "Törlöd az operátorlogót a Nokia 6310i-ről?",
            "A Folytatás után engedélyezd a Mac kapcsolódását a telefonon. A program törlés előtt PNG-másolatot ment a Képek mappába. A szerkesztett rajz megmarad."
          )
        else {
          status.stringValue = "Törlés megszakítva."
          return
        }
      }
      monitor.isEnabled = false
      buttons.forEach { $0.isEnabled = false }
      win.ignoresMouseEvents = true
      defer {
        monitor.isEnabled = true
        buttons.forEach { $0.isEnabled = true }
        win.ignoresMouseEvents = false
      }
      status.stringValue = "Kapcsolódás… A Nokián engedélyezd a Mac kérését."
      win.displayIfNeeded()
      let l = Link()
      defer { l.close() }
      if sender.tag == 0 {
        guard l.connect(1) else {
          status.stringValue = "A modem nem elérhető."
          return
        }
        let name = l.at("AT+CGMM")
        let fw = l.at("AT+CGMR")
        let op = l.at("AT+COPS?")
        let signal = l.at("AT+CSQ")
        info.stringValue = name + "    ·    " + fw + "    ·    " + op
        status.stringValue = "Térerő   " + signal + "    ·    0–31, a 99 ismeretlen érték"
        return
      }
      guard let a = l.logo(), valid(a) else {
        status.stringValue = "A logó nem olvasható. Ellenőrizd a Bluetooth-kapcsolatot."
        return
      }
      let code = Array(a[12...14])
      let net = String(
        format: "%X%X%X-%X%X", code[0] & 15, code[0] >> 4, code[1] & 15, code[2] & 15, code[2] >> 4)
      if sender.tag == 1 {
        guard a[9] == 2 else {
          status.stringValue = net + "   ·   Nincs tárolt logó. A rajz változatlan."
          return
        }
        grid.save()
        grid.bits = Array(a[26..<260])
        status.stringValue = net + "   ·   Logó beolvasva."
        return
      }
      if sender.tag == 7 {
        guard a[9] == 2 else {
          status.stringValue = "Nincs törölhető logó a telefonon."
          return
        }
        let backup = Grid(frame: .zero)
        backup.bits = Array(a[26..<260])
        let file = "Nokia-" + net + "-" + String(Int(Date().timeIntervalSince1970)) + ".png"
        guard
          let folder = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first,
          let png = backup.png()
        else {
          status.stringValue = "Nem készült mentés, nincs törlés."
          return
        }
        do {
          try png.write(to: folder.appendingPathComponent(file), options: .withoutOverwriting)
        } catch {
          status.stringValue = "Mentési hiba, nincs törlés. " + error.localizedDescription
          return
        }
        guard let ack = l.frame(10, erasePacket(code)), ack.count >= 4, ack[3] == 38,
          let check = l.frame(10, [0, 1, 0, 35, 0, 0, 85, 85, 85]), valid(check), check[9] == 1
        else {
          status.stringValue = "A törlés nem igazolt. Logó olvasása • Mentés a Képekben: " + file
          return
        }
        status.stringValue = "Logó törölve, ellenőrizve. Mentés a Képekben: " + file
        return
      }
      let snapshot = grid.bits
      guard snapshot.contains(where: { $0 != 0 }), code[1] >> 4 == 15,
        net.range(of: "^[0-9]{3}-[0-9]{2}$", options: .regularExpression) != nil
      else {
        status.stringValue = "Üres rajz vagy ismeretlen hálózat. Nincs feltöltés."
        return
      }
      win.ignoresMouseEvents = false
      guard
        ask(
          "Feltöltöd a rajzot a Nokiára?",
          net
            + " • A telefonon lévő operátorlogót felülírja. A régit előbb olvasd be és mentsd PNG-be. SMS-t nem küld."
        )
      else {
        status.stringValue = "Feltöltés megszakítva."
        return
      }
      win.ignoresMouseEvents = true
      guard let ack = l.frame(10, packet(code, snapshot)), ack.count >= 4, ack[3] == 38,
        let check = l.frame(10, [0, 1, 0, 35, 0, 0, 85, 85, 85]), valid(check), check[9] == 2,
        Array(check[12...14]) == code, Array(check[26..<260]) == snapshot
      else {
        status.stringValue = "Az írás eredménye bizonytalan. Olvasd vissza a logót."
        return
      }
      status.stringValue = net + "   ·   Feltöltve, visszaolvasással ellenőrizve."
    }
  }
}
if CommandLine.arguments.contains("--transfer-test") {
  let sample = "Demo:d=8,o=5,b=125:c,e,g,p,4c6"
  let (title, packet) = try! smartTone(sample)
  let frame = smartFrame(packet, 174)
  let same =
    title == "Demo" && frame.count == packet.count + 17
    && frame.suffix(packet.count).elementsEqual(packet)
  precondition(same)
  let m =
    "MIDlet-Name: Demo\nMIDlet-Vendor: Example\nMIDlet-Version: 1.0\nMIDlet-1: Demo,,Demo\nMicroEdition-Profile: MIDP-1.0\nMicroEdition-Configuration: CLDC-1.0"
  let j = try! descriptor(m, "Demo.jar", 1024, nil)
  let pass = try! descriptor(m, "Demo.jar", 1024, j)
  let fail = try? descriptor(m, "Demo.jar", 1250, j)
  print("JAD", j == pass, fail == nil)
  exit(same && j == pass && fail == nil ? 0 : 1)
}
if CommandLine.arguments.contains("--test") {
  let g = Grid(frame: .zero)
  g.bits[0] = 1
  g.bits[233] = 16
  precondition(g.decode(NSBitmapImageRep(data: g.png()!)!) == g.bits)
  precondition(packet([18, 246, 82], g.bits).count == 262)
  precondition(
    erasePacket([18, 246, 82]) == [
      0, 1, 1, 0x25, 1, 85, 0, 0, 85, 1, 12, 8, 18, 246, 82, 3, 85, 85,
    ])
  precondition(valid([1, 92, 0, 36, 0, 0, 0, 0, 0, 1, 12, 8, 18, 246, 82, 2, 0, 0]))
  g.caption("NOKIA")
  precondition(g.bits.contains { $0 != 0 })
  let text = g.bits
  g.transform(107)
  g.transform(107)
  precondition(text == g.bits)
  precondition(plain(ucs("Árvíz")) == "Árvíz" && pdu("+36123", "A") == "00010005916321F30008020041")
  precondition(makeTone(Archive().tone) != nil)
  let saved = try! JSONEncoder().encode(Archive())
  let loaded = try! JSONDecoder().decode(Archive.self, from: saved)
  precondition(loaded.bits.count == 234)
  print("PNG + packet + erase + caption + rotation + UCS2 + PDU + audio + archive OK")
  exit(0)
}
let ui = UI()
app.setActivationPolicy(.regular)
app.delegate = ui
app.run()
