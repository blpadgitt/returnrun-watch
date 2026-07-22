import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var workoutManager: WorkoutManager

    var body: some View {
        Group {
            switch workoutManager.state {
            case .running, .paused:
                RunSessionView()
            case .finished:
                SummaryView()
            case .unavailable(let message):
                VStack(spacing: 8) {
                    Text("Unavailable")
                        .font(.headline)
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button {
                        workoutManager.retryAuthorization()
                    } label: {
                        Label("Retry", systemImage: "heart")
                    }
                    Button {
                        workoutManager.continueWithoutHealthRecording()
                    } label: {
                        Label("Timer Only", systemImage: "timer")
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
            default:
                PlanStartView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .ignoresSafeArea(.container, edges: .all)
        .onAppear {
            if case .idle = workoutManager.state {
                workoutManager.requestAuthorization()
            }
        }
    }
}
