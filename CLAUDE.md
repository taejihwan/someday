# Someday — 작업 안내

iPhone 전용 개인 일정관리 앱. SwiftUI, iOS 17+, 외부 패키지 없음.

## 규칙
- UI 문구는 한국어. 날짜 포맷은 `DateText`, 달력은 `Calendar.korean`(일요일 시작)을 사용한다.
- 상태는 `ScheduleStore`(`@Observable`) 하나에 모으고, 뷰는 `@Environment(ScheduleStore.self)`로 받는다.
- 반복 일정은 날짜마다 복사해 저장하지 않는다. `RepeatRule`로 저장하고 `occurs(on:calendar:)`로 계산한다.
- 매주 반복은 항상 종료일이 있어야 한다 (`.weekly(until:)`). 종료일 없는 반복은 만들지 않는다.
- 결제 남은 기간은 `Payment.status(today:calendar:)` 한 곳에서 계산한다.
- 카테고리 색은 `EventCategory.color`에만 정의한다.
- 프로젝트는 폴더 동기화(Xcode 16+)를 쓰므로 `Someday/` 안에 파일을 추가하면 `project.pbxproj`를 고칠 필요가 없다.

## 빌드
- macOS + Xcode에서만 빌드된다. Linux 환경에서는 빌드/실행 확인을 할 수 없으니 변경 후 사용자에게 Xcode에서 확인을 요청한다.
- GitHub Actions(`.github/workflows/build.yml`)가 PR마다 빌드하므로, 푸시 후 Actions 결과로도 빌드 여부를 확인할 수 있다. 스킴은 `Someday.xcodeproj/xcshareddata`에 공유돼 있다.
- `xcodebuild -project Someday.xcodeproj -scheme Someday -destination 'platform=iOS Simulator,name=iPhone 16' build`

## 다음 작업 후보
README.md의 "할 일" 참고.
