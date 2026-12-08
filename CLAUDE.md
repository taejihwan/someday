# Someday — 작업 안내

iPhone 전용 개인 일정관리 앱. SwiftUI, iOS 17+, 외부 패키지 없음.

## 규칙
- UI 문구는 한국어. 날짜 포맷은 `DateText`, 달력은 `Calendar.korean`(일요일 시작)을 사용한다.
- 상태는 `ScheduleStore`(`@Observable`) 하나에 모으고, 뷰는 `@Environment(ScheduleStore.self)`로 받는다.
- 반복 일정은 날짜마다 복사해 저장하지 않는다. `RepeatRule`(`.once` / `.repeating(Recurrence)`)로 저장하고 `occurs(on:calendar:)`로 계산한다. `Recurrence`(Models/Recurrence.swift)는 매일·매주(요일 여러 개)·매월·매년 + 간격(격주 등) + 음력(매년만, `LunarDate`)을 표현한다.
- 매일·매주 반복은 항상 종료일이 있어야 한다. 매월·매년만 종료일 없이 만들 수 있다 (`Recurrence.allowsNoEnd`).
- 일정 필드: 하루 종일(`isAllDay`, 알림 기준은 오전 9시), 끝 시각(`endTime`), 메모, 장소, 사이드바 D-day 고정(`pinnedDDay`). 표시 글자는 `timeText`, 반복 설명은 `repeatText`.
- 사용자 설정은 `Preferences`(기본 알림 몇 분 전/끔, 결제 알림, 월요일 시작, 음력 표시 등) 하나에 모으고 `store.apply(_:)`로만 바꾼다. 주 시작 요일은 `store.calendar.firstWeekday`에 들어 있으니 화면은 `store.calendar`를 쓴다.
- 한 줄 입력("내일 오후 3시 팀플")은 `QuickInputParser`에서만 해석한다. 알아듣는 말을 늘리면 `RecurrenceTests.swift`의 `QuickInputTests`에 추가한다.
- 반복 일정을 고치거나 지울 때는 `EditScope`(이 일정만 / 이후 모두)를 묻는다. "이 일정만"은 `skippedDays`에 그날을 넣어 반복에서 빼고, 고친 내용은 새 하루 일정으로 만든다. 변경은 `ScheduleStore.update(_:on:scope:)`, `delete(eventID:on:scope:)`로만 한다.
- 여러 날 일정은 `ScheduleEvent.endDay`(마지막 날)로 표현하고 반복하지 않는다. 달력에서는 `ScheduleStore.weekSpans(week:)`가 주마다 막대 위치(칸, 줄)를 계산하고 `WeekRow`가 이어진 막대로 그린다. 알림은 첫날(`starts(on:)`)에만 보낸다.
- 디자인은 "라벤더 파스텔" 테마 (UI UX Pro Max의 Soft UI 파스텔 방식 + 캘린더 앱 추천 슬레이트 바탕). 파스텔은 채우는 곳에만 쓰고, 글자·아이콘은 같은 계열의 진한 색. 화면에서는 `Helpers.swift`의 역할 이름 색(`appBackground`, `surface`, `hairline`, `brand`(글자), `brandFill`/`onBrandFill`(채움/그 위 글자), `action`/`onAction`(피치 버튼), `ink`, `inkMuted`, `warningText`, `destructive` 등)만 쓰고 색 값을 직접 쓰지 않는다. 카테고리·결제 색은 저장된 기본색에서 `category.fill`/`ink`/`mark`(= `Color.pastelFill/pastelInk/pastelMark`)로 만들어 쓴다. 새 색은 `Color.adaptive(light:dark:)`로 토큰을 추가하고, 글자는 두 모드 모두 대비 4.5:1 이상. 카드는 `surface` + `hairline` 테두리(그림자 없음), 모서리 12. 버튼 눌림은 `.buttonStyle(.pressable)`, List·Form은 `.themedList()`. 가장 중요한 버튼 하나만 `action`.
- UI를 바꿀 때는 `.claude/skills/ui-ux-pro-max`(UI UX Pro Max 스킬, MIT)의 `references/pro-rules.md` 체크리스트와 `data/stacks/swiftui.csv`를 참고한다. 이 폴더는 원본 복사본이라 고치지 않는다.
- 결제 남은 기간은 `Payment.status(today:calendar:)` 한 곳에서 계산한다.
- 달력 화면은 두 상태: 처음엔 달력만 크게(`isDayOpen == false`, 칸에 일정 제목), 날짜를 누르면 작아지고 아래에 그날 목록(`isDayOpen == true`). 다른 화면에서 날짜로 이동할 때는 `ContentView.showDay(_:)`로 연다.
- 사이드바: 메뉴(할 일·시간표·검색·설정), 고정한 D-day(있을 때만), 이번 주 할 일(D-day), 결제 예정만. 카테고리 관리·숨기기는 설정 → 카테고리 관리.
- 키보드는 `KeyboardDismiss`(창 전체 탭)로 입력칸 밖을 누르면 내려간다. 새 입력 화면의 목록·폼에는 `.scrollDismissesKeyboard(.interactively)`를 붙인다.
- 카테고리는 사용자가 만들고 고칠 수 있다 (`ScheduleStore.categories`). 일정은 `categoryID`만 저장하고, 화면에 쓸 때 `store.category(id:)`로 찾는다. 기본 카테고리는 `EventCategory.defaults`, 고를 수 있는 색은 `EventCategory.palette`에만 정의한다. 결제(`EventCategory.payment`)는 고정이고 결제일 화면의 관리 탭에서 관리한다.
- iPhone 캘린더로 보내기: `ScheduleStore.calendarExportItems(from:days:)`가 회차별 항목(열쇠 = `event/<id>/<yyyy-MM-dd>`)을 만들고, `CalendarExporter`(Services)가 Someday 전용 캘린더 안에서만 URL(`someday://occurrence/<열쇠>`)로 짝을 맞춰 만들기·고치기·지우기를 한다. 한 방향(Someday → 캘린더)이고, 가져온 일정(`externalID`가 "ek:")은 보내지 않는다.
- 시간표(`TimetableView`)의 칸 계산은 `ScheduleStore.timetableBlocks(week:)`, D-day 고정은 `pinnedDDays(today:)`, 음력 날짜는 `LunarDate`에서만 한다.
- 학기 시간표 등록(`SemesterSetupView`, 시간표 화면 오른쪽 위)은 `SemesterPlan`이 수업마다 "매주(요일들), 학기 마지막 날까지" 반복 일정을 만든다. 공휴일 건너뛰기는 저장 형식을 바꾸지 않고 그 회차를 `skippedDays`에 넣는다. 기본 학기 기간은 `SemesterPlan.defaultTerm`(1학기 3/2~6/19, 2학기 9/1~12/18).
- 지우기(일정·결제·할 일)는 `undoSnapshot`에 직전 상태를 남기고 `ContentView`의 `UndoToast`가 되돌리기를 보여 준다. 새 지우기 기능도 store 메서드 안에서 `rememberForUndo`를 부른다.
- 자동 백업은 `AutoBackup`(하루 한 번, 백그라운드로 갈 때, Documents/Backups, 7개 보관). 파일 앱에 보이도록 `Config/Someday-Info.plist`에 `UIFileSharingEnabled`가 있다.
- 글자 크기: 목록·폼은 텍스트 스타일(`.subheadline` 등)을 쓴다. 칸 폭이 정해진 달력·시간표만 작은 고정 크기나 `@ScaledMetric`을 쓰고 `.dynamicTypeSize(...xxLarge)`로 제한한다.
- 공휴일은 `KoreanHolidays`에서만 계산한다. 음력 공휴일은 `lunarTable`(연도별 양력 날짜), 선거일 같은 그해만의 휴일은 `oneOff`에 추가한다. 대체공휴일은 규칙으로 자동 계산된다.
- 저장은 SwiftData. 앱 안에서는 값 타입 모델과 `ScheduleStore`만 쓰고, 디스크에는 `Persistence.swift`의 Record(`SomedaySchemaV1`)로 옮겨 담는다. 앱이 `store`의 events/payments/categories/hiddenCategoryIDs 변경마다 `PersistenceController.save(_:)`를 부른다. 지금은 V5. 저장할 필드를 추가·변경하면 이전 버전(V1~V5)은 고치지 말고 `SomedaySchemaV6`와 `SomedayMigrationPlan` 단계를 추가하고, `DataTests`에 마이그레이션 테스트를 추가한다.
- 앱을 처음 설치하면 기본 카테고리만 있고 일정·결제는 비어 있다. 예시 데이터는 Xcode 프리뷰(`ScheduleStore()`)와 스크린샷 모드(`-screen`)에서만 쓴다.
- 백업 파일 형식은 `BackupFile`(Backup.swift)에만 정의한다. 앱 모델과 따로이므로, 필드를 추가하면 옵셔널로 추가하고(예전 백업에는 없음) `apply(to:)`에서 기본값을 채운다.
- 일정 알람: `ScheduleEvent.alarm`(`EventAlarm`: 몇 분 전 + 소리 id). 울릴 시각은 `ScheduleStore.alarms(from:)`에서만 계산한다(반복은 회차마다, 여러 날은 첫날만). iOS 26 이상이면 AlarmKit(`Services/SystemAlarms.swift`, `#if canImport(AlarmKit)` + `#available`)으로 무음에서도 울리는 알람, 아니면 `ReminderScheduler`가 고른 소리의 알림으로 대신한다. 알람 권한 문구는 `Config/Someday-Info.plist`.
- 알람 소리: 기본 소리는 `Someday/Sounds/*.wav`(`scripts/make-alarm-sounds.py`로 합성), 내 소리는 `AlarmSoundLibrary.importSound`가 `Library/Sounds/custom-<uuid>.caf`로 변환(앞 29초). 아이폰은 이 두 곳의 소리만, 30초까지만 울린다. 내 소리 파일은 백업에 들어가지 않는다.
- Face ID 잠금(`AppLock`)과 기본 캘린더 가져오기(`CalendarImporter`)는 `Services/`에 있다. 권한 설명 문구는 `project.pbxproj`의 `INFOPLIST_KEY_NS...UsageDescription`.
- 계산 로직(반복, 공휴일, 결제, 백업, 저장)을 바꾸면 `SomedayTests/`에 테스트를 추가한다. 테스트는 `seoul` 달력과 `date(…)` 도우미로 날짜를 만든다 (기기 시간대와 무관하게).
- 프로젝트는 폴더 동기화(Xcode 16+)를 쓰므로 `Someday/`, `SomedayTests/` 안에 파일을 추가하면 `project.pbxproj`를 고칠 필요가 없다.
- CI는 `scripts/select-xcode.sh`로 러너에 있는 가장 새 Xcode 26을 고른다 (AlarmKit에 필요). 없으면 기본 Xcode로 빌드되고 알람은 알림 소리로만 동작한다.
- 빌드 번호는 IPA 워크플로가 `scripts/set-build-number.sh`로 실행 번호를 넣는다 (저장소의 값은 1로 둔다). 버전(`MARKETING_VERSION`)은 직접 올린다.

## 빌드
- macOS + Xcode에서만 빌드된다. Linux 환경에서는 빌드/실행 확인을 할 수 없으니 변경 후 사용자에게 Xcode에서 확인을 요청한다.
- GitHub Actions(`.github/workflows/build.yml`)가 푸시·PR마다 빌드하고 단위 테스트를 돌린다. 푸시 후 결과를 확인하고, 실패하면 로그(`test.log` artifact 또는 Actions 출력)를 보고 고친다. 스킴은 `Someday.xcodeproj/xcshareddata`에 공유돼 있다.
- 화면 확인: 앱 코드를 푸시하면 `화면 스크린샷` 워크플로가 화면별 라이트/다크 PNG를 `screenshots` 브랜치의 `<브랜치 이름에서 /를 -로 바꾼 폴더>/`에 올린다. 워크플로가 끝나면 `git fetch origin screenshots`로 받아 `git show FETCH_HEAD:<폴더>/light-calendar.png > 파일`처럼 꺼내 직접 보고, UI를 바꿨으면 사용자에게도 보여 준다. (폴더 README의 커밋 SHA로 최신인지 확인) 새 화면을 만들면 `DebugLaunch.Screen`과 `scripts/screenshots.sh`의 `SCREENS`에 추가한다.
- 아이폰 설치: 사용자는 Mac이 없어서 `아이폰 설치 파일 (IPA)` 워크플로(`scripts/build-ipa.sh`)가 만든 서명 없는 ipa를 AltStore로 설치한다 (`docs/ALTSTORE.md`). 무료 Apple ID 서명이므로 유료 계정이 필요한 기능(푸시 알림, iCloud, App Groups 등 capability)은 추가하지 않는다. 로컬 알림은 괜찮다.
- `xcodebuild -project Someday.xcodeproj -scheme Someday -destination 'platform=iOS Simulator,name=iPhone 16' build`

## 다음 작업 후보
README.md의 "앞으로 하고 싶은 것" 참고.
