import AppKit

struct SavedTone: Codable, Equatable {
  let name: String
  let id: Int
  let response: Data
}
func collectTones(_ l: Link) throws -> [SavedTone] {
  guard let a = l.frame(31, [0, 1, 1, 7, 0, 0, 0, 2]), a.count >= 6, a[3] == 8, a[4] == 0,
    a[5] <= 10
  else { throw Issue("Nem olvasható a saját dallamok listája.") }
  var p = 6
  var list = [SavedTone]()
  for _ in 0..<Int(a[5]) {
    guard p + 8 <= a.count else { throw Issue("Hiányos lista.") }
    let size = Int(a[p]) * 256 + Int(a[p + 1])
    let n = Int(a[p + 6]) * 256 + Int(a[p + 7])
    guard n > 0, n <= 32, size >= 8 + n * 2, p + size <= a.count,
      let name = String(data: Data(a[(p + 8)..<(p + 8 + 2 * n)]), encoding: .utf16BigEndian)
    else { throw Issue("Hibás dallamnév.") }
    let hi = a[p + 2]
    let lo = a[p + 3]
    let start = 8 + 2 * n
    guard let b = l.frame(31, [0, 1, 1, 18, hi, lo]), b.count > start + 5, b[3] == 19, b[4] == hi,
      b[5] == lo, Int(b[7]) == n, Array(b[8..<start]) == Array(a[p + 8..<p + 8 + 2 * n]),
      b.suffix(2).elementsEqual([7, 11])
    else { throw Issue("Nem menthető a teljes dallam • " + name) }
    list.append(SavedTone(name: name, id: Int(hi) * 256 + Int(lo), response: Data(b.dropFirst(3))))
    p += size
  }
  return list
}
func saveTones(_ tones: [SavedTone], _ url: URL) throws {
  let d = try JSONEncoder().encode(tones)
  try d.write(to: url, options: .withoutOverwriting)
  let restored = try JSONDecoder().decode([SavedTone].self, from: Data(contentsOf: url))
  guard restored == tones else { throw Issue("A mentés nem ellenőrizhető.") }
}
extension Suite {
  func clearTones() {
    link(14) { l in
      do {
        let tones = try collectTones(l)
        guard !tones.isEmpty else {
          say("Nincs törölhető saját csengőhang.")
          return
        }
        let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(
          "NokiaSuite/Csengőhang-mentések")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(
          "6310i-" + stamp().replacingOccurrences(of: ":", with: "-") + ".json")
        try saveTones(tones, url)
        let a = NSAlert()
        a.alertStyle = .warning
        a.messageText = "Törlöd az összes saját csengőhangot a Nokiáról?"
        a.informativeText =
          "Érintett dallamok (\(tones.count))\n" + tones.map { $0.name }.joined(separator: "\n")
          + "\n\nA gyári hangok megmaradnak. A törlés nem vonható vissza. A nyers mentés automatikusan nem tölthető vissza.\n\n"
          + url.path
        a.addButton(withTitle: "Mégse")
        a.addButton(withTitle: "Összes saját dallam törlése").hasDestructiveAction = true
        guard a.runModal() == .alertSecondButtonReturn else {
          say("Törlés megszakítva. Mentés • " + url.lastPathComponent)
          return
        }
        guard try collectTones(l) == tones else {
          say("Megváltozott a lista, nem töröltem.")
          return
        }
        let ack = l.frame(31, [0, 1, 1, 16, 127, 254])
        let after = userRings(l)
        let ok = after?.isEmpty == true && (ack?.count ?? 0) >= 4 && ack?[3] == 17
        let result = NSAlert()
        result.messageText = ok ? "A saját dallamok listája üres." : "A törlés nem igazolt."
        result.informativeText =
          (ok
            ? "A telefon visszaigazolta a törlést."
            : "Ellenőrizd a Saját dallamok listáját újrapróbálás előtt.") + "\n\nMentés • "
          + url.path
        say(result.messageText)
        result.runModal()
      } catch { say("Nem történt törlés. " + error.localizedDescription) }
    }
  }
}
