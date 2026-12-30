import CoreBluetooth
import Flutter

/// Tische über Bluetooth (BLE), das Gegenstück zu `lib/bluetooth/bluetooth.dart`.
///
/// Der Gastgeber bietet einen Dienst mit einem Merkmal an, in dem Kennung und
/// Name des Tisches und die Nummer eines L2CAP-Kanals stehen. Die anderen
/// lesen es und öffnen den Kanal. Über ihn laufen dann beliebige Bytes in
/// beide Richtungen, ohne die kleinen Pakete der üblichen Merkmale.
///
/// Alles hier läuft auf dem Haupt-Thread, auch die Antworten von Bluetooth.
final class BluetoothTable: NSObject {
  private static let service = CBUUID(string: "6B8E0F2C-3A5D-4E57-9C41-7D0A52C1B9E4")
  private static let info = CBUUID(string: "6B8E0F2D-3A5D-4E57-9C41-7D0A52C1B9E4")

  /// So lange bleibt ein Tisch in der Liste, wenn nichts mehr von ihm kommt.
  private static let forgetAfter: TimeInterval = 10
  /// Nach so einer Pause kann hinter derselben Adresse ein anderer Tisch stehen.
  private static let readAgainAfter: TimeInterval = 3
  /// So lange darf es dauern, einen Tisch zu lesen oder zu öffnen.
  private static let visitLimit: TimeInterval = 6

  private let channel: FlutterMethodChannel

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "kom/bluetooth", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result)
    }
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let arguments = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "open":
      guard let id = arguments["id"] as? String, let name = arguments["name"] as? String else {
        result(Self.error("arguments"))
        return
      }
      open(id: id, name: name, result)
    case "close":
      closeTable()
      result(nil)
    case "search":
      searching = true
      startCentral()
      updateScan()
      result(nil)
    case "stopSearch":
      searching = false
      updateScan()
      result(nil)
    case "join":
      guard let id = arguments["id"] as? String, let timeout = arguments["timeout"] as? Double
      else {
        result(Self.error("arguments"))
        return
      }
      join(id: id, timeout: timeout, result)
    case "stopJoining":
      endJoin(Self.error("stopped"))
      result(nil)
    case "send":
      if let number = arguments["link"] as? Int, let data = arguments["data"] as? FlutterStandardTypedData {
        links[number]?.send(data.data)
      }
      result(nil)
    case "hangUp":
      if let number = arguments["link"] as? Int { links[number]?.hangUp() }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private static func error(_ code: String, _ cause: Error? = nil) -> FlutterError {
    FlutterError(code: code, message: cause?.localizedDescription, details: nil)
  }

  private func reportAccess(_ state: CBManagerState) {
    let access: String
    switch state {
    case .poweredOn: access = "ready"
    case .poweredOff: access = "off"
    case .unauthorized: access = "denied"
    case .unsupported: access = "unsupported"
    default: access = "waiting"
    }
    channel.invokeMethod("access", arguments: ["access": access])
  }

  // MARK: - Verbindungen

  private var links: [Int: Link] = [:]
  private var lastLink = 0

  private func addLink(_ l2cap: CBL2CAPChannel, incoming: Bool, onGone: @escaping () -> Void) -> Int {
    lastLink += 1
    let number = lastLink
    let link = Link(l2cap)
    links[number] = link
    // Erst ankündigen, dann öffnen, sonst käme Inhalt für Unbekannte an.
    channel.invokeMethod("link", arguments: ["link": number, "incoming": incoming])
    link.onData = { [weak self] data in
      self?.channel.invokeMethod(
        "data", arguments: ["link": number, "data": FlutterStandardTypedData(bytes: data)])
    }
    link.onGone = { [weak self] in
      self?.links[number] = nil
      self?.channel.invokeMethod("gone", arguments: ["link": number])
      onGone()
    }
    link.open()
    return number
  }

  // MARK: - Eigener Tisch

  private var host: CBPeripheralManager?
  private var own: (id: String, name: String)?
  private var psm: CBL2CAPPSM?
  private var opening: FlutterResult?
  /// Der Dienst bleibt stehen, auch ohne Tisch. Andere Geräte merken sich, wo
  /// er liegt, und fänden ihn nach dem Umbau nicht gleich wieder.
  private var serviceAdded = false

  private func open(id: String, name: String, _ result: @escaping FlutterResult) {
    closeTable()
    own = (id, name)
    opening = result
    if let host {
      hostChanged(host)
    } else {
      // Beim ersten Mal fragt iOS hier nach der Erlaubnis.
      host = CBPeripheralManager(delegate: self, queue: nil)
    }
  }

  private func opened(_ error: FlutterError?) {
    let result = opening
    opening = nil
    result?(error)
  }

  private func closeTable() {
    own = nil
    opened(Self.error("closed"))
    guard let host, host.state == .poweredOn else {
      psm = nil
      return
    }
    host.stopAdvertising()
    if let psm {
      // Der Abschied an die Mitspieler soll noch durch den Kanal.
      DispatchQueue.main.asyncAfter(deadline: .now() + 2) { host.unpublishL2CAPChannel(psm) }
    }
    psm = nil
  }

  private func hostChanged(_ host: CBPeripheralManager) {
    switch host.state {
    case .poweredOn:
      if own != nil { host.publishL2CAPChannel(withEncryption: false) }
    case .poweredOff, .unauthorized, .unsupported:
      // Der Tisch bleibt vorgemerkt, falls Bluetooth wieder angeht.
      psm = nil
      serviceAdded = false
      opened(Self.error("unavailable"))
    default:
      psm = nil
      serviceAdded = false
    }
  }

  // MARK: - Andere Tische

  /// Ein Gerät in der Nähe, das einen Tisch anbietet.
  private final class Contact {
    init(_ peripheral: CBPeripheral) { self.peripheral = peripheral }

    let peripheral: CBPeripheral
    /// Fehlt, solange der Tisch noch nicht gelesen ist.
    var id: String?
    var name = ""
    var lastSeen = Date()
    /// Was wir über den Tisch wissen, kann veraltet sein.
    var stale = true
    var notBefore = Date.distantPast
    var visiting = false
    /// Zählt die Besuche, damit eine alte Frist keinen neuen abbricht.
    var visits = 0
    var link: Int?
  }

  private struct Join {
    let id: String
    let number: Int
    let result: FlutterResult
  }

  private var central: CBCentralManager?
  private var contacts: [UUID: Contact] = [:]
  private var searching = false
  private var wanted: Join?
  private var joins = 0
  private var sweep: Timer?

  private func startCentral() {
    if let central {
      reportAccess(central.state)
    } else {
      central = CBCentralManager(
        delegate: self, queue: nil, options: [CBCentralManagerOptionShowPowerAlertKey: false])
    }
  }

  private func updateScan() {
    let needed = searching || wanted != nil
    if needed && sweep == nil {
      let now = Date()
      for contact in contacts.values { contact.lastSeen = now }
      sweep = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
        self?.forgetOld()
      }
    } else if !needed {
      sweep?.invalidate()
      sweep = nil
    }
    guard let central, central.state == .poweredOn else { return }
    if needed && !central.isScanning {
      central.scanForPeripherals(
        withServices: [Self.service], options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
    } else if !needed && central.isScanning {
      central.stopScan()
    }
  }

  private func forgetOld() {
    let limit = Date().addingTimeInterval(-Self.forgetAfter)
    let old = contacts.filter { $0.value.lastSeen < limit && !$0.value.visiting && $0.value.link == nil }
    if old.isEmpty { return }
    for key in old.keys { contacts[key] = nil }
    reportTables()
  }

  private func reportTables() {
    // Wechselt ein Gerät seine Adresse, steht sein Tisch kurz doppelt da.
    var names: [String: String] = [:]
    for contact in contacts.values {
      if let id = contact.id { names[id] = contact.name }
    }
    let tables = names.sorted { ($0.value, $0.key) < ($1.value, $1.key) }
      .map { ["id": $0.key, "name": $0.value] }
    channel.invokeMethod("tables", arguments: ["tables": tables])
  }

  private func join(id: String, timeout: Double, _ result: @escaping FlutterResult) {
    endJoin(Self.error("stopped"))
    joins += 1
    let number = joins
    wanted = Join(id: id, number: number, result: result)
    startCentral()
    updateScan()
    DispatchQueue.main.asyncAfter(deadline: .now() + timeout) { [weak self] in
      if self?.wanted?.number == number { self?.endJoin(Self.error("unreachable")) }
    }
    for contact in contacts.values where contact.id == id {
      contact.notBefore = .distantPast
      visit(contact)
    }
  }

  /// Beantwortet einen laufenden Beitritt mit der Nummer der Leitung oder
  /// einem Fehler.
  private func endJoin(_ answer: Any?) {
    guard let join = wanted else { return }
    wanted = nil
    updateScan()
    join.result(answer)
  }

  /// Liest den Tisch eines Geräts und öffnet den Kanal, wenn es der gesuchte
  /// ist.
  private func visit(_ contact: Contact) {
    guard let central, central.state == .poweredOn else { return }
    guard !contact.visiting, contact.link == nil, contact.notBefore <= Date() else { return }
    contact.visiting = true
    contact.visits += 1
    let visit = contact.visits
    contact.peripheral.delegate = self
    central.connect(contact.peripheral)
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.visitLimit) { [weak self] in
      if contact.visiting && contact.visits == visit { self?.leave(contact) }
    }
  }

  /// Beendet einen Besuch, ob gelungen oder nicht.
  private func leave(_ contact: Contact) {
    contact.visiting = false
    contact.notBefore = Date().addingTimeInterval(1)
    if let central, central.state == .poweredOn {
      central.cancelPeripheralConnection(contact.peripheral)
    }
  }
}

// MARK: - Gastgeber

extension BluetoothTable: CBPeripheralManagerDelegate {
  func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
    reportAccess(peripheral.state)
    hostChanged(peripheral)
  }

  func peripheralManager(
    _ peripheral: CBPeripheralManager, didPublishL2CAPChannel PSM: CBL2CAPPSM, error: Error?
  ) {
    if let error {
      opened(Self.error("channel", error))
      return
    }
    guard own != nil else {
      peripheral.unpublishL2CAPChannel(PSM)
      return
    }
    if let old = psm, old != PSM { peripheral.unpublishL2CAPChannel(old) }
    psm = PSM
    if serviceAdded {
      advertise(peripheral)
      return
    }
    let info = CBMutableCharacteristic(
      type: Self.info, properties: .read, value: nil, permissions: .readable)
    let service = CBMutableService(type: Self.service, primary: true)
    service.characteristics = [info]
    peripheral.add(service)
  }

  private func advertise(_ host: CBPeripheralManager) {
    if host.isAdvertising {
      opened(nil)
    } else {
      host.startAdvertising([CBAdvertisementDataServiceUUIDsKey: [Self.service]])
    }
  }

  func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: Error?) {
    if let error {
      opened(Self.error("service", error))
      return
    }
    serviceAdded = true
    if own != nil { advertise(peripheral) }
  }

  func peripheralManagerDidStartAdvertising(_ peripheral: CBPeripheralManager, error: Error?) {
    opened(error.map { Self.error("advertising", $0) })
  }

  func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveRead request: CBATTRequest) {
    guard let own, let psm,
      let value = try? JSONSerialization.data(
        withJSONObject: ["id": own.id, "name": own.name, "psm": Int(psm)])
    else {
      peripheral.respond(to: request, withResult: .unlikelyError)
      return
    }
    guard request.offset <= value.count else {
      peripheral.respond(to: request, withResult: .invalidOffset)
      return
    }
    request.value = value.subdata(in: request.offset..<value.count)
    peripheral.respond(to: request, withResult: .success)
  }

  func peripheralManager(
    _ peripheral: CBPeripheralManager, didOpen channel: CBL2CAPChannel?, error: Error?
  ) {
    guard let channel, error == nil else { return }
    _ = addLink(channel, incoming: true, onGone: {})
  }
}

// MARK: - Mitspieler

extension BluetoothTable: CBCentralManagerDelegate, CBPeripheralDelegate {
  func centralManagerDidUpdateState(_ central: CBCentralManager) {
    reportAccess(central.state)
    if central.state == .poweredOn {
      updateScan()
      return
    }
    // Alles, was wir über andere Geräte wussten, gilt danach nicht mehr.
    let lost = contacts.values.compactMap { $0.link }
    contacts = [:]
    for number in lost { links[number]?.finish() }
    reportTables()
  }

  func centralManager(
    _ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
    advertisementData: [String: Any], rssi RSSI: NSNumber
  ) {
    let contact = contacts[peripheral.identifier] ?? Contact(peripheral)
    contacts[peripheral.identifier] = contact
    let now = Date()
    if now.timeIntervalSince(contact.lastSeen) > Self.readAgainAfter { contact.stale = true }
    contact.lastSeen = now
    if contact.stale || (wanted != nil && contact.id == wanted?.id) { visit(contact) }
  }

  func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
    guard let contact = contacts[peripheral.identifier], contact.visiting else {
      central.cancelPeripheralConnection(peripheral)
      return
    }
    peripheral.discoverServices([Self.service])
  }

  func centralManager(
    _ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?
  ) {
    if let contact = contacts[peripheral.identifier] { leave(contact) }
  }

  func centralManager(
    _ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?
  ) {
    guard let contact = contacts[peripheral.identifier] else { return }
    contact.visiting = false
    if let number = contact.link { links[number]?.finish() }
  }

  func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
    guard let contact = contacts[peripheral.identifier] else { return }
    guard let service = peripheral.services?.first(where: { $0.uuid == Self.service }) else {
      leave(contact)
      return
    }
    peripheral.discoverCharacteristics([Self.info], for: service)
  }

  /// Der Gastgeber hat seinen Tisch neu eröffnet. Der nächste Besuch liest ihn.
  func peripheral(_ peripheral: CBPeripheral, didModifyServices invalidatedServices: [CBService]) {
    contacts[peripheral.identifier]?.stale = true
  }

  func peripheral(
    _ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?
  ) {
    guard let contact = contacts[peripheral.identifier] else { return }
    guard let info = service.characteristics?.first(where: { $0.uuid == Self.info }) else {
      leave(contact)
      return
    }
    peripheral.readValue(for: info)
  }

  func peripheral(
    _ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?
  ) {
    guard let contact = contacts[peripheral.identifier], contact.visiting else { return }
    guard error == nil, let value = characteristic.value,
      let table = try? JSONSerialization.jsonObject(with: value) as? [String: Any],
      let id = table["id"] as? String, let name = table["name"] as? String,
      let number = table["psm"] as? Int, let psm = CBL2CAPPSM(exactly: number)
    else {
      leave(contact)
      return
    }
    contact.id = id
    contact.name = name
    contact.stale = false
    reportTables()
    if wanted?.id == id {
      peripheral.openL2CAPChannel(psm)
    } else {
      leave(contact)
    }
  }

  func peripheral(_ peripheral: CBPeripheral, didOpen channel: CBL2CAPChannel?, error: Error?) {
    guard let contact = contacts[peripheral.identifier] else { return }
    guard let channel, error == nil, contact.visiting, wanted?.id == contact.id else {
      leave(contact)
      return
    }
    contact.visiting = false
    let number = addLink(channel, incoming: false) { [weak self] in
      contact.link = nil
      self?.leave(contact)
    }
    contact.link = number
    endJoin(number)
  }
}

// MARK: - Leitung

/// Schickt und empfängt Bytes über einen L2CAP-Kanal.
private final class Link: NSObject, StreamDelegate {
  /// CoreBluetooth hält den Kanal nicht selbst fest.
  private let channel: CBL2CAPChannel
  private var waiting = Data()
  private var hangingUp = false
  private var finished = false

  var onData: (Data) -> Void = { _ in }
  var onGone: () -> Void = {}

  init(_ channel: CBL2CAPChannel) {
    self.channel = channel
  }

  func open() {
    let streams: [Stream?] = [channel.inputStream, channel.outputStream]
    for case let stream? in streams {
      stream.delegate = self
      stream.schedule(in: .main, forMode: .common)
      stream.open()
    }
  }

  func send(_ data: Data) {
    if finished || hangingUp { return }
    waiting.append(data)
    pump()
  }

  /// Schickt noch, was wartet, und legt dann auf.
  func hangUp() {
    if finished || hangingUp { return }
    hangingUp = true
    if waiting.isEmpty {
      finish(after: 0.5)
    } else {
      pump()
      finish(after: 2)
    }
  }

  private func finish(after seconds: TimeInterval) {
    // Hält die Leitung bis dahin selbst fest.
    DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { self.finish() }
  }

  func finish() {
    if finished { return }
    finished = true
    let streams: [Stream?] = [channel.inputStream, channel.outputStream]
    for case let stream? in streams {
      stream.delegate = nil
      stream.close()
      stream.remove(from: .main, forMode: .common)
    }
    onGone()
  }

  private func pump() {
    guard let output = channel.outputStream else { return }
    while !waiting.isEmpty && output.hasSpaceAvailable {
      let written = waiting.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) -> Int in
        guard let start = bytes.bindMemory(to: UInt8.self).baseAddress else { return 0 }
        return output.write(start, maxLength: bytes.count)
      }
      if written < 0 {
        finish()
        return
      }
      if written == 0 { return }
      waiting = Data(waiting.dropFirst(written))
    }
  }

  private func read() {
    guard let input = channel.inputStream else { return }
    var buffer = [UInt8](repeating: 0, count: 8192)
    while !finished && input.hasBytesAvailable {
      let count = input.read(&buffer, maxLength: buffer.count)
      if count < 0 {
        finish()
        return
      }
      if count == 0 { return }
      onData(Data(buffer[0..<count]))
    }
  }

  func stream(_ stream: Stream, handle event: Stream.Event) {
    switch event {
    case .hasBytesAvailable:
      read()
    case .hasSpaceAvailable:
      pump()
    case .endEncountered, .errorOccurred:
      finish()
    default:
      break
    }
  }
}
