import AVFoundation
import AppKit
import UniformTypeIdentifiers

struct Entry: Codable { var name: String, number: String, source: String }
struct Archive: Codable {
  var contacts = [Entry](), sms = [String](), network = [String](), battery = [String](),
    logos = [[UInt8]](), tones = [String]()
  var tone = "Demo:d=8,o=5,b=125:c,e,g,p,4c6"
  var bits = [UInt8](repeating: 0, count: 234)
}
let stamp = { ISO8601DateFormatter().string(from: Date()) }
func ucs(_ s: String) -> String { s.utf16.map { String(format: "%04X", $0) }.joined() }
func plain(_ s: String) -> String {
  guard s.count % 4 == 0 else { return s }
  var a = [UInt16]()
  var b = s[...]
  while !b.isEmpty {
    guard let n = UInt16(b.prefix(4), radix: 16) else { return s }
    a.append(n)
    b = b.dropFirst(4)
  }
  return String(decoding: a, as: UTF16.self)
}
func numberOK(_ s: String) -> Bool {
  s.range(of: "^\\+?[0-9]{3,20}$", options: .regularExpression) != nil
}
func pdu(_ number: String, _ text: String) -> String? {
  guard numberOK(number), !text.isEmpty, text.utf16.count <= 70,
    text.unicodeScalars.allSatisfy({ $0.value < 65536 })
  else { return nil }
  var d = Array(number.filter { $0.isNumber })
  var r = "000100" + String(format: "%02X", d.count) + (number.hasPrefix("+") ? "91" : "81")
  if d.count % 2 == 1 { d.append("F") }
  for i in stride(from: 0, to: d.count, by: 2) { r += String(d[i + 1]) + String(d[i]) }
  return r + "0008" + String(format: "%02X", text.utf16.count * 2) + ucs(text)
}
extension Link {
  func raw(_ q: String, _ timeout: Double = 6) -> String? {
    guard send(Array((q + "\r").utf8)) else { return nil }
    wait(timeout) {
      let s = String(decoding: bytes, as: UTF8.self)
      return s.hasSuffix("OK\r\n") || s.hasSuffix("ERROR\r\n") || s.contains("+CMS ERROR:")
        || s.contains("+CME ERROR:")
    }
    let s = String(decoding: bytes, as: UTF8.self)
    guard s.hasSuffix("OK\r\n") else { return nil }
    return s.replacingOccurrences(of: "\r\r\n", with: "\r\n").components(separatedBy: "\r\n").filter
    { $0 != "OK" && $0 != q }.joined(separator: "\n").trimmingCharacters(
      in: .whitespacesAndNewlines)
  }
  func book(_ store: String) -> [Entry]? {
    guard let old = raw("AT+CPBS?")?.components(separatedBy: "\"").dropFirst().first,
      let cs = raw("AT+CSCS?")?.components(separatedBy: "\"").dropFirst().first,
      ["SM", "ME", "DC", "MC", "RC", "FD"].contains(old),
      ["UCS2", "GSM", "PCCP437", "PCDN", "IRA", "8859-1", "HEX"].contains(cs)
    else { return nil }
    defer {
      _ = raw("AT+CSCS=\"\(cs)\"")
      _ = raw("AT+CPBS=\"\(old)\"")
    }
    guard raw("AT+CPBS=\"\(store)\"") != nil,
      let usage = raw("AT+CPBS?")?.components(separatedBy: ","), usage.count >= 3,
      let used = Int(usage[1]), let max = Int(usage[2]), max > 0, max <= 2000
    else { return nil }
    if used == 0 { return [] }
    guard raw("AT+CSCS=\"UCS2\"") != nil else { return nil }
    var result = [Entry]()
    for start in stride(from: 1, through: max, by: 25) {
      let end = min(start + 24, max)
      if let s = raw("AT+CPBR=\(start),\(end)", 10) {
        for line in s.components(separatedBy: "\n") where line.contains("+CPBR:") {
          let a = line.components(separatedBy: "\"")
          if a.count >= 4 { result.append(Entry(name: plain(a[3]), number: a[1], source: store)) }
        }
      }
      if result.count >= used { break }
    }
    return result.count >= used ? result : nil
  }
  func messages() -> [String]? {
    guard let mode = raw("AT+CMGF?")?.last, ["0", "1"].contains(mode),
      let cs = raw("AT+CSCS?")?.components(separatedBy: "\"").dropFirst().first,
      ["UCS2", "GSM", "PCCP437", "PCDN", "IRA", "8859-1", "HEX"].contains(cs)
    else { return nil }
    defer {
      _ = raw("AT+CSCS=\"\(cs)\"")
      _ = raw("AT+CMGF=\(mode)")
    }
    guard raw("AT+CMGF=1") != nil, raw("AT+CSCS=\"UCS2\"") != nil else { return nil }
    var out = [String]()
    for group in ["REC READ", "STO SENT"] {
      guard let s = raw("AT+CMGL=\"\(group)\"", 25) else { return nil }
      for block in s.components(separatedBy: "+CMGL: ").dropFirst() {
        let lines = block.components(separatedBy: "\n")
        let h = lines[0].components(separatedBy: "\"")
        let body = lines.dropFirst().map {
          plain($0.trimmingCharacters(in: .whitespacesAndNewlines))
        }.joined(separator: "\n")
        out.append(
          (group == "REC READ" ? "← " : "→ ") + (h.count > 3 ? h[3] : "") + "   "
            + (h.count > 7 ? h[7] : "") + "\n" + body)
      }
    }
    return out
  }
  func sendSMS(_ packet: String) -> Bool {
    guard let mode = raw("AT+CMGF?")?.last, ["0", "1"].contains(mode), raw("AT+CMGF=0") != nil
    else { return false }
    defer { _ = raw("AT+CMGF=\(mode)") }
    guard send(Array("AT+CMGS=\(packet.count/2-1)\r".utf8)) else { return false }
    wait(6) { bytes.contains(62) }
    guard bytes.contains(62) else {
      _ = send([27])
      return false
    }
    guard send(Array(packet.utf8) + [26]) else { return false }
    wait(50) {
      let s = String(decoding: bytes, as: UTF8.self)
      return s.hasSuffix("OK\r\n") || s.contains("ERROR")
    }
    return String(decoding: bytes, as: UTF8.self).contains("+CMGS:")
  }
}
func makeTone(_ s: String) -> Data? {
  let a = s.lowercased().components(separatedBy: ":")
  guard a.count == 3, a[2].count < 3000 else { return nil }
  var opts = ["d": 4, "b": 120, "o": 5]
  for pair in a[1].split(separator: ",") {
    let v = pair.split(separator: "=")
    if v.count == 2 { opts[String(v[0])] = Int(v[1]) }
  }
  guard let bpm = opts["b"], (25...900).contains(bpm) else { return nil }
  var pcm = Data()
  for token in a[2].split(separator: ",") {
    var t = token.trimmingCharacters(in: .whitespacesAndNewlines)
    let dotted = t.contains(".")
    t = t.replacingOccurrences(of: ".", with: "")
    let d = t.prefix(while: { $0.isNumber })
    t = String(t.dropFirst(d.count))
    let len = Int(d) ?? opts["d"] ?? 4
    guard (1...64).contains(len), let c = t.first,
      let sem = ["c": 0, "d": 2, "e": 4, "f": 5, "g": 7, "a": 9, "b": 11, "p": 0][String(c)]
    else { return nil }
    t.removeFirst()
    let sharp = t.hasPrefix("#")
    if sharp { t.removeFirst() }
    let oct = Int(t) ?? opts["o"] ?? 5
    guard (2...8).contains(oct), t.isEmpty || Int(t) != nil else { return nil }
    let freq = 440 * pow(2, Double((oct - 4) * 12 + sem - 9 + (sharp ? 1 : 0)) / 12)
    let n = Int(22050.0 * 240.0 / Double(bpm * len) * (dotted ? 1.5 : 1))
    if pcm.count + 2 * n > 5_292_000 { return nil }
    for i in 0..<n {
      var x: Int16 =
        (i > n * 9 / 10 || c == "p")
        ? 0 : (sin(2 * Double.pi * freq * Double(i) / 22050) > 0 ? 3800 : -3800)
      withUnsafeBytes(of: &x) { pcm.append(contentsOf: $0) }
    }
  }
  guard !pcm.isEmpty else { return nil }
  var w = Data("RIFF".utf8)
  func put(_ v: Int, _ size: Int) {
    for i in 0..<size { w.append(UInt8(truncatingIfNeeded: v >> (i * 8))) }
  }
  put(36 + pcm.count, 4)
  w += Data("WAVEfmt ".utf8)
  for (v, n) in [(16, 4), (1, 2), (1, 2), (22050, 4), (44100, 4), (2, 2), (16, 2)] { put(v, n) }
  w += Data("data".utf8)
  put(pcm.count, 4)
  return w + pcm
}
