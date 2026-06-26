import SwiftUI

struct BreathingView: View {
    @EnvironmentObject var breathing: BreathingManager
    @EnvironmentObject var heart: HeartRateManager

    private var isActive: Bool {
        breathing.isConnected &&
        (breathing.isGuiding || (breathing.isStill && breathing.hasReading))
    }

    private var showPaused: Bool {
        breathing.isConnected && !breathing.isGuiding && !breathing.isStill
    }

    private var pulseText: String {
        guard heart.isConnected, heart.isStill, heart.hasReading else { return "--" }
        return "\(Int(heart.pulseBPM.rounded()))"
    }

    private var breathsText: String {
        guard breathing.isConnected, breathing.isStill, breathing.hasReading else { return "--" }
        return "\(Int(breathing.breathsPerMin.rounded()))"
    }

    private var statusText: String {
        if !breathing.isConnected { return "Connect your AirPods" }
        if !breathing.isStill { return "Stay still to measure" }
        if !breathing.hasReading && !heart.hasReading { return "Measuring… hold still" }
        return breathing.status.text
    }

    var body: some View {
        VStack(spacing: 22) {
            Text("Breathing")
                .font(.title2)
                .fontWeight(.semibold)

            // The breathing orb
            ZStack {
                Circle()
                    .fill(Color.teal.opacity(0.08))
                    .frame(width: 240, height: 240)

                BreathingOrb(
                    scale: breathing.orbScale,
                    dim: !isActive,
                    duration: breathing.isGuiding ? breathing.guidePhaseDuration : 0.5
                )

                if showPaused {
                    Text("Stay still\nto measure")
                        .font(.callout)
                        .fontWeight(.medium)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white)
                        .shadow(radius: 4)
                } else if !breathing.isConnected {
                    Text("Connect\nyour AirPods")
                        .font(.callout)
                        .fontWeight(.medium)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 240, height: 240)

            // Reading
            if breathing.isGuiding {
                VStack(spacing: 6) {
                    Text(breathing.guideInhale ? "Breathe in" : "Breathe out")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.teal)
                        .contentTransition(.opacity)
                        .animation(.easeInOut(duration: 0.4), value: breathing.guideInhale)
                    Text("Follow the orb · guided pace 6 / min")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            } else {
                // Oximeter-style dual readout: pulse + breaths
                HStack(spacing: 36) {
                    VitalStat(
                        icon: "heart.fill",
                        value: pulseText,
                        unit: "bpm · beta",
                        color: .pink
                    )
                    VitalStat(
                        icon: "lungs.fill",
                        value: breathsText,
                        unit: "breaths/min",
                        color: .teal
                    )
                }
                Text(statusText)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            // Live waveform
            BreathingWave(samples: breathing.waveform)
                .frame(height: 38)
                .padding(.horizontal, 8)
                .opacity(breathing.isGuiding ? 0 : (isActive ? 1 : 0.25))

            Spacer(minLength: 0)

            Button(action: breathing.toggleGuided) {
                Label(
                    breathing.isGuiding ? "Stop Guided Breathing" : "Start Guided Breathing",
                    systemImage: breathing.isGuiding ? "stop.fill" : "wind"
                )
                .frame(minWidth: 180)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(.teal)
            .disabled(!breathing.isConnected)
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct VitalStat: View {
    let icon: String
    let value: String
    let unit: String
    let color: Color

    var body: some View {
        VStack(spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Image(systemName: icon)
                    .foregroundStyle(color)
                    .font(.system(size: 20))
                Text(value)
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                    .foregroundStyle(value == "--" ? Color.secondary : color)
                    .contentTransition(.numericText())
                    .animation(.easeInOut(duration: 0.3), value: value)
            }
            Text(unit)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

struct BreathingOrb: View {
    let scale: Double
    let dim: Bool
    let duration: Double

    var body: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [Color.teal.opacity(0.95), Color.blue.opacity(0.45)],
                    center: .center,
                    startRadius: 4,
                    endRadius: 110
                )
            )
            .frame(width: 200, height: 200)
            .scaleEffect(scale)
            .opacity(dim ? 0.3 : 1)
            .shadow(color: .teal.opacity(dim ? 0 : 0.4), radius: 22)
            .animation(.easeInOut(duration: duration), value: scale)
            .animation(.easeInOut(duration: 0.3), value: dim)
    }
}

struct BreathingWave: View {
    let samples: [Double]

    var body: some View {
        GeometryReader { geo in
            Path { path in
                guard samples.count > 1 else { return }
                let w = geo.size.width
                let h = geo.size.height
                let stepX = w / CGFloat(samples.count - 1)
                for (i, v) in samples.enumerated() {
                    let x = CGFloat(i) * stepX
                    let y = h / 2 - CGFloat(v) * (h / 2 - 2)
                    if i == 0 {
                        path.move(to: CGPoint(x: x, y: y))
                    } else {
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                }
            }
            .stroke(
                Color.teal.opacity(0.85),
                style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
            )
        }
    }
}
