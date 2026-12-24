import SwiftUI

/// 조준선의 네 팔이 설치, 로그인, 받기, 플레이다. 한 단계가 끝날 때마다 위에서부터 시계 방향으로 켜진다.
struct CrosshairView: View {
    let completedSteps: Int
    let isBusy: Bool

    static let stepNames = ["설치", "로그인", "받기", "플레이"]
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        ZStack {
            ForEach(Self.stepNames.indices, id: \.self) { step in
                arm(step).rotationEffect(.degrees(Double(step) * 90))
            }
            Circle().fill(Color.sight).frame(width: 7, height: 7)
        }
        .frame(width: 168, height: 168)
        .animation(reducesMotion ? nil : .easeOut(duration: 0.35), value: completedSteps)
        .accessibilityElement()
        .accessibilityLabel("진행 단계")
        .accessibilityValue(completedSteps == 4 ? "모두 끝남" : "4단계 중 \(completedSteps)단계 끝남, 다음은 \(Self.stepNames[completedSteps])")
    }

    private func arm(_ step: Int) -> some View {
        let isCurrent = step == completedSteps
        return VStack {
            Capsule()
                .fill(step < completedSteps ? Color.sight : Color.white.opacity(isCurrent ? 0.38 : 0.16))
                .frame(width: 9, height: 56)
                .phaseAnimator(isBusy && isCurrent && !reducesMotion ? [1, 0.35] : [1]) { arm, opacity in
                    arm.opacity(opacity)
                } animation: { _ in .easeInOut(duration: 0.8) }
            Spacer()
        }
    }
}

extension Color {
    /// 조준선 초록. 늘 어두운 바탕 위에만 쓴다.
    static let sight = Color(red: 0.31, green: 0.91, blue: 0.55)
    static let range = Color(red: 0.07, green: 0.09, blue: 0.10)
}
