import SwiftUI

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
                            if bluetooth.commandInProgress { ProgressView().padding(.trailing, 5) }
                            Text("Einstellungen speichern").fontWeight(.semibold)
                            Spacer()
                        }
                    }
                    .disabled(!bluetooth.connected || bluetooth.commandInProgress)
                    if !bluetooth.connected {
                        Label("Bitte zuerst Bluetooth verbinden.", systemImage: "bluetooth")
                            .font(.caption).foregroundStyle(.orange)
                    }
                    if !info.isEmpty {
                        Text(info).font(.caption)
                            .foregroundStyle(info.hasPrefix("Fehler") ? .red : .green)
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
        bluetooth.send("SET_WINDOW_AUTO:\(open):\(close)")
        info = "Werte werden an den Haupt-ESP32-C3 gesendet."
    }
}
