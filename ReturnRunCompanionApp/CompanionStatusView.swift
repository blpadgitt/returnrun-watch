import AVFoundation
import CoreLocation
import SwiftUI
import UIKit

struct CompanionStatusView: View {
    @AppStorage("returnrun.companionVoiceGuidanceEnabled") private var voiceGuidanceEnabled = true
    @StateObject private var audioCoach = CompanionAudioCoach()
    @StateObject private var runManager = CompanionRunManager()
    @State private var selectedPlanID = WorkoutPlan.returnRunOne.id
    @State private var activePanel: PhoneRunPanel = .coach
    @State private var previewElapsed: TimeInterval = 0
    @State private var isPreviewRunning = false

    private let previewTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var selectedPlan: WorkoutPlan {
        WorkoutPlan.fiveKTrainingPlan.first(where: { $0.id == selectedPlanID }) ?? .returnRunOne
    }

    private var selectedPlanIndex: Int {
        WorkoutPlan.fiveKTrainingPlan.firstIndex(where: { $0.id == selectedPlanID }) ?? 0
    }

    private var currentSegment: WorkoutSegment {
        segment(at: previewElapsed).segment
    }

    private var currentSegmentElapsed: TimeInterval {
        segment(at: previewElapsed).elapsed
    }

    private var remainingInSegment: TimeInterval {
        max(0, currentSegment.duration - currentSegmentElapsed)
    }

    private var progress: Double {
        guard selectedPlan.totalDuration > 0 else { return 0 }
        return min(1, previewElapsed / selectedPlan.totalDuration)
    }

    private var runMinutes: Int {
        Int(selectedPlan.totalDuration / 60)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    workoutConsole
                    runPicker
                    watchInstallCard
                    runPreview
                }
                .padding(18)
            }
            .background(Color.black)
            .foregroundStyle(.white)
            .navigationTitle("ReturnRun")
            .navigationBarTitleDisplayMode(.inline)
        }
        .tint(.green)
        .onReceive(previewTimer) { _ in
            guard isPreviewRunning else { return }
            if previewElapsed < selectedPlan.totalDuration {
                let previousSegmentID = currentSegment.id
                previewElapsed += 1
                if currentSegment.id != previousSegmentID {
                    audioCoach.transitionCue(for: currentSegment, voiceEnabled: voiceGuidanceEnabled)
                }
            } else {
                isPreviewRunning = false
            }
        }
        .onChange(of: selectedPlanID) {
            resetPreview()
        }
        .onChange(of: voiceGuidanceEnabled) {
            if !voiceGuidanceEnabled {
                audioCoach.stop()
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "figure.run.circle.fill")
                .font(.system(size: 42))
                .foregroundStyle(.green)

            VStack(alignment: .leading, spacing: 3) {
                Text("5K rebuild plan")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text("ReturnRun control room")
                    .font(.title3.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()
        }
    }

    private var workoutConsole: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(selectedPlan.planLabel)
                        .font(.subheadline.weight(.black))
                        .foregroundStyle(.green)
                    Text(selectedPlan.name)
                        .font(.system(size: 36, weight: .black, design: .rounded))
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(runMinutes)")
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .monospacedDigit()
                    Text("min")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                }
            }

            ProgressView(value: progress)
                .tint(.green)

            TabView(selection: $activePanel) {
                CoachPhonePanel(
                    segment: currentSegment,
                    nextSegment: nextSegment(after: previewElapsed),
                    elapsed: previewElapsed,
                    segmentRemaining: remainingInSegment,
                    total: selectedPlan.totalDuration
                )
                .tag(PhoneRunPanel.coach)

                HeartPhonePanel(isPreviewRunning: isPreviewRunning)
                    .tag(PhoneRunPanel.heart)

                MetricsPhonePanel(
                    elapsed: previewElapsed,
                    total: selectedPlan.totalDuration,
                    progress: progress,
                    distanceMeters: runManager.distanceMeters,
                    gpsStatus: runManager.gpsStatus
                )
                .tag(PhoneRunPanel.metrics)

                RoutePhonePanel(
                    routePointCount: runManager.routePointCount,
                    gpsStatus: runManager.gpsStatus
                )
                    .tag(PhoneRunPanel.route)

                CueListPhonePanel(plan: selectedPlan, activeSegmentID: currentSegment.id)
                    .tag(PhoneRunPanel.cues)
            }
            .tabViewStyle(.page(indexDisplayMode: .automatic))
            .frame(height: 360)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            panelTabs
            previewControls
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [Color.green.opacity(0.30), Color.white.opacity(0.08)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.green.opacity(0.45), lineWidth: 1)
        }
    }

    private var panelTabs: some View {
        HStack(spacing: 8) {
            ForEach(PhoneRunPanel.allCases) { panel in
                Button {
                    withAnimation(.snappy(duration: 0.18)) {
                        activePanel = panel
                    }
                } label: {
                    Image(systemName: panel.systemImage)
                        .font(.system(size: 15, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(
                            panel == activePanel ? Color.green : Color.white.opacity(0.10),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                        .foregroundStyle(panel == activePanel ? .black : .white)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(panel.title)
            }
        }
    }

    private var previewControls: some View {
        HStack(spacing: 10) {
            Button {
                if isPreviewRunning {
                    isPreviewRunning = false
                    runManager.pause()
                    audioCoach.stop()
                } else {
                    isPreviewRunning = true
                    runManager.start()
                    audioCoach.startCue(for: currentSegment, voiceEnabled: voiceGuidanceEnabled)
                }
            } label: {
                Label(isPreviewRunning ? "Pause" : "Start", systemImage: isPreviewRunning ? "pause.fill" : "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)

            Button {
                voiceGuidanceEnabled.toggle()
            } label: {
                Image(systemName: voiceGuidanceEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .frame(width: 46, height: 42)
            }
            .buttonStyle(.bordered)
            .accessibilityLabel(voiceGuidanceEnabled ? "Mute audio cues" : "Unmute audio cues")

            Button {
                resetPreview()
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .frame(width: 46, height: 42)
            }
            .buttonStyle(.bordered)
            .accessibilityLabel("Reset preview")
        }
    }

    private var runPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Runs")
                    .font(.title3.weight(.black))
                Spacer()
                Text("\(selectedPlanIndex + 1)/\(WorkoutPlan.fiveKTrainingPlan.count)")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            Picker("Run", selection: $selectedPlanID) {
                ForEach(WorkoutPlan.fiveKTrainingPlan) { plan in
                    Text("\(plan.planLabel): \(plan.name)").tag(plan.id)
                }
            }
            .pickerStyle(.wheel)
            .frame(height: 150)
            .clipped()
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private var watchInstallCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Apple Watch app included", systemImage: "applewatch")
                .font(.headline.weight(.bold))

            Text("This iPhone app carries the ReturnRun watch app. Use the Watch app to install or update it on BP Ultra2.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                Button {
                    openWatchApp()
                } label: {
                    Label("Open Watch", systemImage: "applewatch.watchface")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    openSettings()
                } label: {
                    Image(systemName: "gearshape.fill")
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("Open ReturnRun settings")
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var runPreview: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Workout Preview")
                .font(.title3.weight(.black))

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(selectedPlan.segments) { segment in
                        segmentRow(segment, isActive: segment.id == currentSegment.id)
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .padding(16)
        .frame(height: UIScreen.main.bounds.height * 0.5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func segmentRow(_ segment: WorkoutSegment, isActive: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: iconName(for: segment.kind))
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(color(for: segment.kind))
                .frame(width: 28, height: 28)
                .background(color(for: segment.kind).opacity(0.18), in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(segment.title)
                    .font(.subheadline.weight(.bold))
                Text(segment.instruction)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 8)

            Text(durationText(segment.duration))
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .padding(.vertical, 6)
        .padding(.horizontal, isActive ? 8 : 0)
        .background(isActive ? Color.green.opacity(0.18) : Color.clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func segment(at elapsed: TimeInterval) -> (segment: WorkoutSegment, elapsed: TimeInterval) {
        var cursor: TimeInterval = 0
        for segment in selectedPlan.segments {
            let end = cursor + segment.duration
            if elapsed < end {
                return (segment, elapsed - cursor)
            }
            cursor = end
        }

        return (selectedPlan.segments.last ?? .init(title: "Done", instruction: "Run complete.", kind: .cooldown, duration: 0), 0)
    }

    private func nextSegment(after elapsed: TimeInterval) -> WorkoutSegment? {
        var cursor: TimeInterval = 0
        for (index, segment) in selectedPlan.segments.enumerated() {
            let end = cursor + segment.duration
            if elapsed < end {
                let nextIndex = index + 1
                guard selectedPlan.segments.indices.contains(nextIndex) else { return nil }
                return selectedPlan.segments[nextIndex]
            }
            cursor = end
        }
        return nil
    }

    private func resetPreview() {
        isPreviewRunning = false
        previewElapsed = 0
        activePanel = .coach
        runManager.reset()
        audioCoach.stop()
    }

    private func iconName(for kind: SegmentKind) -> String {
        switch kind {
        case .breath: return "wind"
        case .mobility: return "figure.flexibility"
        case .walk: return "figure.walk"
        case .run, .jog: return "figure.run"
        case .cooldown: return "arrow.down.heart.fill"
        case .recovery: return "heart.fill"
        }
    }

    private func color(for kind: SegmentKind) -> Color {
        switch kind {
        case .breath: return .cyan
        case .mobility: return .orange
        case .walk, .recovery, .cooldown: return .blue
        case .run, .jog: return .green
        }
    }

    private func durationText(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        let minutes = total / 60
        let secs = total % 60

        if secs == 0 {
            return "\(minutes)m"
        }

        return String(format: "%d:%02d", minutes, secs)
    }

    private func openWatchApp() {
        guard let url = URL(string: "itms-watchs://") else { return }
        UIApplication.shared.open(url)
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

@MainActor
private final class CompanionRunManager: NSObject, ObservableObject {
    @Published private(set) var distanceMeters: CLLocationDistance = 0
    @Published private(set) var gpsStatus = "GPS Ready"
    @Published private(set) var routePointCount = 0

    private let locationManager = CLLocationManager()
    private var lastLocation: CLLocation?
    private var isTracking = false

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        locationManager.activityType = .fitness
        locationManager.distanceFilter = 1
    }

    func start() {
        guard CLLocationManager.locationServicesEnabled() else {
            gpsStatus = "Location Off"
            return
        }

        isTracking = true

        switch locationManager.authorizationStatus {
        case .notDetermined:
            gpsStatus = "Allow GPS"
            locationManager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            gpsStatus = "Seeking"
            locationManager.startUpdatingLocation()
        case .denied, .restricted:
            gpsStatus = "Location Off"
        @unknown default:
            gpsStatus = "Location Off"
        }
    }

    func pause() {
        isTracking = false
        locationManager.stopUpdatingLocation()
        gpsStatus = routePointCount > 0 ? "Paused" : gpsStatus
    }

    func reset() {
        isTracking = false
        locationManager.stopUpdatingLocation()
        distanceMeters = 0
        routePointCount = 0
        lastLocation = nil
        gpsStatus = "GPS Ready"
    }
}

extension CompanionRunManager: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            guard self.isTracking else { return }
            switch manager.authorizationStatus {
            case .authorizedAlways, .authorizedWhenInUse:
                self.gpsStatus = "Seeking"
                self.locationManager.startUpdatingLocation()
            case .denied, .restricted:
                self.gpsStatus = "Location Off"
            case .notDetermined:
                self.gpsStatus = "Allow GPS"
            @unknown default:
                self.gpsStatus = "Location Off"
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            for location in locations {
                self.record(location)
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.gpsStatus = "GPS Error"
        }
    }

    private func record(_ location: CLLocation) {
        guard isTracking else { return }
        guard abs(location.timestamp.timeIntervalSinceNow) < 10 else { return }

        let accuracy = location.horizontalAccuracy
        guard accuracy > 0, accuracy <= 25 else {
            gpsStatus = accuracy > 0 ? "Poor +/-\(Int(accuracy))m" : "Seeking"
            return
        }

        if let lastLocation {
            let delta = location.distance(from: lastLocation)
            let elapsed = location.timestamp.timeIntervalSince(lastLocation.timestamp)
            let speed = elapsed > 0 ? delta / elapsed : 0
            guard delta >= 0.5, speed <= 8.5 else {
                gpsStatus = delta >= 20 ? "GPS Jump" : "+/-\(Int(accuracy))m"
                return
            }
            distanceMeters += delta
        }

        lastLocation = location
        routePointCount += 1
        gpsStatus = "+/-\(Int(accuracy))m"
    }
}

@MainActor
private final class CompanionAudioCoach: NSObject, ObservableObject {
    private let speechSynthesizer = AVSpeechSynthesizer()
    private let feedbackGenerator = UINotificationFeedbackGenerator()

    func startCue(for segment: WorkoutSegment, voiceEnabled: Bool) {
        feedbackGenerator.notificationOccurred(.success)
        speak("Starting. \(segment.title). \(segment.instruction)", voiceEnabled: voiceEnabled)
    }

    func transitionCue(for segment: WorkoutSegment, voiceEnabled: Bool) {
        feedbackGenerator.notificationOccurred(.warning)
        speak("Next segment. \(segment.title). \(segment.instruction)", voiceEnabled: voiceEnabled)
    }

    func stop() {
        if speechSynthesizer.isSpeaking {
            speechSynthesizer.stopSpeaking(at: .immediate)
        }
    }

    private func speak(_ message: String, voiceEnabled: Bool) {
        guard voiceEnabled else { return }
        stop()

        let utterance = AVSpeechUtterance(string: message)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.92
        utterance.pitchMultiplier = 1.0
        utterance.volume = 1.0
        speechSynthesizer.speak(utterance)
    }
}

private enum PhoneRunPanel: String, CaseIterable, Identifiable {
    case coach
    case heart
    case metrics
    case route
    case cues

    var id: String { rawValue }

    var title: String {
        switch self {
        case .coach: return "Coach"
        case .heart: return "Heart"
        case .metrics: return "Metrics"
        case .route: return "Route"
        case .cues: return "Cues"
        }
    }

    var systemImage: String {
        switch self {
        case .coach: return "figure.run"
        case .heart: return "heart.fill"
        case .metrics: return "speedometer"
        case .route: return "map.fill"
        case .cues: return "list.bullet"
        }
    }
}

private struct CoachPhonePanel: View {
    let segment: WorkoutSegment
    let nextSegment: WorkoutSegment?
    let elapsed: TimeInterval
    let segmentRemaining: TimeInterval
    let total: TimeInterval

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(segment.title)
                .font(.system(size: 40, weight: .black, design: .rounded))
                .lineLimit(2)
                .minimumScaleFactor(0.65)

            Text(timeText(segmentRemaining))
                .font(.system(size: 72, weight: .black, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text(segment.instruction)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white.opacity(0.82))
                .fixedSize(horizontal: false, vertical: true)

            Spacer()

            HStack(spacing: 12) {
                PhoneMetric(title: "Elapsed", value: timeText(elapsed))
                PhoneMetric(title: "Left", value: timeText(max(0, total - elapsed)))
            }

            if let nextSegment {
                Label("Next: \(nextSegment.title)", systemImage: "forward.fill")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.08))
    }
}

private struct HeartPhonePanel: View {
    let isPreviewRunning: Bool

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "heart.fill")
                .font(.system(size: 54))
                .foregroundStyle(.red)

            Text("-- bpm")
                .font(.system(size: 66, weight: .black, design: .rounded))
                .monospacedDigit()

            Text(isPreviewRunning ? "Use Apple Watch or a heart-rate strap for live HR" : "iPhone has no heart-rate sensor")
                .font(.headline.weight(.semibold))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 12) {
                PhoneMetric(title: "Min", value: "--")
                PhoneMetric(title: "Avg", value: "--")
                PhoneMetric(title: "Max", value: "--")
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.white.opacity(0.08))
    }
}

private struct MetricsPhonePanel: View {
    let elapsed: TimeInterval
    let total: TimeInterval
    let progress: Double
    let distanceMeters: CLLocationDistance
    let gpsStatus: String

    private var paceText: String {
        let miles = distanceMeters / 1_609.344
        guard miles > 0 else { return "-- /mi" }
        return "\(timeText(elapsed / miles)) /mi"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Live Metrics")
                .font(.system(size: 34, weight: .black, design: .rounded))

            LazyVGrid(columns: [.init(.flexible()), .init(.flexible())], spacing: 12) {
                PhoneMetric(title: "Elapsed", value: timeText(elapsed))
                PhoneMetric(title: "Remaining", value: timeText(max(0, total - elapsed)))
                PhoneMetric(title: "Distance", value: String(format: "%.2f mi", distanceMeters / 1_609.344))
                PhoneMetric(title: "Pace", value: paceText)
                PhoneMetric(title: "Progress", value: "\(Int((progress * 100).rounded()))%")
                PhoneMetric(title: "GPS", value: gpsStatus)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.08))
    }
}

private struct RoutePhonePanel: View {
    let routePointCount: Int
    let gpsStatus: String

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.cyan.opacity(0.13))
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "location.fill")
                        .font(.title2)
                        .foregroundStyle(.cyan)
                        .padding(18)
                }

            VStack(spacing: 12) {
                Image(systemName: "map.fill")
                    .font(.system(size: 54))
                    .foregroundStyle(.cyan)
                Text("Route")
                    .font(.system(size: 38, weight: .black, design: .rounded))
                Text("\(routePointCount) iPhone GPS points")
                    .font(.title3.weight(.black))
                    .monospacedDigit()
                Text(gpsStatus)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(24)
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.white.opacity(0.08))
    }
}

private struct CueListPhonePanel: View {
    let plan: WorkoutPlan
    let activeSegmentID: WorkoutSegment.ID

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("Cues")
                    .font(.system(size: 34, weight: .black, design: .rounded))

                ForEach(plan.segments) { segment in
                    HStack(spacing: 12) {
                        Circle()
                            .fill(segment.id == activeSegmentID ? Color.green : Color.white.opacity(0.18))
                            .frame(width: 10, height: 10)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(segment.title)
                                .font(.headline.weight(.bold))
                            Text(segment.instruction)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }

                        Spacer()

                        Text(timeText(segment.duration))
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    .padding(12)
                    .background(
                        segment.id == activeSegmentID ? Color.green.opacity(0.18) : Color.white.opacity(0.06),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                }
            }
            .padding(22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.white.opacity(0.08))
    }
}

private struct PhoneMetric: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title2.weight(.black))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.black.opacity(0.30), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private func timeText(_ seconds: TimeInterval) -> String {
    let total = max(0, Int(seconds.rounded()))
    let hours = total / 3_600
    let minutes = (total % 3_600) / 60
    let secs = total % 60

    if hours > 0 {
        return String(format: "%d:%02d:%02d", hours, minutes, secs)
    }

    return String(format: "%d:%02d", minutes, secs)
}

#Preview {
    CompanionStatusView()
}
