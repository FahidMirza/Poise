import SwiftUI
import CoreMotion
import Combine

@MainActor
final class BreathingManager: ObservableObject {
    private let engine: MotionEngine

    @Published var isConnected = false
    @Published var breathsPerMin: Double = 0
    @Published var hasReading = false
    @Published var isStill = false
    @Published var orbScale: Double = 0.85       // live orb size
    @Published var waveform: [Double] = []        // normalized -1...1 for display
    @Published var isGuiding = false
    @Published var guideInhale = true

    /// One in/out phase of the guided pacer. 5s in + 5s out = ~6 breaths/min.
    let guidePhaseDuration: TimeInterval = 5.0

    private struct Sample { let t: TimeInterval; let v: Double }
    private var pitchBuf: [Sample] = []
    private var accelBuf: [Sample] = []
    private let window: TimeInterval = 30
    private var lastCompute: TimeInterval = 0
    private var guideTimer: Timer?

    var status: (text: String, color: Color) {
        if !isConnected { return ("Connect your AirPods", .secondary) }
        if isGuiding { return (guideInhale ? "Breathe in…" : "Breathe out…", .teal) }
        if !isStill { return ("Stay still to measure", .secondary) }
        if !hasReading { return ("Measuring…", .secondary) }
        if breathsPerMin <= 12 { return ("Calm", .green) }
        if breathsPerMin <= 20 { return ("Steady", .teal) }
        return ("Fast / shallow", .orange)
    }

    init(engine: MotionEngine) {
        self.engine = engine
        engine.$isConnected.assign(to: &$isConnected)
        engine.onSample { [weak self] motion in
            self?.process(motion)
        }
    }

    deinit {
        guideTimer?.invalidate()
    }

    // MARK: - Sample intake

    private func process(_ motion: CMDeviceMotion) {
        let t = motion.timestamp
        let pitch = motion.attitude.pitch
        let ua = motion.userAcceleration
        let mag = (ua.x * ua.x + ua.y * ua.y + ua.z * ua.z).squareRoot()

        pitchBuf.append(Sample(t: t, v: pitch))
        accelBuf.append(Sample(t: t, v: mag))
        let cutoff = t - window
        pitchBuf.removeAll { $0.t < cutoff }
        accelBuf.removeAll { $0.t < cutoff }

        updateStillness(now: t)

        // Guided mode owns the orb via its timer; skip live analysis.
        guard !isGuiding else { return }

        guard t - lastCompute > 0.4 else { return }
        lastCompute = t

        if !isStill {
            hasReading = false
            orbScale = 0.85
            return
        }
        computeBreathing()
    }

    // MARK: - Stillness gate

    private func updateStillness(now: TimeInterval) {
        let recent = accelBuf.filter { $0.t >= now - 1.5 }.map(\.v)
        guard recent.count > 5 else { isStill = false; return }
        let mean = recent.reduce(0, +) / Double(recent.count)
        let varc = recent.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(recent.count)
        isStill = varc.squareRoot() < 0.018   // g; talking/gesturing pushes well past this
    }

    // MARK: - Breath extraction

    private func computeBreathing() {
        let span = (pitchBuf.last?.t ?? 0) - (pitchBuf.first?.t ?? 0)
        guard span >= 15, pitchBuf.count > 30 else { hasReading = false; return }

        let detrended = detrend(pitchBuf)
        let smoothed = smooth(detrended)

        waveform = makeWaveform(smoothed.map(\.v))
        if let last = waveform.last {
            orbScale = 0.78 + 0.22 * ((last + 1) / 2)   // map -1...1 -> 0.78...1.0
        }

        let peaks = findPeaks(smoothed)
        guard peaks.count >= 3 else { hasReading = false; return }

        var intervals: [Double] = []
        for i in 1..<peaks.count { intervals.append(peaks[i] - peaks[i - 1]) }
        intervals.sort()
        let median = intervals[intervals.count / 2]
        guard median > 1.5, median < 8 else { hasReading = false; return }

        breathsPerMin = 60.0 / median
        hasReading = true
    }

    /// Remove slow posture drift with a centered ~6s moving average.
    private func detrend(_ s: [Sample]) -> [Sample] {
        let half = 3.0
        var out: [Sample] = []
        out.reserveCapacity(s.count)
        for (i, smp) in s.enumerated() {
            var sum = 0.0, n = 0
            var j = i
            while j >= 0, smp.t - s[j].t <= half { sum += s[j].v; n += 1; j -= 1 }
            j = i + 1
            while j < s.count, s[j].t - smp.t <= half { sum += s[j].v; n += 1; j += 1 }
            out.append(Sample(t: smp.t, v: smp.v - (n > 0 ? sum / Double(n) : smp.v)))
        }
        return out
    }

    /// Light ~0.5s moving average to kill jitter.
    private func smooth(_ s: [Sample]) -> [Sample] {
        let half = 0.5
        var out: [Sample] = []
        out.reserveCapacity(s.count)
        for (i, smp) in s.enumerated() {
            var sum = 0.0, n = 0
            var j = i
            while j >= 0, smp.t - s[j].t <= half { sum += s[j].v; n += 1; j -= 1 }
            j = i + 1
            while j < s.count, s[j].t - smp.t <= half { sum += s[j].v; n += 1; j += 1 }
            out.append(Sample(t: smp.t, v: n > 0 ? sum / Double(n) : smp.v))
        }
        return out
    }

    private func findPeaks(_ s: [Sample]) -> [TimeInterval] {
        guard s.count > 2 else { return [] }
        let vals = s.map(\.v)
        let mean = vals.reduce(0, +) / Double(vals.count)
        let std = (vals.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(vals.count)).squareRoot()
        let thresh = std * 0.3
        var peaks: [TimeInterval] = []
        var lastPeakT = -Double.infinity
        for i in 1..<(s.count - 1) {
            let v = s[i].v
            if v > s[i - 1].v, v >= s[i + 1].v, v > thresh, s[i].t - lastPeakT >= 1.5 {
                peaks.append(s[i].t)
                lastPeakT = s[i].t
            }
        }
        return peaks
    }

    private func makeWaveform(_ vals: [Double]) -> [Double] {
        guard !vals.isEmpty else { return [] }
        let maxAbs = max(vals.map(abs).max() ?? 1, 0.0001)
        let norm = vals.map { $0 / maxAbs }
        let target = 80
        guard norm.count > target else { return norm }
        let step = Double(norm.count) / Double(target)
        return (0..<target).map { norm[Int(Double($0) * step)] }
    }

    // MARK: - Guided pacer

    func toggleGuided() {
        isGuiding ? stopGuided() : startGuided()
    }

    private func startGuided() {
        isGuiding = true
        guideInhale = true
        orbScale = 0.55          // start from a full exhale so the first inhale is a clear swing
        scheduleGuidePhase()
    }

    private func scheduleGuidePhase() {
        guideTimer?.invalidate()
        orbScale = guideInhale ? 1.0 : 0.55
        guideTimer = Timer.scheduledTimer(withTimeInterval: guidePhaseDuration, repeats: false) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isGuiding else { return }
                self.guideInhale.toggle()
                self.scheduleGuidePhase()
            }
        }
    }

    private func stopGuided() {
        isGuiding = false
        guideTimer?.invalidate()
        guideTimer = nil
        orbScale = 0.85
    }
}
