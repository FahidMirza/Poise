import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            PostureView()
                .tabItem { Label("Posture", systemImage: "figure.stand") }
            BreathingView()
                .tabItem { Label("Breathing", systemImage: "lungs.fill") }
        }
        .frame(width: 400, height: 580)
    }
}

struct PostureView: View {
    @EnvironmentObject var postureManager: PostureManager

    var body: some View {
        VStack(spacing: 28) {
            Text("Poise")
                .font(.title2)
                .fontWeight(.semibold)

            // Circular arc progress
            ZStack {
                Circle()
                    .stroke(Color.secondary.opacity(0.15), lineWidth: 18)

                Circle()
                    .trim(from: 0, to: postureManager.isCalibrated
                          ? postureManager.postureScore / 100 : 0)
                    .stroke(
                        postureManager.scoreColor,
                        style: StrokeStyle(lineWidth: 18, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.35), value: postureManager.postureScore)

                VStack(spacing: 6) {
                    if postureManager.isConnected && postureManager.isCalibrated {
                        Text("\(Int(postureManager.postureScore))%")
                            .font(.system(size: 52, weight: .bold, design: .rounded))
                            .foregroundStyle(postureManager.scoreColor)
                            .contentTransition(.numericText())
                            .animation(.easeInOut(duration: 0.3), value: postureManager.postureScore)
                    } else {
                        Text("--")
                            .font(.system(size: 52, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(width: 190, height: 190)

            // Status label
            Text(postureManager.statusLabel)
                .font(.headline)
                .foregroundStyle(
                    postureManager.isConnected && postureManager.isCalibrated
                        ? postureManager.scoreColor
                        : Color.secondary
                )
                .multilineTextAlignment(.center)

            // Connection pill
            HStack(spacing: 6) {
                Circle()
                    .fill(postureManager.isConnected ? Color.green : Color.red)
                    .frame(width: 8, height: 8)
                Text(postureManager.isConnected ? "AirPods Connected" : "AirPods Not Connected")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.quaternary, in: Capsule())

            // Calibrate button
            VStack(spacing: 8) {
                Button(action: postureManager.calibrate) {
                    Label(
                        postureManager.isCalibrating ? "Hold still…" : "Calibrate",
                        systemImage: postureManager.isCalibrating ? "hourglass" : "scope"
                    )
                    .frame(minWidth: 140)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!postureManager.isConnected || postureManager.isCalibrating)

                if postureManager.isCalibrating {
                    Text("Sit up straight — head level, eyes on the middle of the screen")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                } else if !postureManager.isCalibrated {
                    Text("Sit up straight (head level, not looking down), then press Calibrate")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }

            // Live sensor diagnostic — read these out while testing
            Text(postureManager.debugText)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
        }
        .padding(36)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
