import SwiftUI
import CoreMotion
import Combine

/// Experimental pulse estimate from head ballistocardiography:
/// each heartbeat nudges the head, and we look for that rhythm in the
/// accelerometer signal. Requires near-total stillness. Compare against
/// a real oximeter — this is best-effort, not medical-grade.
@MainActor
final class HeartRateManager: ObservableObject {
    private let engine: MotionEngine

    @Published var isConnected = false
    @Published var pulseBPM: Double = 0
    @Published var hasReading = false
    @Published var isStill = false
    @Published var confidence: Double = 0

    private struct Sample { let t: TimeInterval; let v: Double }
    private var buf: [Sample] = []
    private let window: TimeInterval = 12
    private let fs: Double = 50            // resample grid (Hz)
    private var lastCompute: TimeInterval = 0

    init(engine: MotionEngine) {
        self.engine = engine
        engine.$isConnected.assign(to: &$isConnected)
        engine.onSample { [weak self] motion in
            self?.process(motion)
        }
    }

    private func process(_ motion: CMDeviceMotion) {
        let t = motion.timestamp
        let ua = motion.userAcceleration
        let mag = (ua.x * ua.x + ua.y * ua.y + ua.z * ua.z).squareRoot()

        buf.append(Sample(t: t, v: mag))
        buf.removeAll { $0.t < t - window }

        updateStillness(now: t)

        guard t - lastCompute > 1.0 else { return }
        lastCompute = t

        if !isStill {
            hasReading = false
            return
        }
        compute()
    }

    private func updateStillness(now: TimeInterval) {
        let recent = buf.filter { $0.t >= now - 1.5 }.map(\.v)
        guard recent.count > 5 else { isStill = false; return }
        let mean = recent.reduce(0, +) / Double(recent.count)
        let varc = recent.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(recent.count)
        // Heartbeat motion is tiny; anything bigger than this is gross movement.
        isStill = varc.squareRoot() < 0.02
    }

    private func compute() {
        let span = (buf.last?.t ?? 0) - (buf.first?.t ?? 0)
        guard span >= 8, buf.count > 50 else { hasReading = false; return }

        let uniform = resample(buf, fs: fs)
        guard uniform.count > Int(fs * 4) else { hasReading = false; return }

        let filtered = bandpass(uniform, fs: fs)

        guard let (bpm, conf) = estimateBPM(filtered, fs: fs), conf > 0.3 else {
            hasReading = false
            confidence = 0
            return
        }
        pulseBPM = bpm
        confidence = conf
        hasReading = true
    }

    // MARK: - DSP

    private func resample(_ s: [Sample], fs: Double) -> [Double] {
        guard let t0 = s.first?.t, let t1 = s.last?.t, t1 > t0 else { return [] }
        let n = Int((t1 - t0) * fs)
        guard n > 2 else { return [] }
        var out = [Double]()
        out.reserveCapacity(n)
        var j = 0
        for i in 0..<n {
            let tx = t0 + Double(i) / fs
            while j < s.count - 2 && s[j + 1].t < tx { j += 1 }
            let a = s[j]
            let b = s[min(j + 1, s.count - 1)]
            let dt = b.t - a.t
            let frac = dt > 0 ? (tx - a.t) / dt : 0
            out.append(a.v + (b.v - a.v) * frac)
        }
        return out
    }

    /// High-pass (drop breathing/drift below ~0.8 Hz) then light low-pass.
    private func bandpass(_ x: [Double], fs: Double) -> [Double] {
        let hp = subtractMovingAverage(x, win: max(2, Int(1.2 * fs)))
        return movingAverage(hp, win: max(2, Int(0.08 * fs)))
    }

    private func movingAverage(_ x: [Double], win: Int) -> [Double] {
        guard win > 1, x.count > win else { return x }
        var out = [Double](repeating: 0, count: x.count)
        var sum = 0.0
        for i in 0..<x.count {
            sum += x[i]
            if i >= win { sum -= x[i - win] }
            out[i] = sum / Double(min(i + 1, win))
        }
        return out
    }

    private func subtractMovingAverage(_ x: [Double], win: Int) -> [Double] {
        let ma = movingAverage(x, win: win)
        return zip(x, ma).map { $0 - $1 }
    }

    private func estimateBPM(_ x: [Double], fs: Double) -> (bpm: Double, conf: Double)? {
        let n = x.count
        guard n > Int(fs * 3) else { return nil }
        let mean = x.reduce(0, +) / Double(n)
        let c = x.map { $0 - mean }
        var c0 = 0.0
        for v in c { c0 += v * v }
        guard c0 > 0 else { return nil }

        let minLag = Int(fs * 0.5)    // 120 bpm
        let maxLag = Int(fs * 1.25)   // 48 bpm
        guard maxLag < n else { return nil }

        var bestLag = -1
        var bestVal = 0.0
        for lag in minLag...maxLag {
            var sum = 0.0
            for i in 0..<(n - lag) { sum += c[i] * c[i + lag] }
            let norm = sum / c0
            if norm > bestVal { bestVal = norm; bestLag = lag }
        }
        guard bestLag > 0 else { return nil }
        return (60.0 / (Double(bestLag) / fs), bestVal)
    }
}
