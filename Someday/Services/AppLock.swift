import SwiftUI
import LocalAuthentication

/// Face ID(또는 Touch ID, 기기 암호) 잠금
///
/// - 설정에서 켜면 앱이 백그라운드로 갔다가 돌아올 때, 그리고 처음 켤 때 잠긴다
/// - 앱 전환 화면에 일정이 보이지 않게 비활성 상태에서는 가림막을 씌운다
/// - Face ID가 안 되면 기기 암호로 연다 (`.deviceOwnerAuthentication`)
@Observable
final class AppLock {
    static let enabledKey = "faceIDLockEnabled"

    private(set) var isEnabled: Bool
    private(set) var isLocked: Bool
    private(set) var isAuthenticating = false
    var errorMessage: String?

    init(defaults: UserDefaults = .standard, disabled: Bool = false) {
        let enabled = !disabled && defaults.bool(forKey: Self.enabledKey)
        isEnabled = enabled
        isLocked = enabled
    }

    /// 이 기기에서 쓸 수 있는 생체 인증 이름 ("Face ID", "Touch ID", 없으면 "암호")
    var biometryName: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        default: return "기기 암호"
        }
    }

    /// 기기 암호조차 없으면 잠금을 켤 수 없다
    var isAvailable: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    func lock() {
        if isEnabled { isLocked = true }
    }

    @MainActor
    func unlock() async {
        guard isLocked, !isAuthenticating else { return }
        if await authenticate(reason: "일정을 보려면 잠금을 풀어 주세요.") {
            isLocked = false
        }
    }

    /// 잠금을 켤 때도 한 번 인증해서 실제로 되는지 확인한다
    @MainActor
    func setEnabled(_ enabled: Bool) async {
        guard enabled else {
            isEnabled = false
            isLocked = false
            UserDefaults.standard.set(false, forKey: Self.enabledKey)
            return
        }
        if await authenticate(reason: "\(biometryName) 잠금을 켜려면 확인해 주세요.") {
            isEnabled = true
            UserDefaults.standard.set(true, forKey: Self.enabledKey)
        }
    }

    @MainActor
    private func authenticate(reason: String) async -> Bool {
        isAuthenticating = true
        defer { isAuthenticating = false }
        let context = LAContext()
        context.localizedCancelTitle = "취소"
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            errorMessage = "이 기기에서는 잠금을 쓸 수 없어요. 기기 암호를 먼저 설정해 주세요."
            return false
        }
        do {
            let ok = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
            errorMessage = nil
            return ok
        } catch {
            return false
        }
    }
}

/// 잠겨 있을 때 앱 전체를 가리는 화면
struct LockScreen: View {
    @Environment(AppLock.self) private var lock

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "lock.fill")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(Color.brand)
            Text("Someday가 잠겨 있어요")
                .font(.title3.bold())
            Button {
                Task { await lock.unlock() }
            } label: {
                Label("\(lock.biometryName)로 열기", systemImage: lock.biometryName == "Face ID" ? "faceid" : "lock.open")
                    .font(.headline)
                    .foregroundStyle(Color.onBrandFill)
                    .padding(.horizontal, 24)
                    .frame(minHeight: 50)
                    .background(Capsule().fill(Color.brandFill))
            }
            .disabled(lock.isAuthenticating)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}

/// 앱 전환 화면에서 내용이 보이지 않게 가리는 막
struct PrivacyCover: View {
    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial)
            Image(systemName: "calendar")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
        }
        .ignoresSafeArea()
    }
}
