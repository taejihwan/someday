import UIKit

/// 입력칸 밖을 누르면 키보드를 내린다 (앱 전체, 시트 포함)
///
/// 창(UIWindow)에 탭 인식기를 하나 붙인다. 다른 버튼·목록의 탭은 그대로 동작하고(`cancelsTouchesInView = false`),
/// 입력칸 자체를 누른 경우는 무시해서 커서 이동·붙여넣기 메뉴가 방해받지 않는다.
final class KeyboardDismiss: NSObject, UIGestureRecognizerDelegate {
    static let shared = KeyboardDismiss()

    private var installedWindows = Set<ObjectIdentifier>()

    /// 앱이 화면에 뜬 뒤 한 번 부른다 (새 창이 생겼으면 다시 불러도 됨)
    @MainActor
    func install() {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
        for window in windows where !installedWindows.contains(ObjectIdentifier(window)) {
            let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
            tap.cancelsTouchesInView = false
            tap.delegate = self
            window.addGestureRecognizer(tap)
            installedWindows.insert(ObjectIdentifier(window))
        }
    }

    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        recognizer.view?.endEditing(true)
    }

    // 다른 제스처(버튼, 스크롤, 스와이프)와 함께 인식
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        true
    }

    // 입력칸(또는 그 안쪽)을 누른 경우는 키보드를 내리지 않는다
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        var view = touch.view
        while let current = view {
            if current is UITextField || current is UITextView { return false }
            view = current.superview
        }
        return true
    }
}
