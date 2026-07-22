import Foundation
import AVFoundation
import CoreLocation
import HealthKit
import SwiftUI
import WatchKit

struct RouteSample: Identifiable {
    let id = UUID()
    let coordinate: CLLocationCoordinate2D
    let accuracyMeters: CLLocationAccuracy
    let heartRate: Double?
}

@MainActor
final class WorkoutManager: NSObject, ObservableObject {
    enum SessionState: Equatable {
        case idle
        case requestingPermission
        case ready
        case running
        case paused
        case finished
        case unavailable(String)
    }

    @Published private(set) var state: SessionState = .idle
    @Published private(set) var plan: WorkoutPlan = .returnRunOne
    @Published private(set) var currentSegmentIndex: Int = 0
    @Published private(set) var elapsedInSegment: TimeInterval = 0
    @Published private(set) var elapsedTotal: TimeInterval = 0
    @Published private(set) var heartRate: Double?
    @Published private(set) var heartRateReadings: [Double] = []
    @Published private(set) var minHeartRate: Double?
    @Published private(set) var averageHeartRate: Double?
    @Published private(set) var maxHeartRate: Double?
    @Published private(set) var heartRateStatus: String = "Waiting"
    @Published private(set) var healthRecordingEnabled: Bool = false
    @Published private(set) var routeCoordinates: [CLLocationCoordinate2D] = []
    @Published private(set) var routeSamples: [RouteSample] = []
    @Published private(set) var distanceMeters: CLLocationDistance = 0
    @Published private(set) var gpsAccuracyMeters: CLLocationAccuracy?
    @Published private(set) var gpsStatus: String = "Waiting"
    @Published private(set) var completionLogs: [RunCompletionLog]
    @Published private(set) var latestCompletionLog: RunCompletionLog?
    @Published private(set) var voiceGuidanceEnabled: Bool

    private let healthStore = HKHealthStore()
    private let locationManager = CLLocationManager()
    private let completionLogStore = RunCompletionLogStore()
    private let voiceGuidanceKey = "returnrun.voiceGuidanceEnabled"
    private let speechSynthesizer = AVSpeechSynthesizer()
    private var workoutSession: HKWorkoutSession?
    private var workoutBuilder: HKLiveWorkoutBuilder?
    private var heartRateQuery: HKAnchoredObjectQuery?
    private var heartRateQueryAnchor: HKQueryAnchor?
    private var latestHeartRateAt: Date?
    private var timer: Timer?
    private var startedAt: Date?
    private var accumulatedBeforePause: TimeInterval = 0
    private var lastRouteLocation: CLLocation?

    override init() {
        completionLogs = completionLogStore.load()
        voiceGuidanceEnabled = UserDefaults.standard.object(forKey: voiceGuidanceKey) as? Bool ?? true
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        locationManager.activityType = .fitness
        locationManager.distanceFilter = 1
    }

    var currentSegment: WorkoutSegment {
        plan.segments[min(currentSegmentIndex, plan.segments.count - 1)]
    }

    var nextSegment: WorkoutSegment? {
        let nextIndex = currentSegmentIndex + 1
        guard plan.segments.indices.contains(nextIndex) else { return nil }
        return plan.segments[nextIndex]
    }

    var remainingInSegment: TimeInterval {
        max(0, currentSegment.duration - elapsedInSegment)
    }

    var progress: Double {
        guard plan.totalDuration > 0 else { return 0 }
        return min(1, elapsedTotal / plan.totalDuration)
    }

    func selectPlan(_ newPlan: WorkoutPlan) {
        guard state == .idle || state == .ready || state == .finished else { return }
        plan = newPlan
        currentSegmentIndex = 0
        elapsedInSegment = 0
        elapsedTotal = 0
        heartRate = nil
        heartRateReadings = []
        minHeartRate = nil
        averageHeartRate = nil
        maxHeartRate = nil
        heartRateStatus = healthRecordingEnabled ? "Waiting" : "Health Off"
        routeCoordinates = []
        routeSamples = []
        distanceMeters = 0
        gpsAccuracyMeters = nil
        gpsStatus = "Waiting"
        lastRouteLocation = nil
        latestCompletionLog = nil
        if state == .finished {
            state = .ready
        }
    }

    func requestAuthorization() {
        guard HKHealthStore.isHealthDataAvailable() else {
            state = .unavailable("Health data is not available on this device.")
            return
        }

        state = .requestingPermission

        let heartRate = HKQuantityType.quantityType(forIdentifier: .heartRate)!
        let energy = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned)!
        let distance = HKQuantityType.quantityType(forIdentifier: .distanceWalkingRunning)!
        let workout = HKObjectType.workoutType()

        healthStore.requestAuthorization(toShare: [workout, energy, distance], read: [heartRate, energy, distance]) { [weak self] success, error in
            Task { @MainActor in
                if success {
                    self?.healthRecordingEnabled = true
                    self?.heartRateStatus = "Ready"
                    self?.state = .ready
                } else {
                    self?.healthRecordingEnabled = false
                    self?.heartRateStatus = "Health Off"
                    self?.state = .unavailable(error?.localizedDescription ?? "Health permission was denied.")
                }
            }
        }
    }

    func continueWithoutHealthRecording() {
        guard case .unavailable = state else { return }
        healthRecordingEnabled = false
        heartRate = nil
        heartRateReadings = []
        minHeartRate = nil
        averageHeartRate = nil
        maxHeartRate = nil
        heartRateStatus = "Timer Only"
        currentSegmentIndex = 0
        elapsedInSegment = 0
        elapsedTotal = 0
        routeCoordinates = []
        routeSamples = []
        distanceMeters = 0
        gpsAccuracyMeters = nil
        gpsStatus = "Timer Only"
        lastRouteLocation = nil
        latestCompletionLog = nil
        state = .ready
    }

    func retryAuthorization() {
        guard case .unavailable = state else { return }
        requestAuthorization()
    }

    func start() {
        guard state == .ready || state == .idle || state == .finished else { return }
        currentSegmentIndex = 0
        elapsedInSegment = 0
        elapsedTotal = 0
        accumulatedBeforePause = 0
        heartRate = nil
        heartRateReadings = []
        minHeartRate = nil
        averageHeartRate = nil
        maxHeartRate = nil
        heartRateStatus = healthRecordingEnabled ? "Measuring" : "Timer Only"
        heartRateQueryAnchor = nil
        latestHeartRateAt = nil
        routeCoordinates = []
        routeSamples = []
        distanceMeters = 0
        gpsAccuracyMeters = nil
        gpsStatus = "Seeking"
        lastRouteLocation = nil
        let startDate = Date()
        startedAt = startDate
        latestCompletionLog = nil
        if healthRecordingEnabled {
            guard startWorkoutSession(startDate: startDate) else { return }
            startHeartRateQuery(startDate: startDate)
        }
        startRouteRecording()
        state = .running
        playStartCue()
        speakRunStart()
        startTimer()
    }

    func pause() {
        guard state == .running else { return }
        accumulatedBeforePause = elapsedTotal
        timer?.invalidate()
        locationManager.stopUpdatingLocation()
        workoutSession?.pause()
        state = .paused
        speak("Paused.")
        WKInterfaceDevice.current().play(.directionDown)
    }

    func resume() {
        guard state == .paused else { return }
        startedAt = Date()
        workoutSession?.resume()
        if healthRecordingEnabled, heartRateQuery == nil {
            startHeartRateQuery(startDate: startedAt ?? Date())
        }
        startRouteRecording()
        state = .running
        WKInterfaceDevice.current().play(.directionUp)
        speak("Resuming. \(currentSegment.title). \(currentSegment.instruction)")
        startTimer()
    }

    func finish() {
        guard state == .running || state == .paused else { return }
        timer?.invalidate()
        timer = nil
        locationManager.stopUpdatingLocation()
        stopHeartRateQuery()
        endWorkoutSession()
        saveCompletionLog()
        state = .finished
        WKInterfaceDevice.current().play(.success)
        speak("Run complete. Nice work.")
    }

    func dismissSummary() {
        guard state == .finished else { return }
        currentSegmentIndex = 0
        elapsedInSegment = 0
        elapsedTotal = 0
        accumulatedBeforePause = 0
        startedAt = nil
        heartRate = nil
        heartRateReadings = []
        minHeartRate = nil
        averageHeartRate = nil
        maxHeartRate = nil
        heartRateStatus = healthRecordingEnabled ? "Ready" : "Timer Only"
        heartRateQueryAnchor = nil
        latestHeartRateAt = nil
        routeCoordinates = []
        routeSamples = []
        distanceMeters = 0
        gpsAccuracyMeters = nil
        gpsStatus = "Ready"
        lastRouteLocation = nil
        state = .ready
    }

    func completionLogs(for plan: WorkoutPlan, limit: Int = 3) -> [RunCompletionLog] {
        Array(completionLogs.filter { $0.planID == plan.id }.prefix(limit))
    }

    func deleteCompletionLog(_ log: RunCompletionLog) {
        completionLogs = completionLogStore.deleteCompletion(id: log.id, from: completionLogs)
        if latestCompletionLog?.id == log.id {
            latestCompletionLog = nil
        }
    }

    func setVoiceGuidanceEnabled(_ isEnabled: Bool) {
        voiceGuidanceEnabled = isEnabled
        UserDefaults.standard.set(isEnabled, forKey: voiceGuidanceKey)
        if !isEnabled {
            stopSpeaking()
        }
    }

    private func startRouteRecording() {
        guard CLLocationManager.locationServicesEnabled() else { return }

        switch locationManager.authorizationStatus {
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
            locationManager.distanceFilter = 1
            gpsStatus = "Seeking"
            locationManager.startUpdatingLocation()
        case .denied, .restricted:
            gpsStatus = "Location Off"
            break
        @unknown default:
            gpsStatus = "Location Off"
            break
        }
    }

    private func startWorkoutSession(startDate: Date) -> Bool {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .running
        configuration.locationType = .outdoor

        do {
            let session = try HKWorkoutSession(healthStore: healthStore, configuration: configuration)
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: healthStore, workoutConfiguration: configuration)
            session.delegate = self
            builder.delegate = self
            workoutSession = session
            workoutBuilder = builder
            session.startActivity(with: startDate)
            builder.beginCollection(withStart: startDate) { _, _ in }
            return true
        } catch {
            state = .unavailable(error.localizedDescription)
            return false
        }
    }

    private func endWorkoutSession() {
        let endDate = Date()
        workoutSession?.end()
        workoutSession = nil

        guard let workoutBuilder else { return }
        self.workoutBuilder = nil
        workoutBuilder.endCollection(withEnd: endDate) { _, _ in
            workoutBuilder.finishWorkout { _, _ in }
        }
    }

    private func startHeartRateQuery(startDate: Date) {
        stopHeartRateQuery()

        guard let heartRateType = HKQuantityType.quantityType(forIdentifier: .heartRate) else { return }
        heartRateStatus = "Measuring"

        let predicate = HKQuery.predicateForSamples(
            withStart: startDate,
            end: nil,
            options: [.strictStartDate]
        )
        let query = HKAnchoredObjectQuery(
            type: heartRateType,
            predicate: predicate,
            anchor: heartRateQueryAnchor,
            limit: HKObjectQueryNoLimit
        ) { [weak self] _, samples, _, newAnchor, error in
            self?.handleHeartRateSamples(samples, anchor: newAnchor, error: error)
        }

        query.updateHandler = { [weak self] _, samples, _, newAnchor, error in
            self?.handleHeartRateSamples(samples, anchor: newAnchor, error: error)
        }

        heartRateQuery = query
        healthStore.execute(query)
    }

    private func stopHeartRateQuery() {
        if let heartRateQuery {
            healthStore.stop(heartRateQuery)
        }
        heartRateQuery = nil
    }

    private nonisolated func handleHeartRateSamples(_ samples: [HKSample]?, anchor: HKQueryAnchor?, error: Error?) {
        let unit = HKUnit.count().unitDivided(by: .minute())
        let values = (samples as? [HKQuantitySample])?
            .map { $0.quantity.doubleValue(for: unit) } ?? []

        Task { @MainActor in
            if let error {
                self.heartRateStatus = error.localizedDescription
                return
            }
            if let anchor {
                self.heartRateQueryAnchor = anchor
            }
            guard let latest = values.last else {
                if self.heartRate == nil, self.healthRecordingEnabled {
                    self.heartRateStatus = "Measuring"
                }
                return
            }
            self.recordHeartRate(latest)
        }
    }

    private func recordHeartRate(_ value: Double?) {
        guard let value, value.isFinite, value > 0 else { return }
        heartRate = value
        heartRateReadings.append(value)
        latestHeartRateAt = Date()
        refreshHeartRateStats()
        heartRateStatus = "Live"
    }

    private func refreshHeartRateStats() {
        guard !heartRateReadings.isEmpty else {
            minHeartRate = nil
            averageHeartRate = nil
            maxHeartRate = nil
            return
        }

        minHeartRate = heartRateReadings.min()
        averageHeartRate = heartRateReadings.reduce(0, +) / Double(heartRateReadings.count)
        maxHeartRate = heartRateReadings.max()
    }

    private func recordHeartRateStatistics(_ statistics: HKStatistics?) {
        let unit = HKUnit.count().unitDivided(by: .minute())

        if let value = statistics?.mostRecentQuantity()?.doubleValue(for: unit) {
            recordHeartRate(value)
        }

        if let value = statistics?.minimumQuantity()?.doubleValue(for: unit), value.isFinite, value > 0 {
            minHeartRate = min(minHeartRate ?? value, value)
        }

        if let value = statistics?.averageQuantity()?.doubleValue(for: unit), value.isFinite, value > 0 {
            averageHeartRate = value
        }

        if let value = statistics?.maximumQuantity()?.doubleValue(for: unit), value.isFinite, value > 0 {
            maxHeartRate = max(maxHeartRate ?? value, value)
        }

        if heartRate != nil || averageHeartRate != nil || maxHeartRate != nil {
            latestHeartRateAt = Date()
            heartRateStatus = "Live"
        }
    }

    private func pollLiveHeartRate() {
        guard state == .running, healthRecordingEnabled else { return }

        if heartRateQuery == nil {
            startHeartRateQuery(startDate: startedAt ?? Date())
        }

        guard let heartRateType = HKQuantityType.quantityType(forIdentifier: .heartRate),
              let statistics = workoutBuilder?.statistics(for: heartRateType)
        else {
            if heartRate == nil {
                heartRateStatus = "Measuring"
            }
            return
        }

        if latestHeartRateAt == nil || Date().timeIntervalSince(latestHeartRateAt ?? .distantPast) >= 2 {
            recordHeartRateStatistics(statistics)
        }

        if heartRate == nil, elapsedTotal >= 15 {
            heartRateStatus = "No HR yet"
        }
    }

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
    }

    private func tick() {
        guard state == .running else { return }
        elapsedInSegment += 1
        elapsedTotal += 1

        if elapsedInSegment >= currentSegment.duration {
            advanceSegment()
        }

        if elapsedTotal >= plan.totalDuration {
            finish()
        }

        pollLiveHeartRate()
    }

    private func advanceSegment() {
        if currentSegmentIndex + 1 < plan.segments.count {
            currentSegmentIndex += 1
            elapsedInSegment = 0
            playTransitionCue()
            speakSegmentCue()
        } else {
            finish()
        }
    }

    private func playStartCue() {
        WKInterfaceDevice.current().play(.start)
    }

    private func playTransitionCue() {
        switch currentSegment.kind {
        case .run, .jog:
            WKInterfaceDevice.current().play(.directionUp)
        case .walk, .recovery, .cooldown:
            WKInterfaceDevice.current().play(.directionDown)
        case .breath, .mobility:
            WKInterfaceDevice.current().play(.click)
        }
    }

    private func saveCompletionLog() {
        let heartRates = heartRateReadings.isEmpty ? routeSamples.compactMap(\.heartRate) : heartRateReadings
        let draft = RunCompletionLogDraft(
            plan: plan,
            completedAt: Date(),
            elapsedTime: elapsedTotal,
            distanceMeters: distanceMeters,
            heartRates: heartRates,
            routeSampleCount: routeSamples.count
        )
        let saved = completionLogStore.saveCompletion(draft, into: completionLogs)
        latestCompletionLog = saved.0
        completionLogs = saved.1
    }

    private func speakRunStart() {
        speak("Starting \(plan.planLabel), \(plan.name). Focus: \(plan.goal) First up: \(currentSegment.title). \(currentSegment.instruction)")
    }

    private func speakSegmentCue() {
        speak("Next: \(currentSegment.title). \(currentSegment.instruction)")
    }

    private func speak(_ message: String) {
        guard voiceGuidanceEnabled else { return }
        stopSpeaking()

        let utterance = AVSpeechUtterance(string: message)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.9
        utterance.pitchMultiplier = 1.0
        utterance.volume = 1.0
        speechSynthesizer.speak(utterance)
    }

    private func stopSpeaking() {
        if speechSynthesizer.isSpeaking {
            speechSynthesizer.stopSpeaking(at: .immediate)
        }
    }
}

extension WorkoutManager: HKWorkoutSessionDelegate {
    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {}

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        Task { @MainActor in
            self.state = .unavailable(error.localizedDescription)
        }
    }
}

extension WorkoutManager: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        guard collectedTypes.contains(HKQuantityType.quantityType(forIdentifier: .heartRate)!) else { return }
        let statistics = workoutBuilder.statistics(for: HKQuantityType.quantityType(forIdentifier: .heartRate)!)
        Task { @MainActor in
            self.recordHeartRateStatistics(statistics)
        }
    }
}

extension WorkoutManager: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            switch manager.authorizationStatus {
            case .authorizedAlways, .authorizedWhenInUse:
                self.gpsStatus = self.state == .running ? "Seeking" : "Ready"
                guard self.state == .running else { return }
                self.startRouteRecording()
            case .denied, .restricted:
                self.gpsStatus = "Location Off"
            case .notDetermined:
                self.gpsStatus = "Waiting"
            @unknown default:
                self.gpsStatus = "Location Off"
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            for location in locations {
                self.recordRouteLocation(location)
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            guard self.routeCoordinates.isEmpty else { return }
            self.gpsStatus = "GPS Error"
            self.locationManager.stopUpdatingLocation()
        }
    }
}

private extension WorkoutManager {
    func recordRouteLocation(_ location: CLLocation) {
        guard isRouteLocationUsable(location) else { return }

        gpsAccuracyMeters = location.horizontalAccuracy
        gpsStatus = "±\(Int(location.horizontalAccuracy.rounded()))m"

        if let lastRouteLocation {
            let segmentDistance = location.distance(from: lastRouteLocation)
            guard segmentDistance >= minimumDistanceForCurrentAccuracy(location.horizontalAccuracy) else { return }
            guard isPlausibleMovement(from: lastRouteLocation, to: location, distance: segmentDistance) else {
                gpsStatus = "GPS Jump"
                return
            }

            distanceMeters += segmentDistance
        }

        lastRouteLocation = location
        routeCoordinates.append(location.coordinate)
        routeSamples.append(
            RouteSample(
                coordinate: location.coordinate,
                accuracyMeters: location.horizontalAccuracy,
                heartRate: heartRate
            )
        )
    }

    func isRouteLocationUsable(_ location: CLLocation) -> Bool {
        guard location.horizontalAccuracy >= 0 else {
            gpsStatus = "Seeking"
            return false
        }

        guard location.horizontalAccuracy <= 25 else {
            gpsAccuracyMeters = location.horizontalAccuracy
            gpsStatus = "Poor ±\(Int(location.horizontalAccuracy.rounded()))m"
            return false
        }

        guard abs(location.timestamp.timeIntervalSinceNow) <= 10 else {
            gpsStatus = "Stale GPS"
            return false
        }

        return true
    }

    func minimumDistanceForCurrentAccuracy(_ accuracy: CLLocationAccuracy) -> CLLocationDistance {
        min(max(accuracy * 0.25, 1.5), 6)
    }

    func isPlausibleMovement(from previous: CLLocation, to current: CLLocation, distance: CLLocationDistance) -> Bool {
        let elapsed = current.timestamp.timeIntervalSince(previous.timestamp)
        guard elapsed > 0 else { return true }

        let calculatedSpeed = distance / elapsed
        let reportedSpeed = current.speed >= 0 ? current.speed : calculatedSpeed
        return max(calculatedSpeed, reportedSpeed) <= 10
    }
}
