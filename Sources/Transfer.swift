import AppKit
import UniformTypeIdentifiers

struct Issue: LocalizedError {
  let why: String
  init(_ s: String) { why = s }
  var errorDescription: String? { why }
}
func encodeRing(_ source: String) throws -> (String, [UInt8]) {
  let parts = source.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: ":")
  guard parts.count == 3,
    parts[0].range(of: "^[A-Za-z0-9 _-]{1,15}$", options: .regularExpression) != nil
  else { throw Issue("A dallam neve 1–15 ékezet nélküli betű, szám, szóköz, - vagy _ lehet.") }
  let name = parts[0].trimmingCharacters(in: .whitespaces)
  guard !name.isEmpty else { throw Issue("Adj nevet a dallamnak.") }
  var opts = ["d": 4, "o": 5, "b": 120]
  for s in parts[1].lowercased().replacingOccurrences(of: " ", with: "").split(separator: ",") {
    let p = s.split(separator: "=")
    guard p.count == 2, opts[String(p[0])] != nil, let n = Int(p[1]) else {
      throw Issue("Hibás RTTTL-beállítás.")
    }
    opts[String(p[0])] = n
  }
  let bpm = opts["b"]!
  guard (25...900).contains(bpm) else { throw Issue("Hibás tempó.") }
  var body: [UInt8] = [2, 252, 9, 0, 10, 1]
  let notes = parts[2].lowercased().components(separatedBy: ",")
  guard notes.count <= 100 else { throw Issue("Legfeljebb 100 hangot adj meg.") }
  var previous: UInt8 = 0
  for token in notes {
    var t = token.trimmingCharacters(in: .whitespacesAndNewlines)
    let d = t.prefix(while: { $0.isNumber })
    t = String(t.dropFirst(d.count))
    let len = d.isEmpty ? opts["d"]! : Int(d) ?? 0
    guard [1, 2, 4, 8, 16, 32].contains(len), let c = t.first,
      let n = ["c": 0, "d": 2, "e": 4, "f": 5, "g": 7, "a": 9, "b": 11, "p": 0][String(c)]
    else { throw Issue("Hibás hang • " + token) }
    t.removeFirst()
    let sharp = t.hasPrefix("#")
    if sharp { t.removeFirst() }
    let dot = t.contains(".")
    t = t.replacingOccurrences(of: ".", with: "")
    let oct = t.isEmpty ? opts["o"]! : Int(t) ?? 0
    guard (4...7).contains(oct), !sharp || "cdfga".contains(c) else {
      throw Issue("4–7. oktáv és szabványos félhang szükséges.")
    }
    let pitch: UInt8 = c == "p" ? 64 : UInt8(114 + 12 * (oct - 4) + n + (sharp ? 1 : 0))
    var ticks = (dot ? 45000 : 30000) / (bpm * len)
    guard ticks >= 2 else { throw Issue("Túl rövid hang. Csökkentsd a tempót.") }
    if pitch != 64 {
      body += [64, 1]
      ticks -= 1
      if previous == pitch && ticks > 1 {
        body += [64, 1]
        ticks -= 1
      }
    }
    previous = pitch
    while ticks > 0 {
      let chunk = min(125, ticks)
      body += [pitch, UInt8(chunk)]
      ticks -= chunk
    }
  }
  body += [64, 125, 64, 92, 10, 254, 64, 32, 64, 125, 64, 55, 10, 254, 10, 10, 64, 50, 7, 11]
  guard body.count <= 254 else { throw Issue("A dallam túl hosszú. Rövidítsd a hangsort.") }
  var frame: [UInt8] = [0, 1, 1, 14, 127, 255, 254, UInt8(name.utf16.count)]
  frame += name.utf8.flatMap { [UInt8(0), $0] }
  frame += [1, UInt8(body.count + 1), 0]
  frame += body
  return (name, frame)
}
func userRings(_ l: Link) -> [String]? {
  guard let a = l.frame(31, [0, 1, 1, 7, 0, 0, 0, 2]), a.count >= 6, a[3] == 8 else { return nil }
  func n(_ i: Int) -> Int { Int(a[i]) * 256 + Int(a[i + 1]) }
  var p = 6
  var list = [String]()
  for _ in 0..<n(4) {
    guard p + 8 <= a.count, n(p) >= 8, p + n(p) <= a.count, 8 + n(p + 6) * 2 <= n(p),
      let s = String(data: Data(a[(p + 8)..<(p + 8 + n(p + 6) * 2)]), encoding: .utf16BigEndian)
    else { return nil }
    list.append(s.trimmingCharacters(in: .controlCharacters))
    p += n(p)
  }
  return list
}
func smartTone(_ source: String) throws -> (String, [UInt8]) {
  let parts = source.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: ":")
  guard parts.count == 3,
    parts[0].range(of: "^[A-Za-z0-9 _-]{1,15}$", options: .regularExpression) != nil
  else { throw Issue("A dallam neve 1–15 ékezet nélküli betű, szám, szóköz, - vagy _ lehet.") }
  let name = parts[0].trimmingCharacters(in: .whitespaces)
  guard !name.isEmpty else { throw Issue("Adj nevet a dallamnak.") }
  var opts = ["d": 4, "o": 5, "b": 120]
  for s in parts[1].lowercased().replacingOccurrences(of: " ", with: "").split(separator: ",") {
    let p = s.split(separator: "=")
    guard p.count == 2, opts[String(p[0])] != nil, let n = Int(p[1]) else {
      throw Issue("Hibás RTTTL-beállítás.")
    }
    opts[String(p[0])] = n
  }
  let bpm = opts["b"]!
  guard (25...900).contains(bpm) else { throw Issue("Hibás tempó.") }
  let speeds = [
    25, 28, 31, 35, 40, 45, 50, 56, 63, 70, 80, 90, 100, 112, 125, 140, 160, 180, 200, 225, 250,
    285, 320, 355, 400, 450, 500, 565, 635, 715, 800, 900,
  ]
  let title = String(name.prefix(10))
  var bits = [UInt8]()
  func put(_ v: Int, _ size: Int) {
    for shift in (0..<size).reversed() { bits.append(UInt8((v >> shift) & 1)) }
  }
  put(2, 8)
  put(74, 8)
  put(29, 7)
  put(1, 3)
  put(title.utf8.count, 4)
  for c in title.utf8 { put(Int(c), 8) }
  put(1, 8)
  put(0, 5)
  put(5, 4)
  let mark = bits.count
  put(0, 8)
  var count = 0
  var scale = 0
  let notes = parts[2].lowercased().components(separatedBy: ",")
  guard notes.count <= 100 else { throw Issue("Legfeljebb 100 hangot adj meg.") }
  for token in notes {
    var t = token.trimmingCharacters(in: .whitespacesAndNewlines)
    let d = t.prefix(while: { $0.isNumber })
    t = String(t.dropFirst(d.count))
    let len = d.isEmpty ? opts["d"]! : Int(d) ?? 0
    guard [1, 2, 4, 8, 16, 32].contains(len), let c = t.first,
      let n = ["c": 0, "d": 2, "e": 4, "f": 5, "g": 7, "a": 9, "b": 11, "p": 0][String(c)]
    else { throw Issue("Hibás hang • " + token) }
    t.removeFirst()
    let sharp = t.hasPrefix("#")
    if sharp { t.removeFirst() }
    let dot = t.contains(".")
    t = t.replacingOccurrences(of: ".", with: "")
    let oct = t.isEmpty ? opts["o"]! : Int(t) ?? 0
    guard (4...7).contains(oct), !sharp || "cdfga".contains(c) else {
      throw Issue("4–7. oktáv és szabványos félhang szükséges.")
    }
    if c == "p" && count == 0 { continue }
    if c != "p" && oct != scale {
      put(2, 3)
      put(oct - 4, 2)
      scale = oct
      count += 1
      if count == 1 {
        put(3, 3)
        put(0, 2)
        put(4, 3)
        put(speeds.firstIndex(where: { $0 >= bpm })!, 5)
        count += 2
      }
    }
    put(1, 3)
    put(c == "p" ? 0 : n + 1 + (sharp ? 1 : 0), 4)
    put(len.trailingZeroBitCount, 3)
    put(dot ? 1 : 0, 2)
    count += 1
  }
  guard count > 0 else { throw Issue("A dallam csak szüneteket tartalmaz.") }
  for i in 0..<8 { bits[mark + i] = UInt8((count >> (7 - i)) & 1) }
  while bits.count % 8 != 0 { bits.append(0) }
  put(0, 8)
  let bytes = stride(from: 0, to: bits.count, by: 8).map { i in
    bits[i..<i + 8].reduce(UInt8(0)) { ($0 << 1) | $1 }
  }
  guard bytes.count <= 200 else { throw Issue("Túl hosszú a dallam. Rövidítsd a hangsort.") }
  return (title, bytes)
}
func smartFrame(_ body: [UInt8], _ id: UInt8) -> [UInt8] {
  let payload: [UInt8] = [id, 1, 0, 13, 0, 0, 0, 0, 0, 0, UInt8(body.count)] + body
  return [25, 0, 16, 0, 0, UInt8(payload.count)] + payload
}
extension Suite {
  func uploadTone() throws {
    let (name, body) = try smartTone(output.string)
    guard
      ask(
        "Csengőhang küldése • " + name,
        "Bluetooth-on küldöm, SMS nélkül. A telefonon válaszd a Mentés lehetőséget. A név legfeljebb 10 karakter. A küldés után itt külön ellenőrizheted a mentést."
      )
    else { return }
    var sent = false
    link(14) { l in
      guard let list = userRings(l) else {
        say("Nem olvasható a dallamlista. Nem küldtem hangot.")
        return
      }
      guard !list.contains(where: { $0.lowercased() == name.lowercased() }) else {
        say("Már létezik ilyen név: " + name + ". Nem küldtem újra.")
        return
      }
      guard let a = l.frame(219, [0, 1, 1, 1, 0, 0, 0, 255, 6, 225, 0, 255, 6, 225]), a.count >= 16,
        a[3] == 2, a[15] == 174
      else {
        say("A Nokia csengőhang-fogadó szolgáltatása nem érhető el.")
        return
      }
      guard l.send(smartFrame(body, a[15])) else {
        say("A Bluetooth-küldés nem igazolt. Ellenőrizd a telefont.")
        return
      }
      sent = true
      RunLoop.current.run(until: Date(timeIntervalSinceNow: 1.2))
      _ = l.frame(10, [0, 1, 0, 0, 0])
    }
    guard sent else { return }
    let a = NSAlert()
    a.messageText = "Mentsd el a Nokián • " + name
    a.informativeText =
      "A 6310i kijelzőjén válaszd a Mentés lehetőséget. Ha elkészült, kattints az Ellenőrzés gombra. A program csak a listát olvassa vissza."
    a.addButton(withTitle: "Ellenőrzés")
    a.addButton(withTitle: "Később")
    guard a.runModal() == .alertFirstButtonReturn else {
      say("Küldés megtörtént. Ellenőrzés később a Saját dallamok gombbal.")
      return
    }
    link(14) { l in
      guard let list = userRings(l) else {
        say("Nem olvasható a lista. Ellenőrizd a Saját dallamok gombbal.")
        return
      }
      if list.contains(where: { $0.lowercased() == name.lowercased() }) {
        say(name + " • Mentve és visszaolvasva a saját dallamok között.")
      } else {
        say(
          "A listában még nincs ilyen név: " + name
            + ". Ellenőrizd a telefonos mentést, majd a Saját dallamok listáját.")
      }
    }
  }
}
func descriptor(_ manifest: String, _ file: String, _ size: Int, _ jad: String?) throws -> String {
  func fields(_ text: String) throws -> [String: String] {
    var d = [String: String]()
    for l in text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(
      of: "\n ", with: ""
    ).components(separatedBy: "\n") {
      if l.isEmpty && !d.isEmpty { break }
      guard let i = l.firstIndex(of: ":") else { continue }
      let k = String(l[..<i])
      if d[k] != nil { throw Issue("Ismételt mező • " + k) }
      d[k] = String(l[l.index(after: i)...]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    return d
  }
  let m = try fields(manifest)
  let j = try fields(jad ?? "")
  var result = [String]()
  for k in [
    "MIDlet-Name", "MIDlet-Version", "MIDlet-Vendor", "MIDlet-1", "MicroEdition-Profile",
    "MicroEdition-Configuration",
  ] {
    guard let v = m[k], !v.isEmpty else { throw Issue("Hiányzik a JAR-ból • " + k) }
    if let val = j[k], val != v { throw Issue("Eltérő JAD és JAR mező • " + k) }
    result.append(k + ": " + v)
  }
  guard m["MicroEdition-Profile"] == "MIDP-1.0", m["MicroEdition-Configuration"] == "CLDC-1.0"
  else { throw Issue("A 6310i-hez MIDP-1.0 és CLDC-1.0 csomagot válassz.") }
  guard file.range(of: "^[A-Za-z0-9._-]+[.][Jj][Aa][Rr]$", options: .regularExpression) != nil
  else { throw Issue("A JAR fájlneve legyen egyszerű, szóköz nélkül.") }
  if jad != nil {
    guard Int(j["MIDlet-Jar-Size"] ?? "") == size else {
      throw Issue("A JAD méretadata eltér a JAR fájlméretétől.")
    }
    guard j["MIDlet-Jar-URL"]?.components(separatedBy: "/").last == file else {
      throw Issue("A JAD másik JAR fájlra mutat.")
    }
  }
  result += ["MIDlet-Jar-URL: " + file, "MIDlet-Jar-Size: " + String(size)]
  for k in j.keys.sorted() where m[k] == nil && k != "MIDlet-Jar-URL" && k != "MIDlet-Jar-Size" {
    result.append(k + ": " + j[k]!)
  }
  return result.joined(separator: "\r\n") + "\r\n"
}
extension Suite {
  func java() throws {
    let p = NSOpenPanel()
    p.allowedContentTypes = ["jar", "jad"].compactMap { UTType(filenameExtension: $0) }
    p.allowsMultipleSelection = true
    guard p.runModal() == .OK else { return }
    guard let u = p.urls.first(where: { $0.pathExtension.lowercased() == "jar" }),
      p.urls.count <= 2, p.urls.filter({ $0.pathExtension.lowercased() == "jar" }).count == 1
    else { throw Issue("Válassz egy JAR-t, és ha van, a hozzá tartozó JAD-ot is.") }
    let n = try u.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
    guard n > 0, n <= 30 * 1024 else {
      throw Issue("A Nokia 6310i legfeljebb 30 kB-os alkalmazást fogad.")
    }
    var jad: String?
    if let j = p.urls.first(where: { $0.pathExtension.lowercased() == "jad" }) {
      guard (try j.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) < 65536 else {
        throw Issue("Túl nagy JAD.")
      }
      jad = try String(contentsOf: j, encoding: .utf8)
    }
    let z = Process()
    let pipe = Pipe()
    z.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
    z.arguments = ["-p", u.path, "META-INF/MANIFEST.MF"]
    z.standardOutput = pipe
    z.standardError = FileHandle.nullDevice
    try z.run()
    let bytes = pipe.fileHandleForReading.readData(ofLength: 65537)
    if bytes.count > 65536 {
      z.terminate()
      throw Issue("Túl nagy manifest.")
    }
    z.waitUntilExit()
    guard z.terminationStatus == 0, let mf = String(data: bytes, encoding: .utf8) else {
      throw Issue("A JAR manifest nem olvasható.")
    }
    let text = try descriptor(mf, u.lastPathComponent, n, jad)
    output.string =
      "Fájl   " + u.lastPathComponent + "\n\n" + text
      + "\nA felsorolt alapmezők rendben vannak. A telefonos futás nincs igazolva."
    if jad == nil {
      try file("jad", u.deletingPathExtension().lastPathComponent, Data(text.utf8))
    } else {
      say("A JAR és a JAD összevetése sikerült.")
    }
  }
}
