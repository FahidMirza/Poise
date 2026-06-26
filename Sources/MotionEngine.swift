import SwiftUI
import CoreMotion
import Combine

/// Single owner of the AirPods motion stream. Posture and Breathing both
/// subscribe to this so we never run two CMHeadphoneMotionManager instances.
@MainActor
final class MotionEngine: NSObject, ObservableObject {
    @Published var isConnected = false

    private let manager = CMHeadphoneMotionManager()
    private var lastUpdate: Date?
    private var stalenessTimer: Timer?
    private var handlers: [(CMDeviceMotion) -> Void] = []

    override init() {
        super.init()
        manager.delegate = self
        startUpdates()
        startStalenessTimer()
    }

    deinit {
        manager.stopDeviceMotionUpdates()
        stalenessTimer?.invalidate()
    }

    func onSample(_ handler: @escaping (CMDeviceMotion) -> Void) {
        handlers.append(handler)
    }

    private func startUpdates() {
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let motion else { return }
            self.isConnected = true
            self.lastUpdate = Date()
            for handler in self.handlers {
                handler(motion)
            }
        }
    }

    private func startStalenessTimer() {
        stalenessTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                guard let last = self.lastUpdate else { return }
                if Date().timeIntervalSince(last) > 2.0 {
                    self.isConnected = false
                }
            }
        }
    }
}

extension MotionEngine: CMHeadphoneMotionManagerDelegate {
    // Called when compatible headphones connect while the app is running.
    nonisolated func headphoneMotionManagerDidConnect(_ manager: CMHeadphoneMotionManager) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.lastUpdate = nil
            self.startUpdates()
        }
    }

    // Immediate disconnect signal — cleaner than waiting for the staleness timer.
    nonisolated func headphoneMotionManagerDidDisconnect(_ manager: CMHeadphoneMotionManager) {
        Task { @MainActor [weak self] in
            self?.isConnected = false
            self?.lastUpdate = nil
        }
    }
}
