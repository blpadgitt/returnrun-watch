import CoreLocation
import MapKit
import SwiftUI

struct SummaryView: View {
    @EnvironmentObject private var workoutManager: WorkoutManager
    @State private var isShowingRouteMap = false

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title)
                    .foregroundStyle(.green)
                Text("Run Complete")
                    .font(.headline)
                Text("You finished \(workoutManager.plan.planLabel): \(workoutManager.plan.name).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                SummaryMetricsView(
                    distanceMeters: workoutManager.distanceMeters,
                    elapsedTime: workoutManager.elapsedTotal
                )

                HeartRateSummaryView(
                    minHeartRate: workoutManager.minHeartRate,
                    averageHeartRate: workoutManager.averageHeartRate,
                    maxHeartRate: workoutManager.maxHeartRate
                )

                if let log = workoutManager.latestCompletionLog {
                    CompletionLogResultView(log: log)
                }

                Button {
                    isShowingRouteMap = workoutManager.routeSamples.count >= 2
                } label: {
                    RoutePreviewView(samples: workoutManager.routeSamples)
                }
                .buttonStyle(.plain)
                .disabled(workoutManager.routeSamples.count < 2)
                .frame(height: 104)

                Text("Next goal: recover well enough to run again in 1-2 days.")
                    .font(.caption2)
                    .multilineTextAlignment(.center)
                Button {
                    workoutManager.dismissSummary()
                } label: {
                    Label("Done", systemImage: "xmark.circle")
                }
            }
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .gesture(
            DragGesture(minimumDistance: 20)
                .onEnded { value in
                    let horizontal = value.translation.width
                    let vertical = value.translation.height
                    if horizontal > 35 || vertical < -35 {
                        workoutManager.dismissSummary()
                    }
                }
        )
        .sheet(isPresented: $isShowingRouteMap) {
            RouteMapDetailView(samples: workoutManager.routeSamples)
        }
    }
}

private struct CompletionLogResultView: View {
    let log: RunCompletionLog

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Label("Logged", systemImage: "checkmark.seal.fill")
                    .font(.caption2.bold())
                    .foregroundStyle(.green)
                Spacer()
                Text(log.completedAt, style: .time)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            if log.personalRecords.isEmpty {
                Text("No new PR on this one.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                FlexiblePRBadges(records: log.personalRecords)
            }

            HStack(spacing: 6) {
                SummaryMetric(title: "HR Min", value: heartRateText(log.minHeartRate))
                SummaryMetric(title: "HR Avg", value: heartRateText(log.averageHeartRate))
                SummaryMetric(title: "HR Max", value: heartRateText(log.maxHeartRate))
            }
        }
        .padding(8)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8))
    }

    private func heartRateText(_ heartRate: Double?) -> String {
        guard let heartRate else { return "--" }
        return "\(Int(heartRate))"
    }
}

private struct FlexiblePRBadges: View {
    let records: [PersonalRecordKind]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(records) { record in
                Label(record.title, systemImage: record.systemImage)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.yellow)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
    }
}

private struct SummaryMetricsView: View {
    let distanceMeters: CLLocationDistance
    let elapsedTime: TimeInterval

    private var paceText: String {
        guard distanceMeters > 0 else { return "--" }
        let miles = distanceMeters / 1_609.344
        guard miles > 0 else { return "--" }
        let pace = elapsedTime / miles
        return timeText(pace)
    }

    var body: some View {
        HStack(spacing: 6) {
            SummaryMetric(title: "Distance", value: distanceText)
            SummaryMetric(title: "Time", value: timeText(elapsedTime))
            SummaryMetric(title: "Pace", value: paceText, unit: "/mi")
        }
    }

    private var distanceText: String {
        let miles = distanceMeters / 1_609.344
        return String(format: "%.2f", miles)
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
}

private struct HeartRateSummaryView: View {
    let minHeartRate: Double?
    let averageHeartRate: Double?
    let maxHeartRate: Double?

    var body: some View {
        HStack(spacing: 6) {
            SummaryMetric(title: "HR Min", value: heartRateText(minHeartRate))
            SummaryMetric(title: "HR Avg", value: heartRateText(averageHeartRate))
            SummaryMetric(title: "HR Max", value: heartRateText(maxHeartRate))
        }
    }

    private func heartRateText(_ heartRate: Double?) -> String {
        guard let heartRate else { return "--" }
        return "\(Int(heartRate))"
    }
}

private struct SummaryMetric: View {
    let title: String
    let value: String
    var unit: String = ""

    var body: some View {
        VStack(spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(value)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Text(title)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct RoutePreviewView: View {
    let samples: [RouteSample]

    private var coordinates: [CLLocationCoordinate2D] {
        samples.map(\.coordinate)
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.black.opacity(0.28))
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)

            if samples.count >= 2 {
                HeatRoutePreview(samples: samples)
                    .padding(12)

                RouteEndpointMarkers(coordinates: coordinates)
                    .padding(12)

                VStack {
                    HStack {
                        Spacer()
                        Image(systemName: "plus.magnifyingglass")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(5)
                            .background(.black.opacity(0.45), in: Circle())
                    }
                    Spacer()
                }
                .padding(7)
            } else {
                VStack(spacing: 4) {
                    Image(systemName: "location.slash")
                        .font(.caption)
                    Text("No route recorded")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityLabel(samples.count >= 2 ? "Recorded route preview. Tap to open interactive heart rate map." : "No route recorded")
    }
}

private struct RouteMapDetailView: View {
    @Environment(\.dismiss) private var dismiss
    let samples: [RouteSample]
    @State private var position: MapCameraPosition

    init(samples: [RouteSample]) {
        self.samples = samples
        _position = State(initialValue: .region(RouteMapRegion.region(for: samples.map(\.coordinate))))
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Map(position: $position, interactionModes: [.pan, .zoom]) {
                ForEach(HeartRateRouteSegment.segments(from: samples)) { segment in
                    MapPolyline(coordinates: segment.coordinates)
                        .stroke(segment.color, lineWidth: 6)
                }

                if let start = samples.first?.coordinate {
                    Marker("Start", systemImage: "play.fill", coordinate: start)
                        .tint(.green)
                }

                if let end = samples.last?.coordinate {
                    Marker("Finish", systemImage: "stop.fill", coordinate: end)
                        .tint(.red)
                }
            }
            .mapStyle(.standard(elevation: .flat))
            .ignoresSafeArea()

            VStack(spacing: 6) {
                HStack(spacing: 4) {
                    Text("Low")
                    intensitySwatch(.blue)
                    intensitySwatch(.green)
                    intensitySwatch(.yellow)
                    intensitySwatch(.orange)
                    intensitySwatch(.red)
                    Text("High")
                }
                .font(.system(size: 10, weight: .medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.regularMaterial, in: Capsule())

                Button {
                    dismiss()
                } label: {
                    Label("Done", systemImage: "xmark.circle")
                }
                .font(.caption)
            }
            .padding(.bottom, 8)
        }
        .contentShape(Rectangle())
        .highPriorityGesture(exitSwipe)
    }

    private func intensitySwatch(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(color)
            .frame(width: 14, height: 6)
    }

    private var exitSwipe: some Gesture {
        DragGesture(minimumDistance: 22)
            .onEnded { value in
                let horizontal = value.translation.width
                let vertical = value.translation.height
                if horizontal > 35 || vertical < -35 {
                    dismiss()
                }
            }
    }
}

private struct HeatRoutePreview: View {
    let samples: [RouteSample]

    var body: some View {
        GeometryReader { geometry in
            Canvas { context, size in
                let rect = CGRect(origin: .zero, size: size)
                for segment in HeartRateRouteSegment.segments(from: samples) {
                    var path = Path()
                    for (index, coordinate) in segment.coordinates.enumerated() {
                        guard let point = RouteGeometry.point(
                            for: coordinate,
                            in: rect,
                            coordinates: samples.map(\.coordinate)
                        ) else { continue }

                        if index == 0 {
                            path.move(to: point)
                        } else {
                            path.addLine(to: point)
                        }
                    }
                    context.stroke(path, with: .color(segment.color), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }
}

private struct HeartRateRouteSegment: Identifiable {
    let id = UUID()
    let coordinates: [CLLocationCoordinate2D]
    let heartRate: Double?

    var color: Color {
        guard let heartRate else { return .cyan }

        switch heartRate {
        case ..<120:
            return .blue
        case 120..<140:
            return .green
        case 140..<155:
            return .yellow
        case 155..<170:
            return .orange
        default:
            return .red
        }
    }

    static func segments(from samples: [RouteSample]) -> [HeartRateRouteSegment] {
        guard samples.count >= 2 else { return [] }

        return zip(samples, samples.dropFirst()).map { start, end in
            HeartRateRouteSegment(
                coordinates: [start.coordinate, end.coordinate],
                heartRate: end.heartRate ?? start.heartRate
            )
        }
    }
}

private struct RouteEndpointMarkers: View {
    let coordinates: [CLLocationCoordinate2D]

    var body: some View {
        GeometryReader { geometry in
            let rect = CGRect(origin: .zero, size: geometry.size)
            let startPoint = RouteGeometry.point(for: coordinates.first, in: rect, coordinates: coordinates)
            let endPoint = RouteGeometry.point(for: coordinates.last, in: rect, coordinates: coordinates)

            ZStack {
                if let startPoint {
                    routeMarker(systemName: "play.fill", color: .green)
                        .position(startPoint)
                }
                if let endPoint {
                    routeMarker(systemName: "stop.fill", color: .red)
                        .position(endPoint)
                }
            }
        }
    }

    private func routeMarker(systemName: String, color: Color) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 18, height: 18)
            .background(color, in: Circle())
    }
}

private struct RouteShape: Shape {
    let coordinates: [CLLocationCoordinate2D]

    func path(in rect: CGRect) -> Path {
        guard coordinates.count >= 2 else { return Path() }

        var path = Path()
        for (index, coordinate) in coordinates.enumerated() {
            guard let point = RouteGeometry.point(for: coordinate, in: rect, coordinates: coordinates) else { continue }

            if index == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }

        return path
    }
}

private enum RouteGeometry {
    static func point(
        for coordinate: CLLocationCoordinate2D?,
        in rect: CGRect,
        coordinates: [CLLocationCoordinate2D]
    ) -> CGPoint? {
        guard let coordinate else { return nil }

        let latitudes = coordinates.map(\.latitude)
        let longitudes = coordinates.map(\.longitude)
        guard
            let minLatitude = latitudes.min(),
            let maxLatitude = latitudes.max(),
            let minLongitude = longitudes.min(),
            let maxLongitude = longitudes.max()
        else {
            return nil
        }

        let latitudeRange = max(maxLatitude - minLatitude, 0.000_001)
        let longitudeRange = max(maxLongitude - minLongitude, 0.000_001)
        let x = rect.minX + ((coordinate.longitude - minLongitude) / longitudeRange) * rect.width
        let y = rect.maxY - ((coordinate.latitude - minLatitude) / latitudeRange) * rect.height

        return CGPoint(x: x, y: y)
    }
}

private enum RouteMapRegion {
    static func region(for coordinates: [CLLocationCoordinate2D]) -> MKCoordinateRegion {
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
        let center = CLLocationCoordinate2D(
            latitude: (minLatitude + maxLatitude) / 2,
            longitude: (minLongitude + maxLongitude) / 2
        )
        let span = MKCoordinateSpan(
            latitudeDelta: max((maxLatitude - minLatitude) * 1.35, 0.003),
            longitudeDelta: max((maxLongitude - minLongitude) * 1.35, 0.003)
        )

        return MKCoordinateRegion(center: center, span: span)
    }
}
