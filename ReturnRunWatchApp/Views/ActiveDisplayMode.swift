import SwiftUI

#if os(iOS)
import UIKit
#endif

struct ActiveDisplayMode: ViewModifier {
    let isActive: Bool

    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    @State private var isFullPower = true
    @State private var dimTask: Task<Void, Never>?

    private let dimDelay: UInt64 = 15_000_000_000

    func body(content: Content) -> some View {
        content
            .overlay {
                Color.black
                    .opacity(isDimmed ? 0.48 : 0)
                    .allowsHitTesting(false)
                    .animation(.easeInOut(duration: 0.25), value: isDimmed)
            }
            .saturation(isDimmed ? 0.55 : 1)
            .brightness(isDimmed ? -0.06 : 0)
            .simultaneousGesture(TapGesture().onEnded(resetFullPowerMode))
            .simultaneousGesture(DragGesture(minimumDistance: 1).onEnded { _ in resetFullPowerMode() })
            .onAppear {
                updateIdleTimer()
                resetFullPowerMode()
            }
            .onDisappear {
                dimTask?.cancel()
                setIdleTimerDisabled(false)
            }
            .onChange(of: isActive) {
                updateIdleTimer()
                if isActive {
                    resetFullPowerMode()
                } else {
                    dimTask?.cancel()
                    isFullPower = true
                }
            }
            .onChange(of: isLuminanceReduced) {
                isFullPower = !isLuminanceReduced
            }
    }

    private var isDimmed: Bool {
        isActive && (isLuminanceReduced || !isFullPower)
    }

    private func resetFullPowerMode() {
        guard isActive else { return }
        dimTask?.cancel()
        isFullPower = true
        dimTask = Task {
            try? await Task.sleep(nanoseconds: dimDelay)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                isFullPower = false
            }
        }
    }

    private func updateIdleTimer() {
        setIdleTimerDisabled(isActive)
    }

    private func setIdleTimerDisabled(_ disabled: Bool) {
        #if os(iOS)
        UIApplication.shared.isIdleTimerDisabled = disabled
        #endif
    }
}

extension View {
    func activeDisplayMode(isActive: Bool) -> some View {
        modifier(ActiveDisplayMode(isActive: isActive))
    }
}
