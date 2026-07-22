import CoreLocation
import MapKit
import SwiftUI

struct RunSessionView: View {
    @EnvironmentObject private var workoutManager: WorkoutManager
    @State private var activePanel: RunPanel = .coach

    var body: some View {
        VStack(spacing: 6) {
            ProgressView(value: workoutManager.progress)
                .tint(.green)

            panelContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            panelIndicator

            controls
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
        .contentShape(Rectangle())
        .highPriorityGesture(panelSwipe)
        .activeDisplayMode(isActive: workoutManager.state == .running || workoutManager.state == .paused)
    }

    @ViewBuilder
    private var panelContent: some View {
        switch activePanel {
        case .coach:
            CoachPanel()
        case .heartRate:
            HeartRatePanel()
        case .metrics:
            MetricsPanel()
        case .routeMap:
            LiveRouteMapPanel(samples: workoutManager.routeSamples)
        }
    }

    private var panelIndicator: some View {
        HStack(spacing: 4) {
            ForEach(RunPanel.allCases) { panel in
                Button {
                    withAnimation(.snappy(duration: 0.18)) {
                        activePanel = panel
                    }
                } label: {
                    Circle()
                        .fill(panel == activePanel ? Color.green : Color.secondary.opacity(0.35))
                        .frame(width: 7, height: 7)
                        .frame(width: 22, height: 18)
                }
                .buttonStyle(.plain)
            }
        }
        .accessibilityLabel(activePanel.accessibilityLabel)
    }

    private var controls: some View {
        HStack {
            Button {
                workoutManager.state == .paused ? workoutManager.resume() : workoutManager.pause()
            } label: {
                Image(systemName: workoutManager.state == .paused ? "play.fill" : "pause.fill")
            }
            Button {
                workoutManager.setVoiceGuidanceEnabled(!workoutManager.voiceGuidanceEnabled)
            } label: {
                Image(systemName: workoutManager.voiceGuidanceEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
            }
            Button(role: .destructive) {
                workoutManager.finish()
            } label: {
                Image(systemName: "stop.fill")
            }
        }
        .controlSize(.small)
    }

    private var panelSwipe: some Gesture {
        DragGesture(minimumDistance: 14)
            .onEnded { value in
                let horizontal = value.translation.width
                let vertical = value.translation.height
                let isHorizontal = abs(horizontal) > abs(vertical)
                let threshold: CGFloat = 18

                withAnimation(.snappy(duration: 0.18)) {
                    if isHorizontal, horizontal < -threshold {
                        activePanel = activePanel.next
                    } else if isHorizontal, horizontal > threshold {
                        activePanel = activePanel.previous
                    } else if vertical < -threshold {
                        activePanel = activePanel.next
                    } else if vertical > threshold {
                        activePanel = activePanel.previous
                    }
                }
            }
    }
}

private enum RunPanel: Int, CaseIterable, Identifiable {
    case coach
    case heartRate
    case metrics
    case routeMap

    var id: Int { rawValue }

    var next: RunPanel {
        RunPanel(rawValue: min(rawValue + 1, Self.allCases.count - 1)) ?? self
    }

    var previous: RunPanel {
        RunPanel(rawValue: max(rawValue - 1, 0)) ?? self
    }

    var accessibilityLabel: String {
        switch self {
        case .coach: return "Coaching panel"
        case .heartRate: return "Heart rate panel"
        case .metrics: return "Metrics panel"
        case .routeMap: return "Route map panel"
        }
    }
}

private struct CoachPanel: View {
    @EnvironmentObject private var workoutManager: WorkoutManager

    var body: some View {
        VStack(spacing: 8) {
            Text(workoutManager.currentSegment.title)
                .font(.headline)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)

            Text(timeText(workoutManager.remainingInSegment))
                .font(.system(size: 42, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Text(workoutManager.currentSegment.instruction)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(3)

            if let next = workoutManager.nextSegment {
                Text("Next: \(next.title)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

private struct HeartRatePanel: View {
    @EnvironmentObject private var workoutManager: WorkoutManager

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "heart.fill")
                .font(.title)
                .foregroundStyle(.red)

            Text(currentHeartRateText)
                .font(.system(size: 38, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            Text(workoutManager.heartRateStatus)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .multilineTextAlignment(.center)

            HStack(spacing: 6) {
                SmallMetric(title: "Min", value: heartRateText(workoutManager.minHeartRate))
                SmallMetric(title: "Avg", value: heartRateText(workoutManager.averageHeartRate))
                SmallMetric(title: "Max", value: heartRateText(workoutManager.maxHeartRate))
            }
        }
    }

    private var currentHeartRateText: String {
        guard let heartRate = workoutManager.heartRate else { return "--" }
        return "\(Int(heartRate)) bpm"
    }

    private func heartRateText(_ heartRate: Double?) -> String {
        guard let heartRate else { return "--" }
        return "\(Int(heartRate))"
    }
}

private struct MetricsPanel: View {
    @EnvironmentObject private var workoutManager: WorkoutManager

    var body: some View {
        VStack(spacing: 6) {
            Text("Live Metrics")
                .font(.caption.bold())

            HStack(spacing: 6) {
                SmallMetric(title: "Elapsed", value: timeText(workoutManager.elapsedTotal))
                SmallMetric(title: "Left", value: timeText(workoutManager.remainingInSegment))
            }

            HStack(spacing: 6) {
                SmallMetric(title: "Distance", value: distanceText(workoutManager.distanceMeters))
                SmallMetric(title: "Pace", value: paceText)
            }

            HStack(spacing: 6) {
                SmallMetric(title: "Progress", value: "\(Int((workoutManager.progress * 100).rounded()))%")
                SmallMetric(title: "GPS", value: workoutManager.gpsStatus)
            }
        }
    }

    private var paceText: String {
        let miles = workoutManager.distanceMeters / 1_609.344
        guard miles > 0 else { return "--" }
        return timeText(workoutManager.elapsedTotal / miles)
    }

    private func distanceText(_ meters: CLLocationDistance) -> String {
        String(format: "%.2f", meters / 1_609.344)
    }
}

private struct LiveRouteMapPanel: View {
    let samples: [RouteSample]
    @State private var position: MapCameraPosition = .automatic

    var body: some View {
        ZStack(alignment: .topTrailing) {
            if samples.count >= 2 {
                Map(position: $position, interactionModes: [.pan, .zoom]) {
                    MapPolyline(coordinates: samples.map(\.coordinate))
                        .stroke(.cyan, lineWidth: 5)

                    if let start = samples.first?.coordinate {
                        Marker("Start", systemImage: "play.fill", coordinate: start)
                            .tint(.green)
                    }

                    if let end = samples.last?.coordinate {
                        Marker("Now", systemImage: "figure.run", coordinate: end)
                            .tint(.blue)
                    }
                }
                .mapStyle(.standard(elevation: .flat))
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .onAppear {
                    position = .region(Self.region(for: samples.map(\.coordinate)))
                }
                .onChange(of: samples.count) {
                    position = .region(Self.region(for: samples.map(\.coordinate)))
                }
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "location")
                        .font(.title2)
                    Text("Waiting for route")
                        .font(.caption.bold())
                    Text("GPS points appear once the Watch has a clean outdoor signal.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8))
            }

            Image(systemName: "plus.magnifyingglass")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white)
                .padding(5)
                .background(.black.opacity(0.45), in: Circle())
                .padding(6)
        }
    }

    private static func region(for coordinates: [CLLocationCoordinate2D]) -> MKCoordinateRegion {
        guard coordinates.count >= 2 else {
            return MKCoordinateRegion(
                center: coordinates.first ?? CLLocationCoordinate2D(latitude: 0, longitude: 0),
                span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
            )
        }

        let latitudes = coordinates.map(\.latitude)
        let longitudes = coordinates.map(\.longitude)
        let minLatitude = latitudes.min() ?? 0
        let maxLatitude = latitudes.max() ?? 0
        let minLongitude = longitudes.min() ?? 0
        let maxLongitude = longitudes.max() ?? 0

        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(
                latitude: (minLatitude + maxLatitude) / 2,
                longitude: (minLongitude + maxLongitude) / 2
            ),
            span: MKCoordinateSpan(
                latitudeDelta: max((maxLatitude - minLatitude) * 1.35, 0.003),
                longitudeDelta: max((maxLongitude - minLongitude) * 1.35, 0.003)
            )
        )
    }
}

private struct SmallMetric: View {
    let title: String
    let value: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Text(title)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 5)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8))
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

    return String(format: "%02d:%02d", minutes, secs)
}
