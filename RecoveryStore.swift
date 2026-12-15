import Foundation
import SwiftUI
import UserNotifications

struct DayLog: Codable, Identifiable {
    var id: String { date }
    var date: String
    var cannabisUsed = false
    var cigarettesUsed = false
    var cannabisCraving = 0
    var nicotineCraving = 0
    var mood = "Good"
    var sleepHours = 8.0
    var energy = "Normal"
    var symptoms: [String] = []
    var exercise = "Yes"
    var moneySaved = 0.0
    var trigger = ""
    var notes = ""
}

@MainActor
final class RecoveryStore: ObservableObject {
    @Published var startDate: Date
    @Published var logs: [String: DayLog] = [:]
    @Published var selectedDate = Calendar.current.startOfDay(for: Date())

    private let fileName = "recovery90-data.json"
    private var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(fileName)
    }

    init() {
        let defaults = UserDefaults.standard
        startDate = defaults.object(forKey: "recovery90-start") as? Date
            ?? Calendar.current.startOfDay(for: Date())
        load()
    }

    var selectedKey: String { Self.key(selectedDate) }
    var currentDay: Int {
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: startDate),
                                                    to: Calendar.current.startOfDay(for: Date())).day ?? 0
        return min(90, max(1, days + 1))
    }
    var completedDays: Int { logs.count }
    var moneySaved: Double { logs.values.reduce(0) { $0 + $1.moneySaved } }
    var cannabisStreak: Int { streak(forCannabis: true) }
    var nicotineStreak: Int { streak(forCannabis: false) }

    static func key(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    func log(for date: Date) -> DayLog {
        logs[Self.key(date)] ?? DayLog(date: Self.key(date))
    }

    func save(_ log: DayLog) {
        logs[log.date] = log
        persist()
    }

    func setStartDate(_ date: Date) {
        startDate = Calendar.current.startOfDay(for: date)
        UserDefaults.standard.set(startDate, forKey: "recovery90-start")
        persist()
    }

    func dayNumber(_ date: Date) -> Int {
        let n = (Calendar.current.dateComponents([.day],
            from: Calendar.current.startOfDay(for: startDate),
            to: Calendar.current.startOfDay(for: date)).day ?? -1) + 1
        return n
    }

    func streak(forCannabis: Bool) -> Int {
        var cursor = Calendar.current.startOfDay(for: Date())
        var count = 0
        while cursor >= Calendar.current.startOfDay(for: startDate) {
            guard let item = logs[Self.key(cursor)] else { break }
            let used = forCannabis ? item.cannabisUsed : item.cigarettesUsed
            if used { break }
            count += 1
            guard let previous = Calendar.current.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return count
    }

    func persist() {
        do {
            let data = try JSONEncoder.pretty.encode(Backup(startDate: startDate, logs: logs))
            try data.write(to: fileURL, options: .atomic)
        } catch { print("Save failed: \(error)") }
    }

    func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let backup = try? JSONDecoder().decode(Backup.self, from: data) else { return }
        startDate = backup.startDate
        logs = backup.logs
        UserDefaults.standard.set(startDate, forKey: "recovery90-start")
    }

    func exportURL() throws -> URL {
        let data = try JSONEncoder.pretty.encode(Backup(startDate: startDate, logs: logs))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Recovery90-Backup.json")
        try data.write(to: url, options: .atomic)
        return url
    }

    func importBackup(from url: URL) throws {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let data = try Data(contentsOf: url)
        let backup = try JSONDecoder().decode(Backup.self, from: data)
        startDate = backup.startDate
        logs = backup.logs
        UserDefaults.standard.set(startDate, forKey: "recovery90-start")
        persist()
    }

    func requestDailyReminder(at hour: Int = 20, minute: Int = 0) async throws {
        let center = UNUserNotificationCenter.current()
        let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
        guard granted else { return }
        let content = UNMutableNotificationContent()
        content.title = "Your Recovery90 check-in"
        content.body = "Take a minute to log today's cravings, sleep and progress. Every honest check-in counts."
        content.sound = .default
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        center.removePendingNotificationRequests(withIdentifiers: ["recovery90-daily"])
        center.add(UNNotificationRequest(identifier: "recovery90-daily", content: content, trigger: trigger))
    }
}

struct Backup: Codable {
    var startDate: Date
    var logs: [String: DayLog]
}

extension JSONEncoder {
    static var pretty: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}
