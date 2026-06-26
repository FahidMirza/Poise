import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject var postureManager: PostureManager

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Score row
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    if postureManager.isConnected && postureManager.isCalibrated {
                        Text("\(Int(postureManager.postureScore))%")
                            .font(.system(size: 36, weight: .bold, design: .rounded))
                            .foregroundStyle(postureManager.scoreColor)
                            .contentTransition(.numericText())
                            .animation(.easeInOut(duration: 0.3), value: postureManager.postureScore)
                    } else {
                        Text("--")
                            .font(.system(size: 36, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                    Text(postureManager.statusLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                // Mini arc
                ZStack {
                    Circle()
                        .stroke(Color.secondary.opacity(0.2), lineWidth: 7)
                    Circle()
                        .trim(from: 0, to: postureManager.isCalibrated
                              ? postureManager.postureScore / 100 : 0)
                        .stroke(
                            postureManager.scoreColor,
                            style: StrokeStyle(lineWidth: 7, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(.easeInOut(duration: 0.35), value: postureManager.postureScore)
                }
                .frame(width: 52, height: 52)
            }

            Divider()

            // Connection status
            HStack(spacing: 6) {
                Circle()
                    .fill(postureManager.isConnected ? Color.green : Color.red)
                    .frame(width: 7, height: 7)
                Text(postureManager.isConnected ? "AirPods Connected" : "AirPods Not Connected")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            Button(action: postureManager.calibrate) {
                Label("Recalibrate", systemImage: "scope")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .disabled(!postureManager.isConnected)
            .opacity(postureManager.isConnected ? 1 : 0.4)

            Button(action: openMainWindow) {
                Label("Open Poise", systemImage: "arrow.up.forward.app")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)

            Divider()

            Button(action: { NSApplication.shared.terminate(nil) }) {
                Label("Quit", systemImage: "power")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(width: 230)
    }

    private func openMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.windows.first { $0.canBecomeMain }?.makeKeyAndOrderFront(nil)
    }
}
