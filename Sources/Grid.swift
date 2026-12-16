import AppKit

extension Grid {
  func put(_ x: Int, _ y: Int, _ on: Bool = true) {
    guard (0..<78).contains(x), (0..<21).contains(y) else { return }
    let i = index(x, y)
    let m: UInt8 = 1 << (y % 8)
    if on { bits[i] |= m } else { bits[i] &= ~m }
  }
  func shape(_ e: NSEvent, _ start: Bool) {
    let p = convert(e.locationInWindow, from: nil)
    guard bounds.contains(p) else { return }
    let x = Int(p.x / 10)
    let y = Int(p.y / 10)
    if start {
      save()
      sx = x
      sy = y
      base = bits
    }
    if tool == 4 {
      if !start { return }
      let val = bit(x, y)
      var q = [(x, y)]
      while let (i, j) = q.popLast() {
        if (0..<78).contains(i), (0..<21).contains(j), bit(i, j) == val {
          put(i, j, !val)
          q += [(i + 1, j), (i - 1, j), (i, j - 1), (i, j + 1)]
        }
      }
      return
    }
    bits = base
    let dx = x - sx
    let dy = y - sy
    let n = max(1, abs(dx), abs(dy))
    if tool == 1 { for k in 0...n { put(sx + dx * k / n, sy + dy * k / n) } }
    if tool == 2 {
      for i in min(x, sx)...max(x, sx) {
        put(i, y)
        put(i, sy)
      }
      for j in min(y, sy)...max(y, sy) {
        put(x, j)
        put(sx, j)
      }
    }
    if tool == 3 {
      for k in 0...360 {
        let t = Double(k) * Double.pi / 180
        put(
          sx + Int((Double(dx) * (1 + cos(t)) / 2).rounded()),
          sy + Int((Double(dy) * (1 + sin(t)) / 2).rounded()))
      }
    }
  }
  func transform(_ id: Int) {
    save()
    let g = Grid(frame: .zero)
    g.bits = bits
    for y in 0..<21 {
      for x in 0..<78 {
        put(x, y, id == 105 ? !g.bit(x, y) : g.bit(77 - x, id == 107 ? 20 - y : y))
      }
    }
  }
  func caption(_ s: String) {
    guard !s.isEmpty else { return }
    let r = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: 78, pixelsHigh: 21, bitsPerSample: 8, samplesPerPixel: 4,
      hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
    NSColor.white.setFill()
    NSRect(x: 0, y: 0, width: 78, height: 21).fill()
    let f = NSFont.monospacedSystemFont(
      ofSize: max(7, min(16, 123 / CGFloat(s.count))), weight: .bold)
    let a: NSAttributedString = NSAttributedString(
      string: s, attributes: [.font: f, .foregroundColor: NSColor.black])
    a.draw(at: NSPoint(x: (78 - a.size().width) / 2, y: (21 - a.size().height) / 2))
    NSGraphicsContext.restoreGraphicsState()
    save()
    bits = decode(r)
  }
}
