import SwiftUI

struct PlanStartView: View {
    @EnvironmentObject private var workoutManager: WorkoutManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                header

                startButton

                runSelector

                completionLogPreview

                segmentPreview
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
    }

    private var header: some View {
        HStack(alignment: .lastTextBaseline) {
            VStack(alignment: .leading, spacing: 1) {
                Text("ReturnRun")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                Text("5K rebuild plan")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 6)

            Button {
                workoutManager.setVoiceGuidanceEnabled(!workoutManager.voiceGuidanceEnabled)
            } label: {
                Image(systemName: workoutManager.voiceGuidanceEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.system(size: 13, weight: .bold))
            }
            .buttonStyle(.bordered)
            .tint(workoutManager.voiceGuidanceEnabled ? .green : .gray)
            .accessibilityLabel(workoutManager.voiceGuidanceEnabled ? "Voice guidance on" : "Voice guidance off")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var startButton: some View {
        Button {
            workoutManager.start()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "figure.run")
                    .font(.system(size: 18, weight: .bold))
                VStack(alignment: .leading, spacing: 1) {
                    Text("Start Run")
                        .font(.system(size: 17, weight: .black, design: .rounded))
                    Text("\(workoutManager.plan.planLabel) • \(durationText(workoutManager.plan.totalDuration))")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.8))
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LinearGradient(
                    colors: [.green, .mint],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .foregroundStyle(.black)
        }
        .buttonStyle(.plain)
    }

    private var runSelector: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Runs")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                Spacer()
                Text("\(currentPlanIndex + 1)/\(WorkoutPlan.fiveKTrainingPlan.count)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 4) {
                if let previousPlan {
                    contextRunRow(previousPlan, direction: "Previous")
                }

                selectedRunCard

                if let nextPlan {
                    contextRunRow(nextPlan, direction: "Next")
                }
            }

            HStack(spacing: 8) {
                Button {
                    selectAdjacentPlan(offset: -1)
                } label: {
                    Image(systemName: "chevron.up")
                        .frame(maxWidth: .infinity)
                }
                .disabled(previousPlan == nil)

                Button {
                    selectAdjacentPlan(offset: 1)
                } label: {
                    Image(systemName: "chevron.down")
                        .frame(maxWidth: .infinity)
                }
                .disabled(nextPlan == nil)
            }
            .buttonStyle(.bordered)
            .tint(.green)

            if !workoutManager.healthRecordingEnabled {
                Label("Timer-only mode", systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(.yellow)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var selectedRunCard: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(workoutManager.plan.planLabel)
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundStyle(.green)
                Spacer(minLength: 4)
                Text(durationText(workoutManager.plan.totalDuration))
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            Text(workoutManager.plan.name)
                .font(.system(size: 18, weight: .black, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            Text(workoutManager.plan.subtitle)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)

            Text(workoutManager.plan.goal)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .minimumScaleFactor(0.78)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(.green.opacity(0.9), lineWidth: 2)
        }
    }

    private func contextRunRow(_ plan: WorkoutPlan, direction: String) -> some View {
        Button {
            workoutManager.selectPlan(plan)
        } label: {
            HStack(spacing: 6) {
                Text(direction)
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .frame(width: 42, alignment: .leading)
                Text(plan.planLabel)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                Text(plan.name)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var currentPlanIndex: Int {
        WorkoutPlan.fiveKTrainingPlan.firstIndex(where: { $0.id == workoutManager.plan.id }) ?? 0
    }

    private var previousPlan: WorkoutPlan? {
        guard currentPlanIndex > 0 else { return nil }
        return WorkoutPlan.fiveKTrainingPlan[currentPlanIndex - 1]
    }

    private var nextPlan: WorkoutPlan? {
        let nextIndex = currentPlanIndex + 1
        guard nextIndex < WorkoutPlan.fiveKTrainingPlan.count else { return nil }
        return WorkoutPlan.fiveKTrainingPlan[nextIndex]
    }

    private func selectAdjacentPlan(offset: Int) {
        let nextIndex = min(max(currentPlanIndex + offset, 0), WorkoutPlan.fiveKTrainingPlan.count - 1)
        workoutManager.selectPlan(WorkoutPlan.fiveKTrainingPlan[nextIndex])
    }

    private var completionLogPreview: some View {
        let logs = workoutManager.completionLogs(for: workoutManager.plan)

        return VStack(alignment: .leading, spacing: 6) {
            Text("Completion Logs")
                .font(.caption.bold())

            if logs.isEmpty {
                Text("No completions yet for this workout.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(logs) { log in
                    CompletionLogRow(log: log) {
                        workoutManager.deleteCompletionLog(log)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var segmentPreview: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Run Preview")
                .font(.caption.bold())

            ForEach(workoutManager.plan.segments.prefix(10)) { segment in
                HStack {
                    Text(segment.title)
                        .font(.caption2.bold())
                    Spacer()
                    Text(durationText(segment.duration))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            if workoutManager.plan.segments.count > 10 {
                Text("+ \(workoutManager.plan.segments.count - 10) more cues")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func durationText(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds / 60)
        return "\(minutes)m"
    }
}

private struct CompletionLogRow: View {
    let log: RunCompletionLog
    let onDelete: () -> Void

    @State private var isDeleteRevealed = false
    @GestureState private var dragOffset: CGFloat = 0

    private let deleteWidth: CGFloat = 38

    var body: some View {
        ZStack(alignment: .trailing) {
            Button(role: .destructive) {
                onDelete()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .black))
                    .frame(width: deleteWidth, height: 44)
                    .background(.red, in: RoundedRectangle(cornerRadius: 8))
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete completion log")

            rowContent
                .offset(x: rowOffset)
                .gesture(
                    DragGesture(minimumDistance: 8)
                        .updating($dragOffset) { value, state, _ in
                            guard abs(value.translation.width) > abs(value.translation.height) else { return }
                            state = value.translation.width
                        }
                        .onEnded { value in
                            guard abs(value.translation.width) > abs(value.translation.height) else { return }
                            withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                                if value.translation.width < -18 {
                                    isDeleteRevealed = true
                                } else if value.translation.width > 12 {
                                    isDeleteRevealed = false
                                }
                            }
                        }
                )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var rowContent: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(log.completedAt, format: .dateTime.month(.abbreviated).day())
                    .font(.system(size: 10, weight: .semibold))
                Spacer()
                if !log.personalRecords.isEmpty {
                    Label("PR", systemImage: "rosette")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.yellow)
                }
            }

            HStack(spacing: 6) {
                Text(distanceText(log.distanceMeters))
                Text(timeText(log.elapsedTime))
                Text(paceText(log))
            }
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.75)

            HStack(spacing: 6) {
                Text("HR")
                    .foregroundStyle(.secondary)
                Text("Min \(heartRateText(log.minHeartRate))")
                Text("Avg \(heartRateText(log.averageHeartRate))")
                Text("Max \(heartRateText(log.maxHeartRate))")
            }
            .font(.system(size: 9, weight: .semibold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.72)
        }
        .padding(7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8))
    }

    private var rowOffset: CGFloat {
        let baseOffset = isDeleteRevealed ? -deleteWidth - 4 : 0
        return min(0, max(-deleteWidth - 4, baseOffset + dragOffset))
    }

    private func distanceText(_ meters: Double) -> String {
        String(format: "%.2f mi", meters / 1_609.344)
    }

    private func paceText(_ log: RunCompletionLog) -> String {
        guard let pace = log.averagePace else { return "-- /mi" }
        return "\(timeText(pace)) /mi"
    }

    private func heartRateText(_ heartRate: Double?) -> String {
        guard let heartRate else { return "--" }
        return "\(Int(heartRate))"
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
