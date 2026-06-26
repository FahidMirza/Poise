import SwiftUI
import CoreMotion
import UserNotifications
import Combine

@MainActor
final class PostureManager: ObservableObject {
    private let engine: MotionEngine
    private let defaults = UserDefaults.standard
    // New key — clears any stale gravity-vector baseline from the old build.
    private static let baselineKey = "postureBaselinePitch2"

    @Published var postureScore: Double = 0
    @Published var isConnected: Bool = false
    @Published var isCalibrated: Bool = false
    @Published var isCalibrating: Bool = false
    @Published var debugText: String = "no data yet"

    private var baselinePitch: Double?
    private var smoothPitch: Double?
    private var badPostureStart: Date?
    private var lastNotificationTime: Date?

    // calibration capture
    private let calibrationDuration: TimeInterval = 2.0
    private var calibrationStart: TimeInterval = 0
    private var calibrationAccum: Double = 0
    private var calibrationCount: Int = 0

    // diagnostics
    private var sampleCount = 0
    private var rateWindowStart: TimeInterval = 0
    private var measuredHz: Double = 0
    private var lastDebugUpdate: TimeInterval = 0

    var statusLabel: String {
        guard isConnected else { return "Connect your AirPods to start" }
        guard isCalibrated else { return "Sit up straight, then Calibrate" }
        if postureScore >= 70 { return "Good Posture" }
        if postureScore >= 40 { return "Lean Detected" }
        return "Bad Posture"
    }

    var scoreColor: Color {
        if postureScore >= 70 { return .green }
        if postureScore >= 40 { return .yellow }
        return .red
    }

    init(engine: MotionEngine) {
        self.engine = engine
        if let saved = defaults.object(forKey: Self.baselineKey) as? Double {
            baselinePitch = saved
            isCalibrated = true
        }
        engine.$isConnected.assign(to: &$isConnected)
        requestNotificationPermission()
        engine.onSample { [weak self] motion in
            self?.process(motion)
        }
    }

    // MARK: - Motion

    private func process(_ motion: CMDeviceMotion) {
        let t = motion.timestamp
        let rawPitch = motion.attitude.pitch

        // Light EMA to kill jitter while staying responsive.
        let a = 0.2
        let pitch: Double
        if let prev = smoothPitch {
            pitch = a * rawPitch + (1 - a) * prev
        } else {
            pitch = rawPitch
        }
        smoothPitch = pitch

        if isCalibrating {
            accumulateCalibration(pitch: pitch, at: t)
            return
        }

        // Sample-rate measurement
        sampleCount += 1
        if rateWindowStart == 0 { rateWindowStart = t }
        if t - rateWindowStart >= 1.0 {
            measuredHz = Double(sampleCount) / (t - rateWindowStart)
            sampleCount = 0
            rateWindowStart = t
        }

        if isCalibrated { updateScore(pitch: pitch) }

        if t - lastDebugUpdate >= 0.2 {
            lastDebugUpdate = t
            updateDebug(pitch: pitch)
        }
    }

    private func updateDebug(pitch: Double) {
        let pitchDeg = pitch * 180 / .pi
        var devDeg = 0.0
        if let base = baselinePitch {
            devDeg = (pitch - base) * 180 / .pi
        }
        debugText = String(
            format: "pitch=%.1f°  dev=%+.1f°  %.0f Hz",
            pitchDeg, devDeg, measuredHz
        )
    }

    // MARK: - Calibration

    func calibrate() {
        guard isConnected, smoothPitch != nil else { return }
        calibrationAccum = 0
        calibrationCount = 0
        calibrationStart = 0
        isCalibrating = true
    }

    private func accumulateCalibration(pitch: Double, at t: TimeInterval) {
        if calibrationStart == 0 { calibrationStart = t }
        calibrationAccum += pitch
        calibrationCount += 1

        guard t - calibrationStart >= calibrationDuration, calibrationCount > 0 else { return }

        let avg = calibrationAccum / Double(calibrationCount)
        baselinePitch = avg
        defaults.set(avg, forKey: Self.baselineKey)
        isCalibrating = false
        isCalibrated = true
        postureScore = 100
        badPostureStart = nil
    }

    // MARK: - Scoring

    /// Deviation of current head pitch from the calibrated "good posture" pitch.
    /// Uses attitude.pitch which CoreMotion keeps stable via accelerometer+gyro fusion.
    private func updateScore(pitch: Double) {
        guard let base = baselinePitch else { return }
        let deviation = abs(pitch - base)
        let maxDeviation = 0.35   // ~20 degrees → score hits 0
        postureScore = max(0, min(100, 100.0 * (1.0 - deviation / maxDeviation)))
        checkBadPosture()
    }

    // MARK: - Notifications

    private func checkBadPosture() {
        if postureScore < 50 {
            if badPostureStart == nil {
                badPostureStart = Date()
            } else if let start = badPostureStart, Date().timeIntervalSince(start) > 10 {
                sendNotificationIfNeeded()
            }
        } else {
            badPostureStart = nil
        }
    }

    private func sendNotificationIfNeeded() {
        let now = Date()
        if let last = lastNotificationTime, now.timeIntervalSince(last) < 60 { return }
        lastNotificationTime = now

        let content = UNMutableNotificationContent()
        content.title = "Poise"
        content.body = "Heads up! Fix your posture 🧍"
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }
}
