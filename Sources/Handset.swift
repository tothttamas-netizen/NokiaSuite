import AppKit

func shade(_ n: Int) -> NSColor {
  NSColor(
    calibratedRed: CGFloat(n >> 16) / 255, green: CGFloat((n >> 8) & 255) / 255,
    blue: CGFloat(n & 255) / 255, alpha: 1)
}
func metal(
  _ path: NSBezierPath, _ colors: [Int], _ angle: CGFloat = 0, _ edge: Int = 0x5D564B,
  _ width: CGFloat = 0.8
) {
  NSGradient(colors: colors.map(shade))!.draw(in: path, angle: angle)
  shade(edge).setStroke()
  path.lineWidth = width
  path.stroke()
}
func shape(_ xy: [CGFloat]) -> NSBezierPath {
  let p = NSBezierPath()
  p.move(to: NSPoint(x: xy[0], y: xy[1]))
  for i in stride(from: 2, to: xy.count - 5, by: 6) {
    p.curve(
      to: NSPoint(x: xy[i + 4], y: xy[i + 5]), controlPoint1: NSPoint(x: xy[i], y: xy[i + 1]),
      controlPoint2: NSPoint(x: xy[i + 2], y: xy[i + 3]))
  }
  p.close()
  return p
}
class Face: NSView {
  override var isFlipped: Bool { true }
  var large = false
  let gold = [0x765122, 0xe2ba6a, 0xffedb5, 0xc49b52, 0xffe6a2, 0xa67937, 0x765124]
  let pearl = [0x797970, 0xd3cfc3, 0xfcf9f2, 0xe7e4dc, 0xc6c4bd, 0x86867e]
  let keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "*", "0", "#"]
  let letters = ["◡", "abc", "def", "ghi", "jkl", "mno", "pqrs", "tuv", "wxyz", "+", "␣", "⇧"]
  func txt(
    _ s: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ color: Int = 0x242522,
    _ weight: NSFont.Weight = .bold
  ) {
    let a = NSAttributedString(
      string: s,
      attributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: shade(color),
      ])
    a.draw(at: NSPoint(x: x - a.size().width / 2, y: y - a.size().height / 2))
  }
  func screen(_ rect: NSRect) {
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    let t = NSAffineTransform()
    t.translateX(by: rect.minX, yBy: rect.minY)
    t.scaleX(by: rect.width / 96, yBy: rect.height / 65)
    t.concat()
    let m = hand
    let ink = 0x18272c
    metal(
      NSBezierPath(rect: NSRect(x: 0, y: 0, width: 96, height: 65)),
      m.light ? [0x93afba, 0xd3e7ed, 0xbdd7df, 0x9cb8bf] : [0x97a58b, 0xc5cfad, 0xb0be9b], 90,
      0x49534c, 0.6)
    NSGraphicsContext.current?.shouldAntialias = false
    func dot(_ x: Int, _ y: Int, _ w: Int = 1, _ h: Int = 1) {
      shade(ink).setFill()
      NSRect(x: x, y: y, width: w, height: h).fill()
    }
    func pixel(_ text: String, _ cx: Int, _ y: Int, _ size: CGFloat, _ maxW: Int) {
      let r = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: 96, pixelsHigh: 18, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
      )!
      NSGraphicsContext.saveGraphicsState()
      NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
      var sz = size
      func string() -> NSAttributedString {
        NSAttributedString(
          string: text,
          attributes: [
            .font: NSFont.systemFont(ofSize: sz, weight: .bold), .foregroundColor: NSColor.black,
          ])
      }
      while sz > 5 && string().size().width > CGFloat(maxW) { sz -= 0.5 }
      let s = string()
      s.draw(
        at: NSPoint(
          x: floor(CGFloat(cx) - s.size().width / 2), y: floor((18 - s.size().height) / 2)))
      NSGraphicsContext.restoreGraphicsState()
      for j in 0..<18 {
        for i in 0..<96 where (r.colorAt(x: i, y: j)?.alphaComponent ?? 0) > 0.42 {
          dot(i, y + j - 9)
        }
      }
    }
    for k in 0..<7 {
      let w = [2, 2, 2, 3, 3, 3, 4][k]
      if k < m.signal { dot(2, 38 - 6 * k, w, 4) }
      if k < m.battery { dot(94 - w, 38 - 6 * k, w, 4) }
    }
    dot(3, 46, 1, 6)
    dot(1, 44, 1, 2)
    dot(5, 44, 1, 2)
    dot(2, 46, 3)
    dot(91, 44, 2)
    dot(90, 45, 4)
    dot(90, 46, 1, 6)
    dot(93, 46, 1, 6)
    dot(91, 51, 2)
    let digits: [Character: [Int]] = [
      "0": [6, 9, 9, 9, 9, 9, 6], "1": [2, 6, 2, 2, 2, 2, 7], "2": [6, 9, 1, 2, 4, 8, 15],
      "3": [14, 1, 1, 6, 1, 1, 14], "4": [2, 6, 10, 10, 15, 2, 2], "5": [15, 8, 8, 14, 1, 1, 14],
      "6": [6, 8, 8, 14, 9, 9, 6], "7": [15, 1, 2, 2, 4, 4, 4], "8": [6, 9, 9, 6, 9, 9, 6],
      "9": [6, 9, 9, 7, 1, 1, 6], "-": [0, 0, 0, 15, 0, 0, 0],
    ]
    var dx = 65
    for c in m.clock.prefix(5) {
      if c == ":" {
        dot(dx, 4)
        dot(dx, 7)
        dx += 2
        continue
      }
      for (j, b) in (digits[c] ?? []).enumerated() {
        for x in 0..<4 where b & (8 >> x) != 0 { dot(dx + x, 2 + j) }
      }
      dx += 5
    }
    if m.connected {
      for (j, b) in [4, 6, 21, 14, 4, 14, 21, 6, 4].enumerated() {
        for x in 0..<5 where b & (16 >> x) != 0 { dot(10 + x, 2 + j) }
      }
    }
    if m.alarm {
      dot(20, 4, 6)
      dot(20, 5, 1, 4)
      dot(25, 5, 1, 4)
      dot(19, 9, 8)
      dot(22, 10, 2)
      dot(22, 2, 2, 2)
    }
    if !m.num.isEmpty {
      pixel(String(m.num.suffix(16)), 48, 30, 12, 78)
      pixel("Hívás", 16, 59, 10, 32)
      pixel("Töröl", 80, 59, 10, 30)
    } else {
      if let a = m.logo {
        for y in 0..<21 {
          for x in 0..<78 where a[x + y / 8 * 78] & (1 << (y % 8)) != 0 { dot(x + 9, y + 16) }
        }
      } else {
        pixel(m.net, 48, 23, 11, 78)
      }
      let letters: [Character: [Int]] = [
        "M": [17, 27, 21, 21, 17, 17, 17], "e": [0, 0, 14, 17, 31, 16, 15],
        "n": [0, 0, 30, 17, 17, 17, 17], "ü": [10, 0, 17, 17, 17, 19, 13],
        "N": [17, 25, 25, 21, 19, 19, 17], "v": [0, 0, 17, 17, 17, 10, 4],
        "k": [16, 16, 18, 20, 24, 20, 18],
      ]
      for (start, label) in [(2, "Menü"), (65, "Nevek")] {
        for (j, c) in label.enumerated() {
          for (y, b) in letters[c]!.enumerated() {
            for i in 0..<5 where b & (16 >> i) != 0 { dot(start + j * 6 + i, 56 + y) }
          }
        }
      }
    }
  }
  override func draw(_ dirtyRect: NSRect) {
    if large {
      screen(bounds)
      return
    }
    let t = NSAffineTransform()
    t.scaleX(by: bounds.width / 200, yBy: bounds.height / 560)
    t.concat()
    let outer = shape([
      3, 194, 3, 111, 12, 38, 33, 13, 48, -1, 152, -1, 167, 13, 188, 38, 197, 111, 197, 194, 197,
      308, 194, 490, 190, 532, 188, 548, 180, 557, 162, 557, 134, 559, 66, 559, 38, 557, 20, 557,
      12, 548, 10, 532, 6, 490, 3, 308, 3, 194,
    ])
    metal(
      NSBezierPath(roundedRect: NSRect(x: 0, y: 121, width: 8, height: 65), xRadius: 3, yRadius: 3),
      pearl, 90)
    metal(outer, pearl, 0, 0x404039, 1.3)
    let inner = shape([
      6, 191, 6, 105, 19, 32, 36, 15, 51, 2, 149, 2, 164, 15, 181, 32, 194, 105, 194, 191, 194, 328,
      190, 482, 187, 530, 184, 545, 179, 552, 160, 554, 123, 556, 77, 556, 40, 554, 21, 552, 16,
      545, 13, 530, 10, 482, 6, 328, 6, 191,
    ])
    metal(inner, [0x86867c, 0xe4e1d7, 0xf5f2e7, 0xe0ded3, 0xc1bfb5, 0x86857b], 0, 0xfffdf1)
    metal(
      shape([
        38, 554, 44, 516, 46, 511, 60, 510, 83, 508, 117, 508, 140, 510, 154, 511, 156, 516, 162,
        554, 129, 556, 71, 556, 38, 554,
      ]), pearl, 90, 0x938e7d)
    let ring = shape([
      15, 194, 15, 118, 29, 39, 45, 17, 58, 8, 142, 8, 155, 17, 171, 39, 185, 118, 185, 194, 185,
      259, 179, 325, 171, 341, 150, 382, 50, 382, 29, 341, 21, 325, 15, 259, 15, 194,
    ])
    metal(ring, gold, 0, 0x655134, 1.4)
    let top = shape([
      27, 192, 27, 118, 42, 37, 54, 15, 81, 10, 119, 10, 146, 15, 158, 37, 173, 118, 173, 192, 173,
      236, 169, 283, 157, 301, 145, 321, 55, 321, 43, 301, 31, 283, 27, 236, 27, 192,
    ])
    metal(top, [0xcac8bf, 0xfbf9ee, 0xdddcd4, 0xacaea8], 70, 0x806130)
    for k in -1...1 {
      NSGraphicsContext.saveGraphicsState()
      let tx = NSAffineTransform()
      tx.translateX(by: 100 + CGFloat(k) * 27, yBy: k == 0 ? 20 : 28)
      tx.rotate(byDegrees: CGFloat(k) * 12)
      tx.scaleX(by: 1, yBy: k == 0 ? 1 : 0.76)
      tx.concat()
      metal(
        shape([-3, 4, -3, -1, 3, -1, 3, 4, 3, 23, 2, 49, 0, 57, -2, 49, -3, 23, -3, 4]),
        [0x0d0e0b, 0x514f46, 0x151410], 0, 0x807d72)
      for j in [13, 18, 23, 28, 33, 43] {
        shade(0xc9c6ba).setFill()
        NSRect(x: -2, y: j, width: 4, height: 1).fill()
      }
      NSGraphicsContext.restoreGraphicsState()
    }
    txt("NOKIA", 100, 100, 18, 0x343632, .black)
    metal(
      shape([
        27, 149, 27, 143, 173, 143, 173, 149, 175, 182, 175, 221, 171, 257, 166, 262, 34, 262, 29,
        257, 25, 221, 25, 182, 27, 149,
      ]), [0x575958, 0x94988f, 0x4a4b46], 90)
    screen(NSRect(x: 30, y: 154, width: 140, height: 99))
    for side in [-1, 1] {
      NSGraphicsContext.saveGraphicsState()
      let x = NSAffineTransform()
      x.translateX(by: 100, yBy: 0)
      x.scaleX(by: CGFloat(side), yBy: 1)
      x.concat()
      metal(
        shape([
          67, 272, 64, 292, 56, 303, 46, 305, 40, 296, 29, 289, 19, 285, 18, 274, 19, 273, 23, 272,
          41, 270, 53, 270, 67, 272,
        ]), pearl, 90)
      shade(0x424440).setFill()
      shape([57, 278, 55, 283, 52, 288, 48, 290, 51, 283, 52, 278, 57, 278]).fill()
      metal(
        shape([
          72, 328, 66, 346, 45, 358, 16, 362, 14, 358, 14, 356, 16, 352, 34, 343, 39, 335, 47, 322,
          55, 322, 63, 324, 72, 328,
        ]), pearl, 90)
      let line = NSBezierPath()
      line.move(to: NSPoint(x: 49, y: 341))
      line.curve(
        to: NSPoint(x: 60, y: 331), controlPoint1: NSPoint(x: 50, y: 336),
        controlPoint2: NSPoint(x: 56, y: 331))
      line.lineWidth = 3.5
      line.lineCapStyle = .round
      if side == 1 {
        let rr = NSAffineTransform()
        rr.translateX(by: 109, yBy: 0)
        rr.scaleX(by: -1, yBy: 1)
        line.transform(using: rr as AffineTransform)
      }
      shade(side == 1 ? 0xb52a20 : 0x16814d).setStroke()
      line.stroke()
      NSGraphicsContext.restoreGraphicsState()
    }
    for k in [0, 1] {
      NSGraphicsContext.saveGraphicsState()
      let tx = NSAffineTransform()
      tx.translateX(by: 100, yBy: k == 0 ? 311 : 322)
      tx.scaleX(by: 1, yBy: k == 0 ? 1 : -1)
      tx.concat()
      metal(
        shape([-33, 0, -31, -10, -14, -21, 0, -21, 14, -21, 31, -10, 33, 0, 30, 3, -30, 3, -33, 0]),
        pearl, 90)
      shade(0x383931).setFill()
      shape([
        -9, -5, -6, -8, -3, -11, 0, -14, 3, -11, 6, -8, 9, -5, 4, -7, 2, -8, 0, -8, -2, -8, -4, -7,
        -9, -5,
      ]).fill()
      NSGraphicsContext.restoreGraphicsState()
    }
    for i in 0..<12 {
      let col = CGFloat(i % 3 - 1)
      let row = CGFloat(i / 3)
      NSGraphicsContext.saveGraphicsState()
      let tx = NSAffineTransform()
      tx.translateX(
        by: 100 + col * (61 - row * 1.5), yBy: 389 + row * 32 - abs(col) * (12 - row * 1.7))
      tx.rotate(byDegrees: col * -21)
      tx.scaleX(by: col == 0 ? 1 : 0.86, yBy: 1)
      tx.concat()
      let key = shape([
        -29, -7, -28, -16, 28, -16, 29, -7, 28, 2, 16, 13, 0, 13, -16, 13, -28, 2, -29, -7,
      ])
      metal(key, [0xfffef9, 0xcac8bf, 0xe7e5dd, 0x938f86], 90, 0x454239, 1.4)
      txt(keys[i], -10, -1, 13)
      txt(letters[i], 7, -1, 9)
      NSGraphicsContext.restoreGraphicsState()
    }
  }
  override func mouseDown(with event: NSEvent) {
    guard !large, !suite.busy else { return }
    let p = convert(event.locationInWindow, from: nil)
    let x = p.x * 200 / bounds.width
    let y = p.y * 560 / bounds.height
    if y < 260 {
      hand.light.toggle()
      hand.draw()
      return
    }
    if y < 318 && abs(x - 100) > 34 {
      hand.key(x < 100 ? "Menu" : "Names")
      return
    }
    if y >= 318 && y < 365 && abs(x - 100) > 34 {
      hand.key(x < 100 ? "Dial" : "Clear")
      return
    }
    if y < 364 {
      hand.key("Names")
      return
    }
    for i in 0..<12 {
      let c = CGFloat(i % 3 - 1)
      let r = CGFloat(i / 3)
      if abs(x - (100 + c * (61 - r * 1.5))) < 27
        && abs(y - (389 + r * 32 - abs(c) * (12 - r * 1.7))) < 15
      {
        hand.key(keys[i])
        return
      }
    }
  }
}
let hand = Hand()
class Hand: NSObject {
  var signal = 0, battery = 0, net = "–", clock = "--:--", num = "", alarm = false, light = true,
    connected = false, logo: [UInt8]?
  var face = Face(), zoom = Face(), state = NSTextField(), toggle = NSButton(), timer: Timer?,
    link: Link?, ticks = 0
  func draw() {
    face.needsDisplay = true
    zoom.needsDisplay = true
  }
  func key(_ key: String) {
    switch key {
    case "Menu":
      if num.isEmpty {
        suite.show(0)
        return
      } else {
        keyDial()
      }
    case "Names":
      if num.isEmpty {
        suite.show(2)
        return
      } else {
        num.removeLast()
      }
    case "Clear": num = ""
    case "Dial": keyDial()
    default: if num.count < 20 { num += key }
    }
    draw()
  }
  func keyDial() {
    guard numberOK(num) else {
      suite.say("A tárcsázáshoz adj meg egy telefonszámot.")
      return
    }
    stop()
    suite.input.stringValue = num
    let b = NSButton()
    b.tag = 152
    suite.run(b)
  }
  func stop() {
    timer?.invalidate()
    timer = nil
    link?.close()
    link = nil
    connected = false
    toggle.title = "Élő nézet"
    draw()
  }
  @objc func toggleLive() {
    guard !suite.busy else { return }
    if link != nil {
      stop()
      suite.say("Leállítva • A kijelzőn az utolsó adatok láthatók.")
      return
    }
    suite.busy = true
    toggle.isEnabled = false
    defer {
      suite.busy = false
      toggle.isEnabled = true
    }
    suite.say("Kapcsolódás… Engedélyezd a Macet a Nokián.")
    win.displayIfNeeded()
    let l = Link()
    guard l.connect(14), l.frame(208, [4]) != nil else {
      l.close()
      suite.say("A telefon nem elérhető. Ellenőrizd a Bluetooth-kapcsolatot.")
      return
    }
    link = l
    connected = true
    ticks = 0
    toggle.title = "Leállítás"
    update()
    if connected {
      timer = Timer.scheduledTimer(withTimeInterval: 4, repeats: true) { [weak self] _ in
        guard let h = self, !suite.busy else { return }
        suite.busy = true
        defer { suite.busy = false }
        h.update()
      }
    }
  }
  func update() {
    guard let l = link else { return }
    guard let a = l.frame(10, [0, 1, 0, 0, 0]), a.count >= 12, a[3] == 1 else {
      stop()
      suite.say("Kapcsolat megszakadt. Az utolsó adatok láthatók.")
      return
    }
    let len = Int(a[11]) * 2
    net = "–"
    if a[8] > 1 {
      net = "Nincs hálózat"
    } else if len > 0 && 12 + len <= a.count {
      net = String(data: Data(a[12..<12 + len]), encoding: .utf16BigEndian) ?? "–"
    }
    var pct = "–"
    signal = 0
    battery = 0
    clock = "--:--"
    if let b = l.frame(10, [0, 1, 0, 11, 0, 2, 0, 0, 0]), b.count > 8, b[3] == 12, b[8] <= 100 {
      signal = a[8] <= 1 ? (Int(b[8]) * 7 + 50) / 100 : 0
      pct = "\(b[8])%"
    }
    if let b = l.frame(23, [0, 1, 0, 10, 2, 0]), b.count > 9, b[3] == 11, b[8] > 0, b[9] <= b[8] {
      battery = Int(b[9]) * 7 / Int(b[8])
    }
    if let c = l.frame(25, [0, 1, 0, 10, 0, 0]), c.count > 15, c[3] == 11 {
      clock = String(format: "%02d:%02d", c[14], c[15])
    }
    if ticks % 3 == 0 {
      if let z = l.frame(25, [0, 1, 0, 31, 1, 0]), z.count > 37, z[3] == 32 { alarm = z[37] != 1 }
      if let v = l.frame(10, [0, 1, 0, 35, 0, 0, 85, 85, 85]), valid(v) {
        logo = v[9] == 2 ? Array(v[26..<260]) : nil
      }
    }
    ticks += 1
    state.stringValue = "\(net)     •     Térerő \(pct)     •     Akku \(battery)/7"
    suite.say(
      "Élő Bluetooth-kapcsolat   •   "
        + DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium))
    draw()
  }
  @objc func lightSwitch() {
    light.toggle()
    draw()
  }
  @objc func undo() {
    if !num.isEmpty {
      num.removeLast()
      draw()
    }
  }
  func mount() {
    let p = suite.pane
    face = Face(frame: NSRect(x: 35, y: 24, width: 200, height: 560))
    p.addSubview(face)
    p.addSubview(field("Nokia 6310i", 328, 515, 470, 52, 31))
    p.addSubview(field("KÉSZENLÉTI KIJELZŐ", 329, 482, 430, 23, 12))
    zoom = Face(frame: NSRect(x: 329, y: 210, width: 384, height: 260))
    zoom.large = true
    p.addSubview(zoom)
    state = field(
      ticks == 0
        ? "A frissítéshez indítsd el az élő nézetet."
        : "Utolsó mérés    •    \(net)    •    Akku \(battery)/7", 329, 159, 490, 30, 15)
    p.addSubview(state)
    toggle = NSButton(title: "Élő nézet", target: self, action: #selector(toggleLive))
    let lamp = NSButton(title: "Világítás", target: self, action: #selector(lightSwitch))
    let del = NSButton(title: "⌫  Törlés", target: self, action: #selector(undo))
    for (i, b) in [toggle, lamp, del].enumerated() {
      b.frame = NSRect(x: 324 + 132 * i, y: 114, width: 130, height: 36)
      p.addSubview(b)
    }
    p.addSubview(
      field(
        "A készülék gombjaival tárcsázhatsz. A zöld gomb megerősítést kér, a piros törli a beírt számot.",
        329, 54, 407, 50, 13))
    suite.footer.frame = NSRect(x: 329, y: 6, width: 477, height: 45)
  }
}
