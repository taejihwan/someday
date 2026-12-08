# Someday

[![빌드](https://github.com/taejihwan/someday/actions/workflows/build.yml/badge.svg)](https://github.com/taejihwan/someday/actions/workflows/build.yml)

수업, 약속, 과제 마감, 매달 나가는 구독료까지 한 화면에서 보고 싶어서 만든 개인용 iPhone 일정 앱입니다.
기본 캘린더 앱으로는 결제일이나 할 일을 같이 보기가 불편했고, 한국 공휴일과 대체공휴일도 제대로 표시되면 좋겠다는 생각에서 시작했습니다.

SwiftUI로 만들었고 iOS 17 이상, iPhone에서 동작합니다. App Store에는 올리지 않았습니다.

<p>
  <img src="https://raw.githubusercontent.com/taejihwan/someday/screenshots/main/light-calendar.png" width="200" alt="달력">
  <img src="https://raw.githubusercontent.com/taejihwan/someday/screenshots/main/light-day.png" width="200" alt="날짜를 누른 화면">
  <img src="https://raw.githubusercontent.com/taejihwan/someday/screenshots/main/light-timetable.png" width="200" alt="주간 시간표">
  <img src="https://raw.githubusercontent.com/taejihwan/someday/screenshots/main/light-payments.png" width="200" alt="결제일">
  <img src="https://raw.githubusercontent.com/taejihwan/someday/screenshots/main/dark-day.png" width="200" alt="다크 모드">
</p>

## 이런 걸 할 수 있어요

**달력**
- 처음에는 달력이 화면을 꽉 채우고, 칸마다 그날 일정 제목이 보입니다. 날짜를 누르면 달력이 위로 작아지면서 그날 일정이 아래에 나옵니다.
- 여행이나 시험 기간처럼 며칠 이어지는 일정은 날짜를 가로지르는 막대로 표시됩니다.
- 반복은 매일, 매주(월·수처럼 요일 여러 개), 격주, 매월, 매년, 음력 매년(음력 생일)까지 됩니다. 고칠 때 "이 일정만"과 "이후 일정 모두" 중에서 고를 수 있습니다.
- 하루 종일 일정, 끝나는 시각, 장소, 메모를 넣을 수 있습니다.
- "내일 오후 3시 팀플", "매주 월수 9시 전공 수업"처럼 한 줄로 쓰면 날짜·시각·반복을 알아서 채웁니다.
- 설날·추석 같은 음력 공휴일, 대체공휴일, 선거일까지 빨간 날로 표시됩니다. 설정에서 음력 날짜를 같이 보거나 월요일부터 시작하게 바꿀 수 있습니다.
- 주간 시간표 화면에서 수업처럼 시간이 정해진 일정을 요일 × 시간 칸으로 봅니다. 학기 기간과 수업(요일·시간·강의실)을 한 번에 넣으면 학기 내내 반복되고, 공휴일 수업은 자동으로 빠집니다.
- 중요한 일정은 사이드바에 D-day로 고정해 둘 수 있습니다.

**결제일**
- 구독료, 통신비처럼 매월이나 매년 나가는 돈을 등록하면 다음 결제까지 며칠 남았는지 그래프로 보여 줍니다.
- 결제 하루 전에 알림이 오고(시각은 설정에서), 미리 낸 회차는 "결제 완료"로 표시해 알림을 끌 수 있습니다.
- 월 합계와 연 합계를 같이 볼 수 있습니다.

**할 일**
- 마감일이 있는 할 일은 사이드바에 이번 주 것만 D-day로 모아 보여 줍니다.

**알림과 알람**
- 일정 시작 전 기본 알림을 몇 분 전으로 할지(또는 끌지) 설정에서 정합니다.
- 일정마다 정시, 10분 전, 하루 전처럼 알람을 걸 수 있고, 기본 소리 네 가지나 내 음악 파일 중에서 소리를 고를 수 있습니다.
- iOS 26 이상에서는 시계 앱 알람처럼 무음 모드에서도 울립니다. 그보다 낮은 버전에서는 알림 소리로 울립니다.

**그 밖에**
- 일정, 결제, 할 일 검색
- 카테고리를 직접 만들고 색 정하기
- Face ID 잠금
- JSON 파일로 백업과 복원, 하루 한 번 자동 백업(파일 앱 → 나의 iPhone → Someday)
- 지운 직후 "되돌리기"
- 기본 캘린더 앱의 일정 가져오기, 그리고 반대로 Someday 일정을 기본 캘린더의 "Someday" 캘린더에 넣어 두기(위젯·Siri·Apple Watch에서도 보이게)
- 다크 모드, 큰 글자

데이터는 모두 기기 안에만 저장되고 서버로 보내지 않습니다. (iPhone 캘린더로 보내기를 켜고 그 캘린더가 iCloud에 있으면 iCloud 캘린더로 동기화됩니다.)

## 설치하기

Mac이 없어도 설치할 수 있습니다. GitHub Actions가 매번 서명하지 않은 `Someday.ipa`를 만들어 두고, 이 파일을 Windows PC의 AltStore로 무료 Apple ID 서명을 해서 설치합니다.

1. [Releases의 `ipa-latest`](https://github.com/taejihwan/someday/releases/tag/ipa-latest)에서 `Someday.ipa`를 받습니다.
2. [docs/ALTSTORE.md](docs/ALTSTORE.md)의 순서대로 AltStore로 설치합니다.

무료 Apple ID로 설치한 앱은 7일마다 AltStore에서 갱신해야 합니다.

Mac이 있다면 `Someday.xcodeproj`를 Xcode 16 이상에서 열고, Signing & Capabilities에서 Team을 고른 뒤 실행하면 됩니다. 무음 모드에서도 울리는 알람(AlarmKit)은 Xcode 26으로 빌드해야 들어갑니다.

## 개발 메모

- 외부 패키지 없이 SwiftUI, SwiftData, EventKit, AlarmKit만 씁니다.
- 반복 일정, 대체공휴일, 결제 남은 날짜처럼 틀리기 쉬운 계산은 `SomedayTests/`에 테스트가 있습니다. Xcode에서는 ⌘U, 터미널에서는 `scripts/run-tests.sh`로 돌립니다.
- 푸시할 때마다 GitHub Actions가 빌드와 테스트를 돌리고, 시뮬레이터 스크린샷을 찍어 [`screenshots` 브랜치](https://github.com/taejihwan/someday/tree/screenshots)에 올리고, 설치용 IPA를 만듭니다.
- Debug 빌드에서는 `-screen sidebar`처럼 실행 옵션을 주면 원하는 화면이 열린 채로 시작합니다. 가능한 값은 `Someday/Debug/DebugLaunch.swift`에 있습니다.
- 색은 `Someday/Models/Helpers.swift`에 이름을 붙여 두고 그 이름으로만 씁니다. 라벤더와 피치 파스텔 테마이고, 디자인을 정할 때 [UI UX Pro Max](https://github.com/nextlevelbuilder/ui-ux-pro-max-skill)(MIT)의 가이드를 참고했습니다.
- 알람 기본 소리는 `scripts/make-alarm-sounds.py`로 직접 합성했습니다.

```
Someday/
├── Models/     일정·결제·할 일 모델, 공휴일 계산, 색
├── Store/      ScheduleStore(상태), SwiftData 저장, 백업, 알림 예약
├── Services/   Face ID 잠금, 알람(AlarmKit), 알람 소리, 캘린더 가져오기
├── Views/      화면들
└── Sounds/     알람 기본 소리
SomedayTests/   단위 테스트
scripts/        빌드·테스트·스크린샷·IPA 스크립트
```

## 앞으로 하고 싶은 것

- [ ] 할 일 마감 알림
- [ ] 2031년 이후 음력 공휴일 표 채우기, 임시공휴일 생기면 추가
- [ ] 시간표에서 빈 칸을 눌러 바로 일정 추가
- [ ] 한 줄 입력이 알아듣는 말 늘리기 ("격일", "매달 마지막 날" 등)
- [ ] 여러 기기 동기화 (iCloud는 유료 개발자 계정이 있어야 해서 보류. 지금은 iPhone 캘린더로 보내기로 대신)
