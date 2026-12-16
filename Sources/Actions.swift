import AVFoundation
import AppKit
import Contacts

extension Suite {
  func diagnostics() {
    link(1) { l in
      let model = l.at("AT+CGMM")
      let firm = l.at("AT+CGMR")
      let bat = l.at("AT+CBC")
      let net = l.at("AT+COPS?")
      let sig = l.at("AT+CSQ")
      let pb = l.at("AT+CPBS?")
      let sms = l.at("AT+CPMS?")
      op = net.components(separatedBy: "\"").dropFirst().first ?? "–"
      let db =
        sig.components(separatedBy: ": ").last?.split(separator: ",").first.flatMap { Int($0) }
        ?? 99
      signal = db < 32 ? "\(db)/31" : "–"
      let level = db < 32 ? "\(db==0 ? "≤":db==31 ? "≥":"")\(db*2-113) dBm" : "–"
      report =
        "\(model)    \(firm)\n\nHálózat     \(op)\nJelszint    \(signal)    \(level)\nAkku AT     \(bat)  (modemadat)\nNévjegyek   \(pb)\nSMS-tárak   \(sms)\n\nBluetooth   RFCOMM 1 • \(stamp())"
      data.battery.append(stamp() + ",AT," + bat.replacingOccurrences(of: ",", with: "/"))
      output.string = report
      say("Modemadatok frissítve.")
    }
  }
  func nokia(_ id: Int) {
    var time = [UInt8]()
    if id == 162 {
      guard
        input.stringValue.range(of: "^([01][0-9]|2[0-3]):[0-5][0-9]$", options: .regularExpression)
          != nil
      else {
        say("Az idő formátuma HH:mm")
        return
      }
      time = input.stringValue.split(separator: ":").compactMap { UInt8($0) }
      guard ask("Ébresztés beállítása?", input.stringValue + " • Felülírja a korábbi ébresztést.")
      else { return }
    }
    if id == 161 && !ask("Beállítod a Nokia óráját?", "A Mac helyi ideje kerül a telefonra.") {
      return
    }
    link(14) { l in
      if id == 161 {
        let c = Calendar(identifier: .gregorian).dateComponents(
          [.year, .month, .day, .hour, .minute, .second], from: Date())
        let y = c.year!
        let q = [
          0, 1, 0, 1, 0, 1, 1, 12, 1, 3, y / 256, y % 256, c.month!, c.day!, c.hour!, c.minute!,
          c.second!, 0,
        ].map { UInt8($0) }
        _ = l.frame(25, q)
      }
      if id == 162 {
        _ = l.frame(25, [0, 1, 0, 17, 0, 1, 1, 12, 2, 1, 0, 0, 0, 0] + time + [0, 0, 0])
      }
      let b = l.frame(23, [0, 1, 0, 10, 2, 0]) ?? []
      let c = l.frame(25, [0, 1, 0, 10, 0, 0]) ?? []
      let a = l.frame(25, [0, 1, 0, 31, 1, 0]) ?? []
      bars = "–"
      clock = "–"
      if b.count >= 10, b[3] == 11, b[8] > 0, b[9] <= b[8] {
        bars = "\(b[9])/\(b[8])"
        data.battery.append(stamp() + ",PhoNet," + bars)
      }
      if c.count > 16, c[3] == 11 {
        clock = String(
          format: "%04d.%02d.%02d. %02d:%02d", Int(c[10]) * 256 + Int(c[11]), c[12], c[13], c[14],
          c[15])
      }
      var alarm = "–"
      if a.count > 37, a[3] == 32 {
        if a[37] == 1 {
          alarm = "Kikapcsolva"
        } else if let z = l.frame(25, [0, 1, 0, 25, 0, 2]), z.count > 15, z[3] == 26 {
          alarm = String(format: "%02d:%02d", z[14], z[15])
        }
      }
      if id == 7, let x = l.frame(10, [0, 1, 0, 35, 0, 0, 85, 85, 85]), valid(x) {
        phoneLogo = nil
        if x[9] == 2 {
          let g = Grid(frame: .zero)
          g.bits = Array(x[26..<260])
          if let png = g.png() { phoneLogo = NSImage(data: png) }
        }
      }
      report =
        report.components(separatedBy: "\n\nPhoNet").first!
        + "\n\nPhoNet      \(stamp())\nAkku        \(bars) pálcika\nÓra         \(clock)\nÉbresztés   \(alarm)"
      output.string = report
      say(
        id > 160
          ? "Ellenőrizd a visszaolvasott időt és az ébresztést."
          : "Nokia-adatok frissítve. A – hiányzó adatot jelent.")
    }
  }
  func readAll(_ id: Int) {
    var log = [String]()
    link(1) { l in
      for store in ["ME", "SM"] where id == 80 || id == (store == "ME" ? 20 : 21) {
        if let c = l.book(store) {
          data.contacts.removeAll { $0.source == store }
          data.contacts += c
          log.append("\(store) • \(c.count)")
        } else {
          log.append(store + " • hiányos, nem cseréltem le")
        }
      }
      if id == 40 || id == 80 {
        if let msgs = l.messages() {
          data.sms = msgs
          log.append("SMS • \(msgs.count)")
        } else {
          log.append("SMS • nem elérhető")
        }
      }
      if page == 2 {
        filter()
      } else if page == 3 {
        output.string = data.sms.joined(separator: "\n\n")
      } else {
        output.string = summary()
      }
      say(log.joined(separator: "    "))
    }
  }
  func edit(_ id: Int) {
    let a = NSAlert()
    a.messageText = id == 25 ? "Helyi szerkesztés" : "Új névjegy"
    let v = NSView(frame: NSRect(x: 0, y: 0, width: 300, height: 110))
    let f = (0..<3).map { i -> NSTextField in
      let x = NSTextField(frame: NSRect(x: 0, y: 76 - i * 35, width: 300, height: 27))
      x.placeholderString = ["Sorszám", "Név", "Telefonszám"][i]
      v.addSubview(x)
      return x
    }
    f[0].isHidden = id != 25
    a.accessoryView = v
    a.addButton(withTitle: "Mentés")
    a.addButton(withTitle: "Mégse")
    guard a.runModal() == .alertFirstButtonReturn else { return }
    guard !f[1].stringValue.isEmpty, numberOK(f[2].stringValue) else {
      say("Név és 3–20 számjegy szükséges.")
      return
    }
    let e = Entry(name: f[1].stringValue, number: f[2].stringValue, source: "Mac")
    if id == 25 {
      guard let j = Int(f[0].stringValue), j > 0, j <= data.contacts.count else {
        say("Érvénytelen sorszám.")
        return
      }
      data.contacts[j - 1] = e
    } else {
      data.contacts.append(e)
    }
    query.stringValue = ""
    filter()
  }
  func copyContact(_ store: String) {
    guard let i = Int(query.stringValue), i > 0, i <= data.contacts.count else {
      say("A keresőbe írd a másolandó névjegy sorszámát.")
      return
    }
    let e = data.contacts[i - 1]
    guard numberOK(e.number), e.name.utf16.count <= 16 else {
      say("Legfeljebb 16 karakteres név és szabványos telefonszám szükséges.")
      return
    }
    guard ask("Új bejegyzés a \(store) tárban?", e.name + "   " + e.number) else { return }
    link(1) { l in
      guard let old = l.raw("AT+CPBS?")?.components(separatedBy: "\"").dropFirst().first,
        let cs = l.raw("AT+CSCS?")?.components(separatedBy: "\"").dropFirst().first
      else {
        say("Nem olvasható a memória.")
        return
      }
      defer {
        _ = l.raw("AT+CSCS=\"\(cs)\"")
        _ = l.raw("AT+CPBS=\"\(old)\"")
      }
      guard l.raw("AT+CPBS=\"\(store)\"") != nil, l.raw("AT+CSCS=\"UCS2\"") != nil else {
        say("Nem választható ki a tár.")
        return
      }
      let ok =
        l.raw("AT+CPBW=,\"\(e.number)\",\(e.number.hasPrefix("+") ? 145:129),\"\(ucs(e.name))\"")
        != nil
      say(
        ok
          ? "A készülék elfogadta. Olvasd vissza a tárat."
          : "Nincs visszaigazolás. Ellenőrizd újrapróbálás előtt.")
    }
  }
  func file(_ ext: String, _ name: String, _ d: Data) throws {
    if try pick(ext, name, d) { say("Mentve • " + name + "." + ext) }
  }
  func csv(_ s: String, _ a: [String]) throws {
    try file(
      "csv", "Nokia-" + String(Int(Date().timeIntervalSince1970)),
      Data(([s] + a).joined(separator: "\n").utf8))
  }
  @objc func run(_ b: NSButton) {
    guard !busy, ui.monitor.isEnabled else { return }
    busy = true
    defer { busy = false }
    let id = b.tag
    do {
      switch id {
      case 0: diagnostics()
      case 1, 160...162: nokia(id)
      case 2:
        link(1) { l in
          output.string = "IMEI   " + l.at("AT+CGSN")
          say("Az IMEI nem kerül a mentésbe.")
        }
      case 3: try csv("time,source,reading", data.battery)
      case 7:
        diagnostics()
        nokia(7)
        let result = footer.stringValue
        show(7)
        say(result)
      case 90:
        link(14) { l in
          guard let list = userRings(l) else {
            say("A saját dallamok listája nem elérhető.")
            return
          }
          let a = NSAlert()
          a.messageText = "Saját csengőhangok"
          a.informativeText =
            list.isEmpty ? "A készülék üres listát küldött." : list.joined(separator: "\n")
          a.runModal()
          say("Saját dallamok • " + String(list.count))
        }
      case 91:
        say("")
        do { try uploadTone() } catch { say(error.localizedDescription) }
        if !footer.stringValue.isEmpty {
          let dialog = NSAlert()
          let success = footer.stringValue.hasSuffix(
            "Mentve és visszaolvasva a saját dallamok között.")
          dialog.messageText = success ? "A csengőhang mentve" : "A mentés nem igazolt"
          dialog.informativeText = footer.stringValue
          dialog.alertStyle = success ? .informational : .warning
          dialog.runModal()
        }
      case 92: try java()
      case 93: clearTones()
      case 20, 21, 40, 80: readAll(id)
      case 22:
        if let raw = readFile() {
          let people = try CNContactVCardSerialization.contacts(with: raw)
          for p in people {
            for num in p.phoneNumbers {
              data.contacts.append(
                Entry(
                  name: (p.givenName + " " + p.familyName).trimmingCharacters(in: .whitespaces),
                  number: num.value.stringValue, source: "Mac"))
            }
          }
          filter()
        }
      case 23:
        let contacts = data.contacts.map { e -> CNContact in
          let c = CNMutableContact()
          c.givenName = e.name
          c.phoneNumbers = [
            CNLabeledValue(
              label: CNLabelPhoneNumberMobile, value: CNPhoneNumber(stringValue: e.number))
          ]
          return c
        }
        try file("vcf", "Nokia", CNContactVCardSerialization.data(with: contacts))
      case 24:
        let d = Dictionary(grouping: data.contacts, by: { $0.number.filter { $0.isNumber } }).values
          .filter { $0.count > 1 }
        output.string =
          d.isEmpty
          ? "Nincs azonos szám."
          : d.flatMap { $0 }.map { $0.number + "   " + $0.name }.joined(separator: "\n")
      case 25...27: edit(id)
      case 28, 29: copyContact(id == 28 ? "ME" : "SM")
      case 30:
        query.stringValue = ""
        filter()
      case 41:
        let g = Dictionary(
          grouping: data.sms, by: { String($0.dropFirst(2).prefix(while: { $0 != " " })) })
        output.string = g.keys.sorted().map { $0 + "\n" + g[$0]!.joined(separator: "\n\n") }.joined(
          separator: "\n\n")
      case 42:
        let body = output.string.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(
          of: "<", with: "&lt;")
        try file(
          "html", "SMS",
          Data(("<meta charset=utf-8><pre style='white-space:pre-wrap'>" + body + "</pre>").utf8))
      case 43: NSPrintOperation(view: output).run()
      case 44:
        let num = query.stringValue
        let msg = input.stringValue
        guard let p = pdu(num, msg) else {
          say("Ellenőrizd a számot és az üzenetet. Legfeljebb 70 karakter, emoji nélkül.")
          return
        }
        guard ask("Egy díjköteles SMS küldése?", num + "\n" + msg) else { return }
        link(1) { l in
          if l.sendSMS(p) {
            input.stringValue = ""
            say("A modem elfogadta az SMS-t.")
          } else {
            say("Nincs visszaigazolás. Ismétlés előtt ellenőrizd a telefont.")
          }
        }
      case 60...72:
        output.string +=
          (output.string.hasSuffix(":") || output.string.hasSuffix(",") ? "" : ",")
          + (id == 72 ? "p" : b.title.lowercased())
      case 73:
        guard let wav = makeTone(output.string) else {
          say("Érvénytelen vagy túl hosszú RTTTL.")
          return
        }
        player = try AVAudioPlayer(data: wav)
        player?.play()
      case 74: player?.stop()
      case 75:
        if let x = readFile(), let s = String(data: x, encoding: .utf8), makeTone(s) != nil {
          output.string = s
        } else {
          say("Nem olvasható RTTTL.")
        }
      case 76: try file("rtttl", "Nokia", Data(output.string.utf8))
      case 77:
        if let wav = makeTone(output.string) {
          try file("wav", "Nokia", wav)
        } else {
          say("Érvénytelen RTTTL.")
        }
      case 78:
        if makeTone(output.string) != nil {
          data.tones.append(output.string)
          say("A gyűjteményben van. A megtartáshoz ments archívumot.")
        }
      case 79:
        if !data.tones.isEmpty {
          let s = data.tones.removeFirst()
          output.string = s
          data.tones.append(s)
        }
      case 81:
        data.bits = ui.grid.bits
        try file(
          "nokia6310i", "NokiaSuite-" + String(Int(Date().timeIntervalSince1970)),
          JSONEncoder().encode(data))
      case 82:
        if let raw = readFile() {
          let x = try JSONDecoder().decode(Archive.self, from: raw)
          guard x.bits.count == 234, x.logos.allSatisfy({ $0.count == 234 }),
            ask(
              "Betöltöd a mentést?",
              "A jelenlegi helyi munkát lecseréli. A telefon változatlan marad.")
          else { return }
          data = x
          ui.grid.save()
          ui.grid.bits = x.bits
          output.string = summary()
        }
      case 83:
        let p = NSOpenPanel()
        p.canChooseDirectories = true
        p.canChooseFiles = false
        if p.runModal() == .OK, let u = p.url {
          let g = Grid(frame: .zero)
          for (i, a) in (data.logos + [ui.grid.bits]).enumerated() {
            g.bits = a
            try g.png()?.write(
              to: u.appendingPathComponent("Nokia-\(i).png"), options: .withoutOverwriting)
          }
          say("PNG-export kész.")
        }
      case 100...104:
        ui.grid.tool = id - 100
        say(b.title + " kiválasztva.")
      case 105...107: ui.grid.transform(id)
      case 108: ui.grid.caption(input.stringValue)
      case 109:
        data.logos.append(ui.grid.bits)
        say("Logó hozzáadva. A gyűjtemény a biztonsági mentéssel őrizhető meg.")
      case 110:
        if !data.logos.isEmpty {
          ui.grid.save()
          let a = data.logos.removeFirst()
          ui.grid.bits = a
          data.logos.append(a)
        }
      case 111:
        let a = NSAlert()
        a.messageText = "LCD előnézet"
        let v = NSImageView(frame: NSRect(x: 0, y: 0, width: 312, height: 84))
        v.image = ui.grid.png().flatMap { NSImage(data: $0) }
        v.imageScaling = .scaleAxesIndependently
        a.accessoryView = v
        a.runModal()
      case 120: try csv("time,network,lac,cell,signal_percent,changes", data.network)
      case 121:
        let a = NSAlert()
        a.messageText = "Időpont • hálózat • LAC • cella • jel % • váltás"
        a.informativeText = data.network.suffix(10).joined(separator: "\n")
        a.runModal()
      case 122:
        if ask("Üríted a helyi GSM-naplót?", "Az exportált fájlok megmaradnak.") {
          data.network = []
          ui.lastCell = ""
          ui.changes = 0
          ui.samples = ""
          ui.chart.stringValue = ""
          ui.readout.stringValue = "Új napló • Még nincs minta."
        }
      case 140...150: input.stringValue += b.title
      case 151: if !input.stringValue.isEmpty { input.stringValue.removeLast() }
      case 152, 163, 164, 165:
        let num = id == 152 ? input.stringValue : query.stringValue
        if id <= 163 && !numberOK(num) {
          say("Érvénytelen szám.")
          return
        }
        let cmd = id <= 163 ? "ATD" + num + ";" : id == 164 ? "ATA" : "ATH"
        guard
          ask(
            b.title,
            id <= 163
              ? num + " • A hívás díjköteles lehet."
              : "A művelet a telefon aktuális hívására vonatkozik.")
        else { return }
        link(1) { l in
          say(
            l.raw(cmd, 12) != nil
              ? "A telefon elfogadta." : "Nincs visszaigazolás. Ellenőrizd a telefont.")
        }
      default: break
      }
    } catch { say(error.localizedDescription) }
  }
}

extension Suite {
  func toneList() {
    link(14) { l in
      guard let a = l.frame(31, [0, 1, 1, 7, 0, 0, 0, 0]), a.count >= 6, a[3] == 8 else {
        say("A telefon nem adott csengőhanglistát.")
        return
      }
      var p = 6
      var list = [String]()
      func n(_ i: Int) -> Int { Int(a[i]) * 256 + Int(a[i + 1]) }
      for _ in 0..<n(4) {
        guard p + 8 <= a.count, n(p) >= 8, p + n(p) <= a.count, 8 + n(p + 6) * 2 <= n(p) else {
          break
        }
        let name =
          String(data: Data(a[(p + 8)..<(p + 8 + n(p + 6) * 2)]), encoding: .utf16BigEndian) ?? "–"
        list.append("\(n(p+2))    \(name)")
        p += n(p)
      }
      say("A készülék \(list.count) dallamnevet adott át.")
      if !list.isEmpty {
        let alert = NSAlert()
        alert.messageText = "Dallamok a Nokián"
        let sc = NSScrollView(frame: NSRect(x: 0, y: 0, width: 400, height: 310))
        sc.hasVerticalScroller = true
        let t = NSTextView(frame: NSRect(x: 0, y: 0, width: 380, height: 310))
        t.isEditable = false
        t.string = list.joined(separator: "\n")
        sc.documentView = t
        alert.accessoryView = sc
        alert.runModal()
      }
    }
  }
}
