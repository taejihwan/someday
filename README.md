# Someday

[![빌드](https://github.com/taejihwan/someday/actions/workflows/build.yml/badge.svg)](https://github.com/taejihwan/someday/actions/workflows/build.yml)

나만의 iOS 일정관리 앱 (SwiftUI, iPhone 전용, iOS 17+)

## 기능
- **월간 캘린더**: 날짜마다 카테고리 색 점, 날짜를 누르면 그날 일정 목록
- **사이드바**: 화면 왼쪽 가장자리에서 오른쪽으로 스와이프하거나 ☰ 버튼으로 열기
  - 결제 예정 (남은 기간 막대 그래프)
  - 카테고리 체크로 숨기기/보이기
  - 다가오는 일정 (날짜별 묶음)
- **새 일정**: 그날만 / 매주 반복 — 매주 반복은 반드시 종료일까지만
- **일정 수정 / 삭제**: 날짜 아래 일정을 누르면 수정, 왼쪽에서 오른쪽으로 밀면 삭제 버튼 (길게 밀면 바로 삭제)
  - 반복 일정은 "이 일정만 / 이후 일정 모두"를 골라서 수정·삭제
- **여러 날 일정**: 시작일~종료일을 정하면 달력에 날짜를 가로질러 이어진 막대로 표시 (주가 바뀌면 다음 줄로 이어짐)
- **결제일**: 다음 결제까지 남은 기간을 링 그래프와 막대 그래프로 표시 (D-day)
  - 관리 탭: 결제 추가, 눌러서 수정, 밀어서 삭제 (29~31일 결제는 그 날짜가 없는 달엔 말일)
- **공휴일**: 신정·설날·삼일절·어린이날·부처님오신날·현충일·광복절·추석·개천절·한글날·성탄절, 대체공휴일 자동 계산, 선거일. 달력에 빨간 숫자, 날짜를 누르면 이름 표시
- **카테고리 만들기**: 사이드바 카테고리 "편집"에서 추가(이름 + 색), 수정, 삭제, 순서 바꾸기. 새 일정 화면에서도 바로 만들 수 있음
- **저장**: 일정, 결제, 카테고리, 숨긴 카테고리를 SwiftData로 기기에 저장 (바뀔 때마다 바로 저장, 앱을 꺼도 유지)
  - 처음 설치하면 기본 카테고리 5개만 있고 일정·결제는 비어 있음
- **미리 알림**: 일정은 시작 1시간 전, 결제는 결제일 하루 전 오전 9시에 알림
  - 처음 실행할 때 알림 권한을 물어봄
  - iOS 제한(앱당 대기 알림 64개) 때문에 앞으로 30일 중 가까운 60개만 예약하고, 앱을 열 때마다 다시 채움

## 실행
1. `Someday.xcodeproj`를 Xcode 16 이상에서 열기
2. Signing & Capabilities에서 Team 선택
3. iPhone 시뮬레이터로 실행

### Mac 없이 아이폰에 설치 (무료 Apple ID)
GitHub Actions가 만든 서명 없는 `Someday.ipa`를 Windows PC의 AltStore로 설치한다 → [docs/ALTSTORE.md](docs/ALTSTORE.md)
- ipa 받기: [Releases의 `ipa-latest`](https://github.com/taejihwan/someday/releases/tag/ipa-latest) (main 최신) 또는 Actions → `아이폰 설치 파일 (IPA)` → Artifacts
- 7일마다 AltStore에서 Refresh

## 화면 보면서 작업하기
- **Xcode 프리뷰**: 각 화면 파일 아래 `#Preview` (캘린더, 다크 모드, 사이드바, 새 일정, 일정 수정, 결제일). 파일을 열고 ⌥⌘↩로 캔버스 열기
- **특정 화면으로 바로 실행** (Debug 빌드만): Xcode에서 Product → Scheme → Edit Scheme → Run → Arguments에 `-screen sidebar` 추가
  - `calendar` · `sidebar` · `add` · `edit` · `payments` · `paymentsManage` · `categories` · `holiday`
  - 이 옵션으로 켜면 알림 권한 창은 뜨지 않고, 저장된 데이터 대신 예시 데이터로 보여 줌 (`-persist YES`를 같이 주면 실제 저장 데이터)
- **스크린샷 한 번에 찍기** (Mac): `scripts/screenshots.sh` → `screenshots/` 폴더에 화면마다 라이트/다크 2장씩

## GitHub
- **빌드 자동 확인**: `main`에 푸시하거나 PR을 열면 GitHub Actions(macOS)가 시뮬레이터용으로 빌드 (`.github/workflows/build.yml`)
- **이슈 / PR 양식**: 버그 제보, 기능 제안, PR 체크리스트 (`.github/`)
- **화면 스크린샷**: 앱 코드를 푸시하면 시뮬레이터(iPhone 16)에서 화면별 라이트/다크 스크린샷을 찍어 [`screenshots` 브랜치](https://github.com/taejihwan/someday/tree/screenshots)의 브랜치별 폴더에 올림 (폴더를 열면 사진이 바로 보임, Actions Artifacts에도 있음) (`.github/workflows/screenshots.yml`)
- **아이폰 설치 파일**: 앱 코드를 푸시하면 서명 없는 `Someday.ipa`를 만들어 Artifacts에 올리고, `main`이면 `ipa-latest` 릴리스도 갱신 (`.github/workflows/ipa.yml`, `scripts/build-ipa.sh`)
- **Dependabot**: 워크플로의 Actions 버전을 매달 확인

## 구조
```
Someday/
├── SomedayApp.swift           앱 시작점
├── Models/
│   ├── Models.swift           카테고리, 일정, 반복 규칙, 결제, 남은 기간 계산
│   ├── Holidays.swift         한국 공휴일, 대체공휴일 계산
│   └── Helpers.swift          달력 계산, 날짜 포맷, 색상
├── Store/
│   ├── ScheduleStore.swift    데이터 보관 + 조회 (@Observable), 미리 알림 계산
│   ├── Persistence.swift      SwiftData 저장 (스키마 V1, 불러오기/저장)
│   └── ReminderScheduler.swift  미리 알림을 iOS 로컬 알림으로 예약
├── Debug/
│   └── DebugLaunch.swift      -screen 실행 옵션 (Debug 빌드 전용)
├── Views/
│   ├── ContentView.swift      캘린더 + 사이드바 드로어, 스와이프 제스처
│   ├── CalendarScreen.swift   달력, 날짜 칸, 일정 줄
│   ├── SidebarView.swift      사이드바, 막대 그래프
│   ├── EventEditorSheet.swift 새 일정 / 일정 수정·삭제 (반복, 여러 날)
│   ├── CategoryViews.swift    카테고리 관리, 카테고리 만들기/수정
│   └── PaymentsView.swift     결제일 화면 (현황: 링 그래프 / 관리: 추가·수정·삭제)
└── Assets.xcassets
```

## 할 일
- [x] SwiftData로 일정/결제/카테고리 저장
- [ ] iCloud 동기화 (여러 기기)
- [x] 결제일 추가/수정 화면
- [ ] 공휴일 표를 2031년 이후로 늘리기, 임시공휴일 발표되면 추가
- [x] 일정 수정/삭제 (반복 일정은 "이 일정만 / 이후 모두")
- [x] 결제일 전 알림 / 일정 1시간 전 알림
