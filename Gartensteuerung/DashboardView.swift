import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var bluetooth: BluetoothController
    @State private var showWindowSettings = false

    private var windowText: String {
        switch bluetooth.status?.window ?? "UNBEKANNT" {
        case "GESCHLOSSEN": return "Geschlossen"
        case "OFFEN": return "Offen"
        case "FAEHRT AUF": return "Fährt auf"
        case "FAEHRT ZU": return "Fährt zu"
        default: return "Unbekannt"
        }
    }

    private var fanIsOn: Bool { bluetooth.status?.fan == "ON" }
    private var extraRelayIsOn: Bool { bluetooth.status?.extra_relay == "ON" }
    private var extraRelayText: String {
        switch bluetooth.status?.extra_relay ?? "UNKNOWN" {
        case "ON": return "Eingeschaltet"
        case "OFF": return "Ausgeschaltet"
        default: return "Status unbekannt"
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(colors: [Color(red: 0.015, green: 0.045, blue: 0.075), Color(red: 0.035, green: 0.10, blue: 0.14), Color(red: 0.01, green: 0.025, blue: 0.05)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    .ignoresSafeArea()
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 15) {
                        header
                        liveBanner
                        HStack(spacing: 12) {
                            TemperatureCard(title: "Außentemperatur", value: bluetooth.status?.temperature_outside, icon: "sun.max.fill", tint: .cyan)
                            TemperatureCard(title: "Innentemperatur", value: bluetooth.status?.temperature_inside, icon: "house.fill", tint: .orange)
                        }
                        windowCard
                        fanCard
                        extraSwitchCard
                        connectionCard
                        footer
                    }
                    .padding(.horizontal, 15)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showWindowSettings) { WindowAutomationSettingsView().environmentObject(bluetooth) }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "leaf.fill")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(Color.green)
                .shadow(color: .green.opacity(0.45), radius: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text("Gartensteuerung")
                    .font(.system(size: 27, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                Text("Dein Garten auf einen Blick")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.55))
            }
            Spacer()
            Button { showWindowSettings = true } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(.cyan)
                    .frame(width: 48, height: 48)
                    .background(.white.opacity(0.09), in: Circle())
                    .overlay(Circle().stroke(.cyan.opacity(0.35), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Fensterautomatik einstellen")
        }
        .padding(.vertical, 7)
    }

    private var liveBanner: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(bluetooth.connected ? Color.green : Color.orange)
                .frame(width: 12, height: 12)
                .shadow(color: (bluetooth.connected ? Color.green : Color.orange).opacity(0.8), radius: 8)
            Text(bluetooth.connected ? "Daten werden live empfangen" : bluetooth.message)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .lineLimit(1)
            Spacer(minLength: 2)
            Image(systemName: "antenna.radiowaves.left.and.right")
                .font(.title2.bold())
                .foregroundStyle(.cyan)
        }
        .padding(.horizontal, 17)
        .padding(.vertical, 15)
        .background(LinearGradient(colors: [Color.green.opacity(0.22), Color(red: 0.02, green: 0.22, blue: 0.18).opacity(0.7)], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 19))
        .overlay(RoundedRectangle(cornerRadius: 19).stroke(bluetooth.connected ? Color.green.opacity(0.7) : Color.orange.opacity(0.55), lineWidth: 1.3))
    }

    private var windowCard: some View {
        VStack(alignment: .leading, spacing: 15) {
            sectionHeading("Fenster", symbol: "window.casement")
            HStack(spacing: 12) {
                Image(systemName: windowText == "Geschlossen" ? "checkmark.circle.fill" : "window.casement")
                    .font(.system(size: 31, weight: .medium))
                    .foregroundStyle(windowText == "Unbekannt" ? .orange : .green)
                VStack(alignment: .leading, spacing: 3) {
                    Text(windowText)
                        .font(.title3.bold())
                        .foregroundStyle(.white)
                    if let detail = bluetooth.status?.window_detail, !detail.isEmpty {
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(detail.contains("Sicherheitspause") ? .orange : .white.opacity(0.65))
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text("Fensterstatus")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.55))
                    }
                }
                Spacer()
            }
            HStack(spacing: 10) {
                CommandButton(title: "Öffnen", symbol: "arrow.up", color: Color(red: 0.02, green: 0.48, blue: 0.78), disabled: !bluetooth.connected) {
                    bluetooth.send("WINDOW_OPEN")
                }
                CommandButton(title: "Schließen", symbol: "arrow.down", color: Color(red: 0.42, green: 0.20, blue: 0.72), disabled: !bluetooth.connected) {
                    bluetooth.send("WINDOW_CLOSE")
                }
            }
            if let open = bluetooth.status?.window_auto_open_c, let close = bluetooth.status?.window_auto_close_c {
                Text("Automatik: Öffnen ab \(open, specifier: "%.1f") °C · Schließen bis \(close, specifier: "%.1f") °C")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
        .gardenPanel(stroke: Color.cyan.opacity(0.45))
    }

    private var fanCard: some View {
        VStack(alignment: .leading, spacing: 15) {
            sectionHeading("Ventilator", symbol: "fanblades.fill")
            HStack {
                HStack(spacing: 9) {
                    Image(systemName: "fanblades.fill")
                        .font(.system(size: 27))
                        .foregroundStyle(fanIsOn ? .green : .white.opacity(0.6))
                    Text(fanIsOn ? "Eingeschaltet" : (bluetooth.status?.fan == "OFF" ? "Ausgeschaltet" : "Status unbekannt"))
                        .font(.headline)
                        .foregroundStyle(.white)
                }
                Spacer()
                Text(fanIsOn ? "EIN" : "AUS")
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(fanIsOn ? Color.green.opacity(0.2) : Color.white.opacity(0.09), in: Capsule())
                    .foregroundStyle(fanIsOn ? .green : .white.opacity(0.7))
            }
            HStack(spacing: 10) {
                CommandButton(title: "Einschalten", symbol: "power", color: .green, disabled: !bluetooth.connected) {
                    bluetooth.send("FAN_ON")
                }
                CommandButton(title: "Ausschalten", symbol: "power", color: .red, disabled: !bluetooth.connected) {
                    bluetooth.send("FAN_OFF")
                }
            }
        }
        .gardenPanel(stroke: Color.blue.opacity(0.38))
    }

    // Zusatz-Relais: ESP-01S auf HW-598, erreichbar ueber den Haupt-ESP32-C3.
    private var extraSwitchCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            sectionHeading("Zusatzrelais", symbol: "switch.2")
            HStack {
                Image(systemName: "power")
                    .font(.system(size: 25, weight: .semibold))
                    .foregroundStyle(extraRelayIsOn ? .green : .white.opacity(0.6))
                VStack(alignment: .leading, spacing: 3) {
                    Text(extraRelayText)
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("ESP-01S · HW-598")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.55))
                }
                Spacer()
                Text(extraRelayIsOn ? "EIN" : "AUS")
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(extraRelayIsOn ? Color.green.opacity(0.2) : Color.white.opacity(0.09), in: Capsule())
                    .foregroundStyle(extraRelayIsOn ? .green : .white.opacity(0.7))
            }
            HStack(spacing: 10) {
                CommandButton(title: "Einschalten", symbol: "power", color: .green, disabled: !bluetooth.connected) {
                    bluetooth.send("RELAY_ON")
                }
                CommandButton(title: "Ausschalten", symbol: "power", color: .red, disabled: !bluetooth.connected) {
                    bluetooth.send("RELAY_OFF")
                }
            }
        }
        .gardenPanel(stroke: Color.green.opacity(0.38))
    }

    private var connectionCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            sectionHeading("Verbindung", symbol: "network")
            connectionRow("Bluetooth", value: bluetooth.connected ? "Verbunden" : "Getrennt", good: bluetooth.connected)
            connectionRow("WLAN am Hauptgerät", value: wifiText, good: bluetooth.status?.wifi == true)
            connectionRow("IP-Adresse", value: bluetooth.status?.ip ?? "—")
            connectionRow("Letzte Aktualisierung", value: bluetooth.lastUpdate?.formatted(date: .omitted, time: .standard) ?? "—")
        }
        .gardenPanel(stroke: Color.white.opacity(0.16))
    }

    private func sectionHeading(_ title: String, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .font(.headline.weight(.bold))
            .foregroundStyle(.white.opacity(0.92))
    }

    private func connectionRow(_ title: String, value: String, good: Bool? = nil) -> some View {
        HStack {
            Text(title).foregroundStyle(.white.opacity(0.62))
            Spacer()
            Text(value).fontWeight(.semibold).foregroundStyle(good == nil ? .white : (good! ? .green : .orange))
        }
        .font(.caption)
    }

    private var wifiText: String {
        bluetooth.status?.wifi == true ? "Verbunden" : (bluetooth.status?.wifi == false ? "Getrennt" : "Unbekannt")
    }

    private var footer: some View {
        Text("Gartensteuerung · Lokale Bedienung über Bluetooth")
            .font(.caption2)
            .foregroundStyle(.white.opacity(0.38))
            .padding(.top, 2)
    }
}

private struct TemperatureCard: View {
    let title: String
    let value: Double?
    let icon: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(tint)
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(.white.opacity(0.72))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(value.map { String(format: "%.1f °C", $0) } ?? "— °C")
                .font(.system(size: 27, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
        .padding(15)
        .background(LinearGradient(colors: [tint.opacity(0.25), tint.opacity(0.07), Color.white.opacity(0.035)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 21))
        .overlay(RoundedRectangle(cornerRadius: 21).stroke(tint.opacity(0.55), lineWidth: 1.1))
    }
}

private struct CommandButton: View {
    let title: String
    let symbol: String
    let color: Color
    let disabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 7) {
                Image(systemName: symbol).font(.system(size: 20, weight: .bold))
                Text(title).font(.caption.weight(.bold)).lineLimit(1).minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 62)
            .foregroundStyle(.white.opacity(disabled ? 0.4 : 1))
            .background(LinearGradient(colors: [color.opacity(disabled ? 0.22 : 0.82), color.opacity(disabled ? 0.12 : 0.52)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(color.opacity(disabled ? 0.18 : 0.8), lineWidth: 1.1))
        }
        .disabled(disabled)
    }
}

private extension View {
    func gardenPanel(stroke: Color) -> some View {
        self
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [Color.white.opacity(0.105), Color.white.opacity(0.045)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 23))
            .overlay(RoundedRectangle(cornerRadius: 23).stroke(stroke, lineWidth: 1))
            .shadow(color: .black.opacity(0.18), radius: 12, x: 0, y: 6)
    }
}


struct WindowAutomationSettingsView: View {
    @EnvironmentObject private var bluetooth: BluetoothController
    @Environment(\.dismiss) private var dismiss
    @State private var openTemperature = "30.0"
    @State private var closeTemperature = "28.0"
    @State private var info = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Fensterautomatik") {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("Fenster öffnen ab").font(.subheadline.weight(.semibold))
                        HStack {
                            TextField("z. B. 30,0", text: $openTemperature).keyboardType(.decimalPad)
                            Text("°C").foregroundStyle(.secondary)
                        }
                    }
                    VStack(alignment: .leading, spacing: 7) {
                        Text("Fenster schließen bis").font(.subheadline.weight(.semibold))
                        HStack {
                            TextField("z. B. 28,0", text: $closeTemperature).keyboardType(.decimalPad)
                            Text("°C").foregroundStyle(.secondary)
                        }
                    }
                    Text("Der Öffnungswert muss höher sein als der Schließwert. Erlaubt sind −10 bis 60 °C.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section {
                    Button { save() } label: {
                        HStack {
                            Spacer()
                            if bluetooth.windowSettingsSaving { ProgressView().padding(.trailing, 5) }
                            Text("Einstellungen speichern").fontWeight(.semibold)
                            Spacer()
                        }
                    }
                    .disabled(!bluetooth.connected || bluetooth.commandInProgress || bluetooth.windowSettingsSaving)
                    if !bluetooth.connected {
                        Label("Bitte zuerst Bluetooth verbinden.", systemImage: "bluetooth")
                            .font(.caption).foregroundStyle(.orange)
                    }
                    if !info.isEmpty {
                        Text(info).font(.caption).foregroundStyle(.red)
                    }
                    if !bluetooth.windowSettingsMessage.isEmpty {
                        Text(bluetooth.windowSettingsMessage).font(.caption)
                            .foregroundStyle(bluetooth.windowSettingsSaving ? .orange :
                                (bluetooth.windowSettingsMessage.hasPrefix("Fehler") ? .red : .green))
                    }
                }
            }
            .navigationTitle("Einstellungen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Fertig") { dismiss() } } }
            .onAppear {
                if let value = bluetooth.status?.window_auto_open_c {
                    openTemperature = String(format: "%.1f", value)
                }
                if let value = bluetooth.status?.window_auto_close_c {
                    closeTemperature = String(format: "%.1f", value)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func save() {
        let openText = openTemperature.replacingOccurrences(of: ",", with: ".")
        let closeText = closeTemperature.replacingOccurrences(of: ",", with: ".")
        guard let open = Double(openText), let close = Double(closeText),
              open.isFinite, close.isFinite,
              (-10.0...60.0).contains(open), (-10.0...60.0).contains(close),
              open > close else {
            info = "Fehler: Öffnen muss höher als Schließen sein (je −10 bis 60 °C)."
            return
        }
        bluetooth.saveWindowAutomation(open: open, close: close)
        info = ""
    }
}
