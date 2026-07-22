import Foundation

enum PersonalRecordKind: String, Codable, CaseIterable, Identifiable {
    case firstCompletion
    case longestDistance
    case fastestPace
    case longestDuration

    var id: String { rawValue }

    var title: String {
        switch self {
        case .firstCompletion: return "First Finish"
        case .longestDistance: return "Distance PR"
        case .fastestPace: return "Pace PR"
        case .longestDuration: return "Time PR"
        }
    }

    var systemImage: String {
        switch self {
        case .firstCompletion: return "flag.checkered"
        case .longestDistance: return "map"
        case .fastestPace: return "speedometer"
        case .longestDuration: return "timer"
        }
    }
}

struct RunCompletionLog: Identifiable, Codable, Equatable {
    let id: UUID
    let planID: String
    let planLabel: String
    let planName: String
    let completedAt: Date
    let elapsedTime: TimeInterval
    let distanceMeters: Double
    let minHeartRate: Double?
    let averageHeartRate: Double?
    let maxHeartRate: Double?
    let routeSampleCount: Int
    let personalRecords: [PersonalRecordKind]

    var distanceMiles: Double {
        distanceMeters / 1_609.344
    }

    var averagePace: TimeInterval? {
        guard distanceMiles > 0 else { return nil }
        return elapsedTime / distanceMiles
    }
}

struct RunCompletionLogDraft {
    let plan: WorkoutPlan
    let completedAt: Date
    let elapsedTime: TimeInterval
    let distanceMeters: Double
    let heartRates: [Double]
    let routeSampleCount: Int

    var averageHeartRate: Double? {
        guard !heartRates.isEmpty else { return nil }
        return heartRates.reduce(0, +) / Double(heartRates.count)
    }

    var minHeartRate: Double? {
        heartRates.min()
    }

    var maxHeartRate: Double? {
        heartRates.max()
    }

    var distanceMiles: Double {
        distanceMeters / 1_609.344
    }

    var averagePace: TimeInterval? {
        guard distanceMiles > 0 else { return nil }
        return elapsedTime / distanceMiles
    }
}

final class RunCompletionLogStore {
    private let key = "returnrun.completionLogs.v1"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> [RunCompletionLog] {
        guard let data = defaults.data(forKey: key) else { return [] }

        do {
            return try JSONDecoder().decode([RunCompletionLog].self, from: data)
                .sorted { $0.completedAt > $1.completedAt }
        } catch {
            defaults.removeObject(forKey: key)
            return []
        }
    }

    func saveCompletion(_ draft: RunCompletionLogDraft, into logs: [RunCompletionLog]) -> (RunCompletionLog, [RunCompletionLog]) {
        let priorPlanLogs = logs.filter { $0.planID == draft.plan.id }
        let personalRecords = personalRecords(for: draft, comparedTo: priorPlanLogs)
        let log = RunCompletionLog(
            id: UUID(),
            planID: draft.plan.id,
            planLabel: draft.plan.planLabel,
            planName: draft.plan.name,
            completedAt: draft.completedAt,
            elapsedTime: draft.elapsedTime,
            distanceMeters: draft.distanceMeters,
            minHeartRate: draft.minHeartRate,
            averageHeartRate: draft.averageHeartRate,
            maxHeartRate: draft.maxHeartRate,
            routeSampleCount: draft.routeSampleCount,
            personalRecords: personalRecords
        )
        let updatedLogs = ([log] + logs).sorted { $0.completedAt > $1.completedAt }
        persist(updatedLogs)
        return (log, updatedLogs)
    }

    func deleteCompletion(id: RunCompletionLog.ID, from logs: [RunCompletionLog]) -> [RunCompletionLog] {
        let updatedLogs = logs.filter { $0.id != id }
        persist(updatedLogs)
        return updatedLogs
    }

    private func persist(_ logs: [RunCompletionLog]) {
        guard let data = try? JSONEncoder().encode(logs) else { return }
        defaults.set(data, forKey: key)
    }

    private func personalRecords(for draft: RunCompletionLogDraft, comparedTo priorLogs: [RunCompletionLog]) -> [PersonalRecordKind] {
        guard !priorLogs.isEmpty else { return [.firstCompletion] }

        var records: [PersonalRecordKind] = []

        let previousBestDistance = priorLogs.map(\.distanceMeters).max() ?? 0
        if draft.distanceMeters > 0, draft.distanceMeters > previousBestDistance {
            records.append(.longestDistance)
        }

        if let draftPace = draft.averagePace {
            let previousBestPace = priorLogs.compactMap(\.averagePace).min()
            if previousBestPace == nil || draftPace < previousBestPace! {
                records.append(.fastestPace)
            }
        }

        let previousBestDuration = priorLogs.map(\.elapsedTime).max() ?? 0
        if draft.elapsedTime > previousBestDuration {
            records.append(.longestDuration)
        }

        return records
    }
}
