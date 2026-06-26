import SwiftUI

@main
struct PostureGuardApp: App {
    @StateObject private var engine: MotionEngine
    @StateObject private var posture: PostureManager
    @StateObject private var breathing: BreathingManager
    @StateObject private var heart: HeartRateManager

    init() {
        let engine = MotionEngine()
        _engine = StateObject(wrappedValue: engine)
        _posture = StateObject(wrappedValue: PostureManager(engine: engine))
        _breathing = StateObject(wrappedValue: BreathingManager(engine: engine))
        _heart = StateObject(wrappedValue: HeartRateManager(engine: engine))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(posture)
                .environmentObject(breathing)
                .environmentObject(heart)
        }
        .windowResizability(.contentSize)

        MenuBarExtra {
            MenuBarView()
                .environmentObject(posture)
        } label: {
            MenuBarLabel(score: posture.postureScore,
                         isConnected: posture.isConnected,
                         isCalibrated: posture.isCalibrated,
                         color: posture.scoreColor)
        }
        .menuBarExtraStyle(.window)
    }
}

struct MenuBarLabel: View {
    let score: Double
    let isConnected: Bool
    let isCalibrated: Bool
    let color: Color

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "person.bust")
                .imageScale(.small)
            Text(isConnected && isCalibrated ? "\(Int(score))%" : "--")
                .monospacedDigit()
        }
        .foregroundStyle(isConnected && isCalibrated ? color : Color.primary)
    }
}
