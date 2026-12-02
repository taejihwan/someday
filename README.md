# Someday

나만의 iOS 일정관리 앱 (SwiftUI, iPhone 전용, iOS 17+)

## 기능
- **월간 캘린더**: 날짜마다 카테고리 색 점, 날짜를 누르면 그날 일정 목록
- **사이드바**: 화면 왼쪽 가장자리에서 오른쪽으로 스와이프하거나 ☰ 버튼으로 열기
  - 결제 예정 (남은 기간 막대 그래프)
  - 카테고리 체크로 숨기기/보이기
  - 다가오는 일정 (날짜별 묶음)
- **새 일정**: 그날만 / 매주 반복 — 매주 반복은 반드시 종료일까지만
- **결제일**: 다음 결제까지 남은 기간을 링 그래프와 막대 그래프로 표시 (D-day)

## 실행
1. `Someday.xcodeproj`를 Xcode 16 이상에서 열기
2. Signing & Capabilities에서 Team 선택
3. iPhone 시뮬레이터로 실행

## 구조
```
Someday/
├── SomedayApp.swift           앱 시작점
├── Models/
│   ├── Models.swift           카테고리, 일정, 반복 규칙, 결제, 남은 기간 계산
│   └── Helpers.swift          달력 계산, 날짜 포맷, 색상
├── Store/
│   └── ScheduleStore.swift    데이터 보관 + 조회 (@Observable)
├── Views/
│   ├── ContentView.swift      캘린더 + 사이드바 드로어, 스와이프 제스처
│   ├── CalendarScreen.swift   달력, 날짜 칸, 일정 줄
│   ├── SidebarView.swift      사이드바, 막대 그래프
│   ├── AddEventSheet.swift    새 일정 (반복 설정)
│   └── PaymentsView.swift     결제일 화면 (링 그래프)
└── Assets.xcassets
```

## 할 일
- [ ] SwiftData로 일정/결제 저장 (지금은 메모리에만 있어서 앱을 끄면 사라짐)
- [ ] 결제일 추가/수정 화면
- [ ] 일정 수정/삭제 (반복 일정은 "이 일정만 / 이후 모두")
- [ ] 결제일 전 알림
