import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var bluetooth: BluetoothController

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

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header
                    liveBanner
                    HStack(spacing: 12) {
                        TemperatureCard(title: "AUSSEN", value: bluetooth.status?.temperature_outside, icon: "sun.max.fill", tint: .orange)
                        TemperatureCard(title: "INNEN", value: bluetooth.status?.temperature_inside, icon: "house.fill", tint: .cyan)
                    }
                    windowCard
                    fanCard
                    extraSwitchCard
                    connectionCard
                    footer
                }
                .padding(16)
            }
            .background(Color(red: 0.035, green: 0.055, blue: 0.09).ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 5) {
                Text("GARTENSTEUERUNG").font(.system(size: 25, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                HStack(spacing: 6) {
                    Circle().fill(bluetooth.connected ? .green : .orange).frame(width: 8, height: 8)
                    Text(bluetooth.message).font(.caption).foregroundStyle(.white.opacity(0.75)).lineLimit(1)
                }
            }
            Spacer()
            Image(systemName: "bluetooth").font(.system(size: 24, weight: .semibold)).foregroundStyle(.cyan)
                .padding(13).background(.white.opacity(0.08), in: Circle())
        }
        .padding(.vertical, 8)
    }

    private var liveBanner: some View {
        HStack(spacing: 12) {
            Circle().fill(bluetooth.connected ? Color.green : Color.orange).frame(width: 11, height: 11)
                .shadow(color: (bluetooth.connected ? Color.green : Color.orange).opacity(0.7), radius: 7)
            VStack(alignment: .leading, spacing: 3) {
                Text(bluetooth.connected ? "LIVE-VERBINDUNG" : "VERBINDUNG WIRD HERGESTELLT")
                    .font(.caption.bold()).tracking(1).foregroundStyle(.white.opacity(0.7))
                Text(bluetooth.message).font(.subheadline.bold()).foregroundStyle(.white).lineLimit(1)
            }
            Spacer(minLength: 4)
            Image(systemName: "antenna.radiowaves.left.and.right")
                .font(.title2.bold()).foregroundStyle(.cyan)
        }
        .padding(.horizontal, 16).padding(.vertical, 13)
        .background(LinearGradient(colors: [Color.green.opacity(0.20), Color.cyan.opacity(0.10)], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(bluetooth.connected ? Color.green.opacity(0.55) : Color.orange.opacity(0.45), lineWidth: 1))
    }

    private var windowCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("FENSTER", systemImage: "window.horizontal").font(.headline).foregroundStyle(.white.opacity(0.8))
            HStack(spacing: 10) {
                Image(systemName: windowText == "Geschlossen" ? "checkmark.circle.fill" : "window.horizontal")
                    .font(.system(size: 28)).foregroundStyle(windowText == "Unbekannt" ? .orange : .green)
                Text(windowText).font(.title2.bold()).foregroundStyle(.white)
                Spacer()
            }
            if let detail = bluetooth.status?.window_detail, !detail.isEmpty {
                HStack(alignment: .top, spacing: 9) {
                    Image(systemName: detail.contains("Sicherheitspause") ? "shield.lefthalf.filled" : (detail.contains("fährt") ? "arrow.triangle.2.circlepath" : "info.circle"))
                        .foregroundStyle(detail.contains("Sicherheitspause") ? .orange : .cyan)
                        .font(.headline)
                    Text(detail)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(detail.contains("Sicherheitspause") ? .orange : .white.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
            }
            HStack(spacing: 10) {
                CommandButton(title: "Öffnen", symbol: "arrow.up", color: .blue, disabled: !bluetooth.connected) { bluetooth.send("WINDOW_OPEN") }
                CommandButton(title: "Schließen", symbol: "arrow.down", color: .indigo, disabled: !bluetooth.connected) { bluetooth.send("WINDOW_CLOSE") }
            }
            if let open = bluetooth.status?.window_auto_open_c, let close = bluetooth.status?.window_auto_close_c {
                Text("Automatik: Öffnen ab \(open, specifier: "%.1f") °C · Schließen bis \(close, specifier: "%.1f") °C")
                    .font(.caption).foregroundStyle(.white.opacity(0.6))
            }
        }
        .padding(16).background(Color.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 22))
    }

    private var fanCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("VENTILATOR", systemImage: "fanblades.fill").font(.headline).foregroundStyle(.white.opacity(0.8))
            HStack {
                Text(fanIsOn ? "Eingeschaltet" : (bluetooth.status?.fan == "OFF" ? "Ausgeschaltet" : "Status unbekannt"))
                    .font(.title3.bold()).foregroundStyle(.white)
                Spacer()
                Text(fanIsOn ? "EIN" : "AUS").font(.caption.bold()).padding(.horizontal, 12).padding(.vertical, 7)
                    .background(fanIsOn ? Color.green.opacity(0.2) : Color.gray.opacity(0.2), in: Capsule())
                    .foregroundStyle(fanIsOn ? .green : .white.opacity(0.75))
            }
            HStack(spacing: 10) {
                CommandButton(title: "EIN", symbol: "power", color: .blue, disabled: !bluetooth.connected) {
                    bluetooth.send("FAN_ON")
                }
                CommandButton(title: "AUS", symbol: "power", color: .red, disabled: !bluetooth.connected) {
                    bluetooth.send("FAN_OFF")
                }
            }
        }
        .padding(16).background(Color.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 22))
    }

    // Platzhalter für einen späteren zusätzlichen ESP-Schalter.
    // Die Tasten bleiben deaktiviert, bis dessen ESP und Befehle eingerichtet sind.
    private var extraSwitchCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("ZUSÄTZLICHER SCHALTER", systemImage: "switch.2")
                .font(.headline).foregroundStyle(.white.opacity(0.8))
            HStack {
                Text("Noch nicht eingerichtet")
                    .font(.subheadline.bold()).foregroundStyle(.white.opacity(0.75))
                Spacer()
                Text("OFFLINE")
                    .font(.caption.bold()).padding(.horizontal, 12).padding(.vertical, 7)
                    .background(Color.gray.opacity(0.2), in: Capsule())
                    .foregroundStyle(.white.opacity(0.6))
            }
            HStack(spacing: 10) {
                CommandButton(title: "EIN", symbol: "power", color: .blue, disabled: true) {}
                CommandButton(title: "AUS", symbol: "power", color: .red, disabled: true) {}
            }
            Text("Für einen weiteren ESP32-C3 vorbereitet. Sobald das Gerät eingerichtet ist, aktivieren wir die Steuerung.")
                .font(.caption).foregroundStyle(.white.opacity(0.55))
        }
        .padding(16).background(Color.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 22))
    }

    private var connectionCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label("ANLAGENVERBINDUNG", systemImage: "network").font(.headline).foregroundStyle(.white.opacity(0.8))
            HStack { Text("Bluetooth"); Spacer(); Text(bluetooth.connected ? "Verbunden" : "Getrennt").foregroundStyle(bluetooth.connected ? .green : .orange) }
            HStack { Text("WLAN am Hauptgerät"); Spacer(); Text(wifiText).foregroundStyle(wifiColor) }
            HStack { Text("IP-Adresse"); Spacer(); Text(bluetooth.status?.ip ?? "—").monospaced().foregroundStyle(.white.opacity(0.8)) }
            HStack { Text("Letzte Aktualisierung"); Spacer(); Text(bluetooth.lastUpdate?.formatted(date: .omitted, time: .standard) ?? "—").foregroundStyle(.white.opacity(0.8)) }
        }
        .font(.subheadline).foregroundStyle(.white.opacity(0.75))
        .padding(16).background(Color.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 22))
    }

    private var wifiText: String { bluetooth.status?.wifi == true ? "Verbunden" : (bluetooth.status?.wifi == false ? "Getrennt" : "Unbekannt") }
    private var wifiColor: Color { bluetooth.status?.wifi == true ? .green : .orange }

    private var footer: some View {
        Text("Die Bedienung erfolgt direkt per Bluetooth. Die anderen Garten-ESP bleiben unverändert.")
            .font(.footnote).multilineTextAlignment(.center).foregroundStyle(.white.opacity(0.45)).padding(.horizontal, 12)
    }
}

private struct TemperatureCard: View {
    let title: String
    let value: Double?
    let icon: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: icon).font(.title2).foregroundStyle(tint)
            Text(title).font(.caption.bold()).tracking(1).foregroundStyle(.white.opacity(0.6))
            Text(value.map { String(format: "%.1f °C", $0) } ?? "— °C")
                .font(.system(size: 27, weight: .bold, design: .rounded)).foregroundStyle(.white).minimumScaleFactor(0.75).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16).background(LinearGradient(colors: [tint.opacity(0.18), Color.white.opacity(0.055)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 22))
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
            Label(title, systemImage: symbol).font(.subheadline.bold()).frame(maxWidth: .infinity).padding(.vertical, 14)
                .foregroundStyle(.white).background(color.opacity(disabled ? 0.3 : 0.9), in: RoundedRectangle(cornerRadius: 14))
        }
        .disabled(disabled)
    }
}
