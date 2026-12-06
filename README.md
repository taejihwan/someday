# Someday

[![빌드](https://github.com/taejihwan/someday/actions/workflows/build.yml/badge.svg)](https://github.com/taejihwan/someday/actions/workflows/build.yml)

나만의 iOS 일정관리 앱 (SwiftUI, iPhone 전용, iOS 17+)

## 기능
- **월간 캘린더**: 처음엔 달력만 화면 가득 (칸마다 일정 제목). 날짜를 누르면 달력이 위로 작아지고 아래에 그날 일정 목록, 같은 날을 다시 누르거나 ⌄·아래로 끌면 닫힘
- **사이드바**: 화면 왼쪽 가장자리에서 오른쪽으로 스와이프하거나 ☰ 버튼으로 열기
  - 메뉴 (할 일, 검색, 설정)
  - 이번 주 할 일 (D-day, 지난 것은 D+n), 동그라미를 눌러 완료
  - 결제 예정 (남은 기간 막대 그래프)
- **새 일정**: 그날만 / 매주 반복 — 매주 반복은 반드시 종료일까지만
- **일정 수정 / 삭제**: 날짜 아래 일정을 누르면 수정, 왼쪽에서 오른쪽으로 밀면 삭제 버튼 (길게 밀면 바로 삭제)
  - 반복 일정은 "이 일정만 / 이후 일정 모두"를 골라서 수정·삭제
- **여러 날 일정**: 시작일~종료일을 정하면 달력에 날짜를 가로질러 이어진 막대로 표시 (주가 바뀌면 다음 줄로 이어짐)
- **결제일**: 다음 결제까지 남은 기간을 링 그래프와 막대 그래프로 표시 (D-day)
  - 관리 탭: 결제 추가, 눌러서 수정, 밀어서 삭제 (29~31일 결제는 그 날짜가 없는 달엔 말일)
  - 매월 / 매년 결제, 메모(결제 수단 등), "결제 완료로 표시"(그 회차 알림 끔), 월·연 합계
  - 결제마다 색 고르기: 그래프와 달력(점·칸 제목·목록)에 같은 색 (기본은 라벤더, 3일 전부터 피치)
- **공휴일**: 신정·설날·삼일절·어린이날·부처님오신날·현충일·광복절·추석·개천절·한글날·성탄절, 대체공휴일 자동 계산, 선거일. 달력에 빨간 숫자, 날짜를 누르면 이름 표시
- **카테고리 만들기**: 설정 → 카테고리 관리에서 추가(이름 + 색), 수정, 숨기기(눈 모양), 삭제, 순서 바꾸기. 새 일정 화면에서도 바로 만들 수 있음
- **키보드**: 입력칸 밖을 누르거나 목록을 스크롤하면 키보드가 내려감
- **검색**: 달력 위 돋보기. 검색칸이 위에 바로 보이고 열리면 바로 입력. 일정 제목·카테고리, 결제 이름·메모, 할 일에서 찾고, 누르면 그 날짜로 이동 (반복 일정은 가장 가까운 회차)
- **할 일**: 체크리스트. 바로 입력해서 추가, 마감일 선택, 마감 지남/오늘/예정/마감일 없음/완료로 묶음
- **설정**
  - **Face ID 잠금**: 앱을 열 때마다 Face ID(안 되면 기기 암호), 앱 전환 화면에서도 가림
  - **백업 내보내기·가져오기**: JSON 파일 하나로 (파일 앱, iCloud Drive 등에 보관). 가져오면 지금 데이터가 백업으로 바뀜
  - **iPhone 캘린더에서 가져오기**: 캘린더·기간·넣을 카테고리를 골라 복사, 이미 가져온 건 건너뜀
  - **앱 정보**: 버전과 빌드 번호
- **저장**: 일정, 결제, 카테고리, 숨긴 카테고리를 SwiftData로 기기에 저장 (바뀔 때마다 바로 저장, 앱을 꺼도 유지)
  - 처음 설치하면 기본 카테고리 5개만 있고 일정·결제는 비어 있음
- **알람**: 일정마다 정시 / 5·10·30분 전 / 1시간 전 / 하루 전에 울리기, 소리 고르기
  - iOS 26 이상: 시계 앱 알람처럼 무음 모드에서도 울리고 "끄기" 화면이 뜸 (AlarmKit, 처음 한 번 허용)
  - 그보다 낮으면 고른 소리의 알림으로 울림 (무음 모드에서는 진동만)
  - 소리: 기본 소리 4개(차임·마림바·디지털·새벽), 아이폰 기본음, 파일 앱에서 가져온 내 음악(앞 29초) — 미리 듣기 가능
  - 반복 일정은 회차마다, 여러 날 일정은 첫날에만. 알람이 있는 일정은 목록에 ⏰ 표시
- **미리 알림**: 일정은 시작 1시간 전, 결제는 결제일 하루 전 오전 9시에 알림
  - 처음 실행할 때 알림 권한을 물어봄
  - iOS 제한(앱당 대기 알림 64개) 때문에 앞으로 30일 중 가까운 60개만 예약하고, 앱을 열 때마다 다시 채움

## 디자인
"라벤더 파스텔" 테마 — [UI UX Pro Max](https://github.com/nextlevelbuilder/ui-ux-pro-max-skill)의 Soft UI(대비를 높인 파스텔) 방식
- 바탕: 라이트는 슬레이트 `#F8FAFC`(캘린더 앱 추천), 다크는 짙은 회색 `#121212`
- 주 색: 라벤더 — 채움은 파스텔 `#E4DEFF`, 글자·아이콘은 진한 라벤더 `#4F3FB0` (다크에서는 파스텔이 글자색)
- 행동 색: 피치 `#FFDCC8` + 진한 피치 글자 (새 일정 추가 버튼)
- 카테고리·결제 색도 파스텔 막대 + 진한 글자로 (저장된 색은 그대로, 화면에서만 변환). 글자 대비는 모든 색에서 4.5:1 이상
- 흰 카드 + 얇은 테두리(그림자 없음), 누를 때 살짝 흐려지는 반응, 날짜 선택·완료 진동
- 앱 아이콘: 피치 → 라벤더 그라데이션 바탕에 흰 일정 막대와 오늘 세로선
- 색은 `Someday/Models/Helpers.swift`의 역할 이름(토큰)으로만 쓴다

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
  - `calendar` · `day` · `sidebar` · `add` · `edit` · `payments` · `paymentsManage` · `categories` · `holiday` · `todos` · `search` · `settings` · `sounds`
  - 이 옵션으로 켜면 알림 권한 창은 뜨지 않고, 저장된 데이터 대신 예시 데이터로 보여 줌 (`-persist YES`를 같이 주면 실제 저장 데이터)
- **스크린샷 한 번에 찍기** (Mac): `scripts/screenshots.sh` → `screenshots/` 폴더에 화면마다 라이트/다크 2장씩

## 테스트
`SomedayTests/` (Swift Testing). 틀리기 쉬운 계산을 확인한다.
- 반복 일정(매주, 이 일정만/이후 모두 수정·삭제, 여러 날 막대, 알림 시각)
- 공휴일·대체공휴일 (2025~2028년 발표 날짜와 비교)
- 결제 남은 날짜 (31일 결제, 윤년, 매년 결제, 결제 완료)
- 백업 JSON 왕복, SwiftData 저장·V1→V2 마이그레이션, 기본 캘린더 일정 변환

Xcode에서 ⌘U, 또는 Mac 터미널에서 `scripts/run-tests.sh`

## GitHub
- **빌드 + 단위 테스트**: 앱 코드를 푸시하거나 PR을 열면 GitHub Actions(macOS)가 빌드하고 테스트를 돌림 (`.github/workflows/build.yml`)
- **빌드 번호 자동 증가**: IPA 워크플로가 실행 번호를 빌드 번호로 넣음 (`scripts/set-build-number.sh`, 설정 → 앱 정보에서 확인)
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
│   ├── Persistence.swift      SwiftData 저장 (스키마 V1 → V4 마이그레이션, 불러오기/저장)
│   ├── Backup.swift           백업 JSON 형식 (내보내기·가져오기)
│   └── ReminderScheduler.swift  미리 알림을 iOS 로컬 알림으로 예약
├── Services/
│   ├── AppLock.swift          Face ID 잠금, 잠금 화면
│   ├── KeyboardDismiss.swift  입력칸 밖을 누르면 키보드 내리기
│   ├── AlarmSounds.swift      알람 소리 목록, 내 소리 가져오기(변환), 미리 듣기
│   ├── SystemAlarms.swift     iOS 26 AlarmKit 알람 (없으면 알림으로 대신)
│   └── CalendarImporter.swift iPhone 캘린더(EventKit)에서 가져오기
├── Debug/
│   └── DebugLaunch.swift      -screen 실행 옵션 (Debug 빌드 전용)
├── Views/
│   ├── ContentView.swift      캘린더 + 사이드바 드로어, 스와이프 제스처
│   ├── CalendarScreen.swift   달력, 날짜 칸, 일정 줄
│   ├── SidebarView.swift      사이드바, 막대 그래프
│   ├── EventEditorSheet.swift 새 일정 / 일정 수정·삭제 (반복, 여러 날)
│   ├── TodoListView.swift     할 일 체크리스트
│   ├── SearchView.swift       검색
│   ├── SettingsView.swift     설정 (잠금, 백업, 캘린더 가져오기, 앱 정보)
│   ├── CalendarImportView.swift 캘린더 가져오기 화면
│   ├── CategoryViews.swift    카테고리 관리, 카테고리 만들기/수정
│   └── PaymentsView.swift     결제일 화면 (현황: 링 그래프 / 관리: 추가·수정·삭제)
└── Assets.xcassets
```

## 할 일
- [x] SwiftData로 일정/결제/카테고리 저장
- [ ] iCloud 동기화 (여러 기기)
- [ ] 할 일 마감 알림
- [x] 결제일 추가/수정 화면
- [ ] 공휴일 표를 2031년 이후로 늘리기, 임시공휴일 발표되면 추가
- [x] 일정 수정/삭제 (반복 일정은 "이 일정만 / 이후 모두")
- [x] 결제일 전 알림 / 일정 1시간 전 알림
