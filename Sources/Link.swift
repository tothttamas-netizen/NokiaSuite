import AppKit
import IOBluetooth

class Link: NSObject, IOBluetoothRFCOMMChannelDelegate {
  var done = false, bytes = [UInt8]()
  var ch: IOBluetoothRFCOMMChannel?
  func rfcommChannelData(
    _ channel: IOBluetoothRFCOMMChannel!, data dataPointer: UnsafeMutableRawPointer!,
    length dataLength: Int
  ) { bytes += Data(bytes: dataPointer, count: dataLength) }
  func rfcommChannelOpenComplete(_ channel: IOBluetoothRFCOMMChannel!, status: IOReturn) {
    done = true
  }
  func wait(_ seconds: Double, _ test: () -> Bool) {
    let end = Date(timeIntervalSinceNow: seconds)
    while !test() && end.timeIntervalSinceNow > 0 {
      RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
    }
  }
  func connect(_ id: UInt8) -> Bool {
    guard
      let d = (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice])?.first(where: {
        $0.name == "Nokia 6310i"
      }), d.openRFCOMMChannelAsync(&ch, withChannelID: id, delegate: self) == 0
    else { return false }
    wait(28) { done }
    return ch?.isOpen() == true
  }
  func close() {
    _ = ch?.close()
    ch = nil
  }
  func send(_ payload: [UInt8]) -> Bool {
    bytes = []
    var b = payload
    let n = UInt16(b.count)
    return ch?.writeSync(&b, length: n) == 0
  }
  func frame(_ t: UInt8, _ data: [UInt8]) -> [UInt8]? {
    guard send([25, 0, 16, t, UInt8(data.count / 256), UInt8(data.count % 256)] + data) else {
      return nil
    }
    var result: [UInt8]?
    wait(4) {
      while bytes.count >= 6 {
        let size = 6 + Int(bytes[4]) * 256 + Int(bytes[5])
        if bytes.count < size { break }
        let f = Array(bytes.prefix(size))
        bytes.removeFirst(size)
        if f.starts(with: [25, 16, 0, t]) {
          result = Array(f.dropFirst(6))
          return true
        }
      }
      return false
    }
    return result
  }
  func logo() -> [UInt8]? {
    guard connect(14), frame(208, [4]) != nil else { return nil }
    return frame(10, [0, 1, 0, 35, 0, 0, 85, 85, 85])
  }
  func at(_ q: String) -> String {
    guard send(Array((q + "\r").utf8)) else { return "" }
    wait(3) {
      String(decoding: bytes, as: UTF8.self).contains("OK\r")
        || String(decoding: bytes, as: UTF8.self).contains("ERROR")
    }
    return String(decoding: bytes, as: UTF8.self).split(whereSeparator: { $0.isNewline }).map(
      String.init
    ).filter { $0 != q && $0 != "OK" }.joined(separator: " ")
  }
}
