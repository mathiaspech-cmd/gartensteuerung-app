import SwiftUI
import Combine
import ActivityKit
import AlarmKit
import CoreLocation
import AVFoundation
import BackgroundTasks

struct ClockAlarmMetadata: AlarmMetadata, Codable, Hashable { }

private let weatherTaskID = "de.mathiaspech.uhransage.wetter"
private let weatherSoundName = "Wetter7.caf"
private let weatherAlarmID = UUID(uuidString: "00000000-0000-0000-0000-000000000007")!

@MainActor
final class LocationProvider: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocation, Error>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func requestLocation() async throws -> CLLocation {
        let status = manager.authorizationStatus
        if status == .denied || status == .restricted {
            throw NSError(domain: "UhrAnsage", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Bitte erlaube den Standortzugriff in den iPhone-Einstellungen."])
        }
        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            if status == .notDetermined {
                manager.requestWhenInUseAuthorization()
            } else {
                manager.requestLocation()
            }
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            if continuation != nil { manager.requestLocation() }
        case .denied, .restricted:
            continuation?.resume(throwing: NSError(domain: "UhrAnsage", code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Standortzugriff wurde nicht erlaubt."]))
            continuation = nil
        default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        continuation?.resume(returning: location)
        continuation = nil
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        continuation?.resume(throwing: error)
        continuation = nil
    }
}

private struct WeatherResponse: Decodable {
    struct Current: Decodable {
        let temperature_2m: Double
        let apparent_temperature: Double?
        let weather_code: Int
        let precipitation: Double?
    }
    struct Daily: Decodable {
        let temperature_2m_max: [Double]
        let temperature_2m_min: [Double]
        let precipitation_probability_max: [Int]?
    }
    let current: Current
    let daily: Daily
}

@MainActor
private final class WeatherSpeaker {
    static func makeWeatherAudio(latitude: Double, longitude: Double) async throws -> String {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(latitude)),
            URLQueryItem(name: "longitude", value: String(longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,apparent_temperature,weather_code,precipitation"),
            URLQueryItem(name: "daily", value: "temperature_2m_max,temperature_2m_min,precipitation_probability_max"),
            URLQueryItem(name: "forecast_days", value: "1"),
            URLQueryItem(name: "timezone", value: "auto")
        ]
        let (data, _) = try await URLSession.shared.data(from: components.url!)
        let weather = try JSONDecoder().decode(WeatherResponse.self, from: data)
        let place = try await cityName(latitude: latitude, longitude: longitude)
        let temp = Int(weather.current.temperature_2m.rounded())
        let low = Int((weather.daily.temperature_2m_min.first ?? Double(temp)).rounded())
        let high = Int((weather.daily.temperature_2m_max.first ?? Double(temp)).rounded())
        let rain = weather.daily.precipitation_probability_max?.first ?? 0
        let description = weatherDescription(weather.current.weather_code)
        let phrase = "Guten Morgen! Es ist 7 Uhr. Das Wetter an deinem aktuellen Standort bei \(place): \(description), derzeit \(temp) Grad. Heute werden es zwischen \(low) und \(high) Grad. Die Regenwahrscheinlichkeit beträgt \(rain) Prozent. Ich wünsche dir einen schönen Tag."
        try await createSpeechFile(text: phrase)
        return phrase
    }

    private static func cityName(latitude: Double, longitude: Double) async throws -> String {
        var c = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/reverse")!
        c.queryItems = [
            URLQueryItem(name: "latitude", value: String(latitude)),
            URLQueryItem(name: "longitude", value: String(longitude)),
            URLQueryItem(name: "language", value: "de"),
            URLQueryItem(name: "format", value: "json")
        ]
        // Reverse geocoding is optional; the weather still works if no place name is returned.
        guard let url = c.url,
              let (data, _) = try? await URLSession.shared.data(from: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = object["results"] as? [[String: Any]],
              let first = results.first else { return "deiner Umgebung" }
        return (first["name"] as? String) ?? "deiner Umgebung"
    }

    private static func weatherDescription(_ code: Int) -> String {
        switch code {
        case 0: return "klarer Himmel"
        case 1: return "überwiegend sonnig"
        case 2: return "leicht bewölkt"
        case 3: return "bewölkt"
        case 45, 48: return "neblig"
        case 51...57: return "Nieselregen"
        case 61...67: return "Regen"
        case 71...77: return "Schnee"
        case 80...82: return "Regenschauer"
        case 85, 86: return "Schneeschauer"
        case 95...99: return "Gewitter"
        default: return "wechselhaft"
        }
    }

    private static func createSpeechFile(text: String) async throws {
        let folder = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Sounds", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(weatherSoundName)
        try? FileManager.default.removeItem(at: url)

        let synthesizer = AVSpeechSynthesizer()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "de-DE")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            var audioFile: AVAudioFile?
            var finished = false
            synthesizer.write(utterance) { buffer in
                guard let pcm = buffer as? AVAudioPCMBuffer else { return }
                if pcm.frameLength == 0 {
                    if !finished {
                        finished = true
                        continuation.resume()
                    }
                    return
                }
                do {
                    if audioFile == nil {
                        audioFile = try AVAudioFile(forWriting: url, settings: pcm.format.settings)
                    }
                    try audioFile?.write(from: pcm)
                } catch {
                    if !finished {
                        finished = true
                        continuation.resume(throwing: error)
                    }
                }
            }
        }
    }
}

@available(iOS 26.1, *)
@MainActor
final class AlarmViewModel: ObservableObject {
    @Published var status = "Noch nicht eingerichtet"
    @Published var isWorking = false
    @Published var weatherStatus = "Wetteransage noch nicht vorbereitet"
    private let manager = AlarmManager.shared
    private let location = LocationProvider()

    private func phrase(_ hour: Int) -> String {
        switch hour {
        case 9: return "Es ist 9 Uhr Frühstück"
        case 12: return "Es ist 12 Uhr Mittag"
        case 16: return "Es ist 16 Uhr Feierabend"
        default: return "Es ist \(hour) Uhr"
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
                let existing = Set(try manager.alarms.map(\.id))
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
                    let soundName = hour == 7 ? weatherSoundName : "Ansage\(hour).caf"
                    let config = AlarmManager.AlarmConfiguration.alarm(
                        schedule:.relative(schedule), attributes:attributes,
                        sound:AlertConfiguration.AlertSound.named(soundName))
                    let _ = try await manager.schedule(id:id, configuration:config)
                    added += 1
                }
                status = added == 0 ? "Die Ansagen sind bereits eingerichtet." : "\(added) stündliche Ansagen eingerichtet."
                await refreshWeather()
                WeatherBackground.scheduleNext()
            } catch {
                status = "Fehler beim Einrichten: \(error.localizedDescription)"
            }
        }
    }

    func refreshWeather() async {
        do {
            let current = try await location.requestLocation()
            UserDefaults.standard.set(current.coordinate.latitude, forKey: "weatherLatitude")
            UserDefaults.standard.set(current.coordinate.longitude, forKey: "weatherLongitude")
            let _ = try await WeatherSpeaker.makeWeatherAudio(
                latitude: current.coordinate.latitude, longitude: current.coordinate.longitude)
            try await replaceSevenOClockAlarm()
            weatherStatus = "Wetteransage für deinen aktuellen Standort ist vorbereitet."
        } catch {
            weatherStatus = "Wetter konnte nicht aktualisiert werden: \(error.localizedDescription)"
        }
    }

    func refreshWeatherInBackground() async {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: "weatherLatitude") != nil,
              defaults.object(forKey: "weatherLongitude") != nil else { return }
        do {
            let lat = defaults.double(forKey: "weatherLatitude")
            let lon = defaults.double(forKey: "weatherLongitude")
            _ = try await WeatherSpeaker.makeWeatherAudio(latitude: lat, longitude: lon)
            try await replaceSevenOClockAlarm()
        } catch {
            // The last successfully prepared weather recording remains in place.
        }
    }

    private func replaceSevenOClockAlarm() async throws {
        let existing = Set(try manager.alarms.map(\.id))
        if existing.contains(weatherAlarmID) { try await manager.cancel(id: weatherAlarmID) }
        let days: [Locale.Weekday] = [.monday,.tuesday,.wednesday,.thursday,.friday,.saturday,.sunday]
        let time = Alarm.Schedule.Relative.Time(hour: 7, minute: 0)
        let schedule = Alarm.Schedule.Relative(time: time, repeats: .weekly(days))
        let alert = AlarmPresentation.Alert(title: "Guten Morgen! Hier ist das Wetter.")
        let attributes = AlarmAttributes<ClockAlarmMetadata>(
            presentation: AlarmPresentation(alert: alert),
            metadata: ClockAlarmMetadata(), tintColor: .orange)
        let config = AlarmManager.AlarmConfiguration.alarm(
            schedule: .relative(schedule), attributes: attributes,
            sound: .named(weatherSoundName))
        try await manager.schedule(id: weatherAlarmID, configuration: config)
    }
}

enum WeatherBackground {
    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: weatherTaskID, using: nil) { task in
            guard let task = task as? BGAppRefreshTask else { return }
            scheduleNext()
            Task { @MainActor in
                let model = AlarmViewModel()
                await model.refreshWeatherInBackground()
                task.setTaskCompleted(success: true)
            }
        }
    }

    static func scheduleNext() {
        let request = BGAppRefreshTaskRequest(identifier: weatherTaskID)
        var date = Calendar.current.date(bySettingHour: 5, minute: 0, second: 0, of: Date())!
        if date <= Date() { date = Calendar.current.date(byAdding: .day, value: 1, to: date)! }
        request.earliestBeginDate = date
        try? BGTaskScheduler.shared.submit(request)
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
                Text("07:00  Wetter am aktuellen Standort")
                Text("09:00  Frühstück")
                Text("12:00  Mittag")
                Text("16:00  Feierabend")
            }.frame(maxWidth:.infinity,alignment:.leading).padding().background(.thinMaterial,in:RoundedRectangle(cornerRadius:16))
            Button(action:model.setup) {
                if model.isWorking { ProgressView().tint(.white) }
                else { Text("Stundenansagen einschalten").fontWeight(.semibold) }
            }.buttonStyle(.borderedProminent).tint(.orange).disabled(model.isWorking)
            Button {
                Task { await model.refreshWeather() }
            } label: {
                Label("Wetter jetzt aktualisieren", systemImage: "location.fill")
            }.buttonStyle(.bordered)
            Text(model.status).font(.footnote).multilineTextAlignment(.center).foregroundStyle(.secondary)
            Text(model.weatherStatus).font(.footnote).multilineTextAlignment(.center).foregroundStyle(.secondary)
        }.padding(24)
    }
}
