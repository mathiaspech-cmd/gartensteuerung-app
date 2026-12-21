import SwiftUI
import Combine
import ActivityKit
import AlarmKit

struct ClockAlarmMetadata: AlarmMetadata, Codable, Hashable { }

@available(iOS 26.1, *)
@MainActor final class AlarmViewModel: ObservableObject {
    @Published var status = "Noch nicht eingerichtet"
    @Published var isWorking = false
    private let manager = AlarmManager.shared

    private func phrase(_ hour: Int) -> String {
        switch hour {
        case 9: return "Es ist 9 Uhr Frühstück"
        case 12: return "Es ist 12 Uhr Mittag"
        case 16: return "Es ist 16 Uhr Feierabend"
        default: return "Es ist \\(hour) Uhr"
        }
    }

    func setup() {
        guard !isWorking else { return }
        isWorking = true
        status = "Alarmberechtigung wird angefragt …"
        Task {
            defer { isWorking = false }
            do {
                let authorization = try await manager.requestAuthorization()
                guard authorization == .authorized else {
                    status = "Bitte erlaube Uhr-Ansage den Zugriff auf Alarme."
                    return
                }
                let existing = Set(try manager.alarms.map(\\.id))
                var added = 0
                let weekdays: [Locale.Weekday] = [.monday,.tuesday,.wednesday,.thursday,.friday,.saturday,.sunday]
                for hour in 7...22 {
                    let id = UUID(uuidString: String(format:"00000000-0000-0000-0000-%012d",hour))!
                    if existing.contains(id) { continue }
                    let time = Alarm.Schedule.Relative.Time(hour: hour, minute: 0)
                    let recurrence = Alarm.Schedule.Relative.Recurrence.weekly(weekdays)
                    let schedule = Alarm.Schedule.Relative(time: time, repeats: recurrence)
                    let alert = AlarmPresentation.Alert(title:LocalizedStringResource(stringLiteral: phrase(hour)))
                    let attributes = AlarmAttributes<ClockAlarmMetadata>(
                        presentation:AlarmPresentation(alert:alert),
                        metadata:ClockAlarmMetadata(),
                        tintColor:.orange)
                    let sound = AlertConfiguration.AlertSound.named("Ansage\\(hour).caf")
                    let config = AlarmManager.AlarmConfiguration.alarm(
                        schedule:.relative(schedule), attributes:attributes, sound:sound)
                    let _ = try await manager.schedule(id:id, configuration:config)
                    added += 1
                }
                status = added == 0 ? "Die Ansagen sind bereits eingerichtet." : "\\(added) stündliche Ansagen eingerichtet."
            } catch {
                status = "Fehler beim Einrichten: \\(error.localizedDescription)"
            }
        }
    }
}

@available(iOS 26.1, *)
struct ContentView: View {
    @StateObject private var model = AlarmViewModel()
    var body: some View {
        VStack(spacing:22) {
            Image(systemName:"clock.badge").font(.system(size:58)).foregroundStyle(.orange)
            Text("Uhr-Ansage").font(.largeTitle.bold())
            Text("Jede volle Stunde von 7 bis 22 Uhr").multilineTextAlignment(.center).foregroundStyle(.secondary)
            VStack(alignment:.leading,spacing:10) {
                Text("Besondere Ansagen").font(.headline)
                Text("09:00  Frühstück")
                Text("12:00  Mittag")
                Text("16:00  Feierabend")
            }.frame(maxWidth:.infinity,alignment:.leading).padding().background(.thinMaterial,in:RoundedRectangle(cornerRadius:16))
            Button(action:model.setup) {
                if model.isWorking { ProgressView().tint(.white) }
                else { Text("Stundenansagen einschalten").fontWeight(.semibold) }
            }.buttonStyle(.borderedProminent).tint(.orange).disabled(model.isWorking)
            Text(model.status).font(.footnote).multilineTextAlignment(.center).foregroundStyle(.secondary)
        }.padding(24)
    }
}