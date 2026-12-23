import Foundation
import CoreBluetooth
import SwiftUI

struct PlasteStatus: Decodable {
    let device: String?
    let wifi: Bool?
    let ip: String?
    let temperature_outside: Double?
    let temperature_inside: Double?
    let window: String?
    let window_detail: String?
    let window_data_valid: Bool?
    let fan: String?
    let fan_data_valid: Bool?
    let extra_relay: String?
    let extra_relay_data_valid: Bool?
    let window_auto_open_c: Double?
    let window_auto_close_c: Double?
    let time_epoch: Int?
}

@MainActor
final class BluetoothController: NSObject, ObservableObject {
    @Published var connected = false
    @Published var scanning = false
    @Published var status: PlasteStatus?
    @Published var message = "Suche Gartensteuerung …"
    @Published var lastUpdate: Date?
    @Published var commandInProgress = false
    @Published var windowSettingsSaving = false
    @Published var windowSettingsMessage = ""

    private var pendingWindowOpen: Double?
    private var pendingWindowClose: Double?
    private var windowSettingsTimeoutTimer: Timer?

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var commandCharacteristic: CBCharacteristic?
    private var statusCharacteristic: CBCharacteristic?
    private var reconnectTimer: Timer?
    private var statusRefreshTimer: Timer?
    private var pendingCommands: [String] = []
    private var waitingForWriteResponse = false
    private var commandTimeoutTimer: Timer?

    private let serviceID = CBUUID(string: "8f3a1000-7c2b-4d9e-a1f0-1234567890ab")
    private let commandID = CBUUID(string: "8f3a1001-7c2b-4d9e-a1f0-1234567890ab")
    private let statusID = CBUUID(string: "8f3a1002-7c2b-4d9e-a1f0-1234567890ab")

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    func startScan() {
        guard central.state == .poweredOn else {
            message = "Bluetooth am iPhone einschalten"
            return
        }
        guard !connected else { return }
        scanning = true
        message = "Suche Gartensteuerung …"
        central.scanForPeripherals(withServices: [serviceID], options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
    }

    // Befehle werden der Reihe nach gesendet. Dadurch überschreiben sich schnelle
    // Tastendrücke nicht gegenseitig und jede Schreibbestätigung wird abgewartet.
    func send(_ command: String) {
        guard connected, peripheral != nil, commandCharacteristic != nil else {
            message = "Keine Bluetooth-Verbindung"
            return
        }
        guard pendingCommands.count < 20 else {
            message = "Bitte kurz warten – Befehlswarteschlange voll"
            return
        }
        pendingCommands.append(command)
        commandInProgress = true
        message = "Sende: \(command)"
        sendNextCommand()
    }

    func saveWindowAutomation(open: Double, close: Double) {
        guard connected else {
            windowSettingsMessage = "Fehler: Keine Bluetooth-Verbindung."
            return
        }
        pendingWindowOpen = open
        pendingWindowClose = close
        windowSettingsSaving = true
        windowSettingsMessage = "Einstellungen werden gespeichert …"
        windowSettingsTimeoutTimer?.invalidate()
        windowSettingsTimeoutTimer = Timer.scheduledTimer(withTimeInterval: 15, repeats: false) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.windowSettingsSaving else { return }
                self.windowSettingsSaving = false
                self.pendingWindowOpen = nil
                self.pendingWindowClose = nil
                self.windowSettingsMessage = "Fehler: Keine Speicherbestätigung vom Haupt-ESP32-C3 erhalten."
            }
        }
        send("SET_WINDOW_AUTO:\(open):\(close)")
    }

    private func sendNextCommand() {
        guard connected, !waitingForWriteResponse,
              let peripheral, let characteristic = commandCharacteristic,
              !pendingCommands.isEmpty else {
            if pendingCommands.isEmpty && !waitingForWriteResponse {
                commandInProgress = false
            }
            return
        }

        guard let data = pendingCommands.first?.data(using: .utf8) else {
            pendingCommands.removeFirst()
            sendNextCommand()
            return
        }

        if characteristic.properties.contains(.write) {
            waitingForWriteResponse = true
            peripheral.writeValue(data, for: characteristic, type: .withResponse)
            commandTimeoutTimer?.invalidate()
            commandTimeoutTimer = Timer.scheduledTimer(withTimeInterval: 8, repeats: false) { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.waitingForWriteResponse else { return }
                    self.waitingForWriteResponse = false
                    self.message = "Keine Bluetooth-Schreibbestätigung erhalten"
                    self.commandInProgress = false
                    self.pendingCommands.removeAll()
                }
            }
        } else if characteristic.properties.contains(.writeWithoutResponse) {
            guard peripheral.canSendWriteWithoutResponse else { return }
            peripheral.writeValue(data, for: characteristic, type: .withoutResponse)
            pendingCommands.removeFirst()
            message = "Befehl gesendet – warte auf Anlagenstatus"
            sendNextCommand()
        } else {
            pendingCommands.removeAll()
            commandInProgress = false
            message = "Bluetooth-Kanal erlaubt kein Schreiben"
        }
    }

    private func subscribe(to peripheral: CBPeripheral) {
        peripheral.discoverServices([serviceID])
    }

    private func startStatusRefresh() {
        statusRefreshTimer?.invalidate()
        statusRefreshTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.connected,
                      let peripheral = self.peripheral,
                      let characteristic = self.statusCharacteristic else { return }
                peripheral.readValue(for: characteristic)
            }
        }
    }

    private func stopStatusRefresh() {
        statusRefreshTimer?.invalidate()
        statusRefreshTimer = nil
    }

    private func resetCommandQueue() {
        commandTimeoutTimer?.invalidate()
        commandTimeoutTimer = nil
        pendingCommands.removeAll()
        waitingForWriteResponse = false
        commandInProgress = false
    }

    private func scheduleReconnect() {
        reconnectTimer?.invalidate()
        reconnectTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.connected, self.central.state == .poweredOn else { return }
                self.startScan()
            }
        }
    }
}

extension BluetoothController: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn: startScan()
        case .poweredOff:
            connected = false
            stopStatusRefresh()
            resetCommandQueue()
            message = "Bluetooth ist ausgeschaltet"
        case .unauthorized: message = "Bluetooth-Zugriff in den iPhone-Einstellungen erlauben"
        case .unsupported: message = "Bluetooth LE wird nicht unterstützt"
        default: message = "Bluetooth wird vorbereitet …"
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        guard self.peripheral == nil || !connected else { return }
        guard peripheral.name == "Gartensteuerung" || advertisementData[CBAdvertisementDataLocalNameKey] as? String == "Gartensteuerung" else { return }
        self.peripheral = peripheral
        peripheral.delegate = self
        scanning = false
        central.stopScan()
        message = "Verbinde mit Gartensteuerung …"
        central.connect(peripheral, options: nil)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        connected = true
        message = "Bluetooth verbunden"
        reconnectTimer?.invalidate()
        subscribe(to: peripheral)
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        connected = false
        stopStatusRefresh()
        self.peripheral = nil
        resetCommandQueue()
        message = "Verbindung fehlgeschlagen – neuer Versuch"
        scheduleReconnect()
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        connected = false
        stopStatusRefresh()
        commandCharacteristic = nil
        statusCharacteristic = nil
        self.peripheral = nil
        resetCommandQueue()
        if windowSettingsSaving {
            windowSettingsTimeoutTimer?.invalidate()
            windowSettingsTimeoutTimer = nil
            windowSettingsSaving = false
            pendingWindowOpen = nil
            pendingWindowClose = nil
            windowSettingsMessage = "Fehler: Bluetooth-Verbindung während des Speicherns getrennt."
        }
        message = "Verbindung getrennt – suche erneut"
        scheduleReconnect()
    }
}

extension BluetoothController: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard error == nil, let services = peripheral.services else {
            message = "Bluetooth-Dienst nicht gefunden"
            return
        }
        for service in services where service.uuid == serviceID {
            peripheral.discoverCharacteristics([commandID, statusID], for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard error == nil, let characteristics = service.characteristics else {
            message = "Bluetooth-Kanäle nicht gefunden"
            return
        }
        for characteristic in characteristics {
            if characteristic.uuid == commandID { commandCharacteristic = characteristic }
            if characteristic.uuid == statusID {
                statusCharacteristic = characteristic
                peripheral.setNotifyValue(true, for: characteristic)
                peripheral.readValue(for: characteristic)
                startStatusRefresh()
            }
        }
        message = "Verbunden – empfange Anlagendaten"
        sendNextCommand()
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        guard characteristic.uuid == commandID else { return }
        commandTimeoutTimer?.invalidate()
        commandTimeoutTimer = nil
        waitingForWriteResponse = false

        if let error {
            pendingCommands.removeAll()
            commandInProgress = false
            message = "Befehl fehlgeschlagen: \(error.localizedDescription)"
            return
        }

        if !pendingCommands.isEmpty {
            pendingCommands.removeFirst()
        }
        message = "Befehl bestätigt – warte auf Anlagenstatus"
        sendNextCommand()
    }

    func peripheralIsReady(toSendWriteWithoutResponse peripheral: CBPeripheral) {
        sendNextCommand()
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard error == nil, characteristic.uuid == statusID, let data = characteristic.value else { return }
        do {
            let decoded = try JSONDecoder().decode(PlasteStatus.self, from: data)
            status = decoded
            lastUpdate = Date()
            if windowSettingsSaving,
               let sollAuf = pendingWindowOpen,
               let sollZu = pendingWindowClose,
               let istAuf = decoded.window_auto_open_c,
               let istZu = decoded.window_auto_close_c,
               abs(istAuf - sollAuf) < 0.06,
               abs(istZu - sollZu) < 0.06 {
                windowSettingsTimeoutTimer?.invalidate()
                windowSettingsTimeoutTimer = nil
                windowSettingsSaving = false
                pendingWindowOpen = nil
                pendingWindowClose = nil
                windowSettingsMessage = "Einstellungen erfolgreich im Haupt-ESP32-C3 gespeichert."
            }
            if !commandInProgress {
                message = "Daten werden live empfangen"
            }
        } catch {
            // Ungültige oder unvollständige Statuspakete ignorieren.
        }
    }
}
