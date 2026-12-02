# 아이폰에 설치하기 (Mac 없이, 무료 Apple ID)

GitHub Actions가 만든 **서명 안 된 `Someday.ipa`** 를 Windows PC의 **AltServer + AltStore** 로
무료 Apple ID 서명해서 아이폰에 설치한다.

- 무료 Apple ID 서명이라 **7일마다 갱신**해야 한다 (AltStore가 같은 Wi-Fi에서 자동/수동 갱신).
- 무료 계정은 이렇게 설치한 앱을 **동시에 3개**까지 (AltStore 자신 포함) 쓸 수 있다.

---

## 1. PC 준비 (처음 한 번)

1. **iTunes**와 **iCloud**를 Apple 웹사이트에서 받아 설치한다. **Microsoft Store 버전은 안 된다.**
   (이미 Store 버전이 있으면 지우고 다시 설치)
   - iTunes (64비트): https://www.apple.com/itunes/download/win64
   - iCloud: AltStore 안내 페이지의 직접 다운로드 링크 사용
     https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows
2. 위 안내 페이지에서 **AltServer for Windows**(`AltInstaller.zip`)를 받아 압축을 풀고 `Setup.exe` 실행.
3. AltServer를 실행한다. (방화벽 창이 뜨면 허용) 작업 표시줄 오른쪽 아래에 아이콘이 생긴다.
   - 문제가 생기면 AltServer를 **관리자 권한으로 실행**해 본다.

## 2. 아이폰에 AltStore 설치 (처음 한 번)

1. 아이폰을 USB로 PC에 연결하고, 아이폰에서 **"이 컴퓨터를 신뢰"** 를 누른다.
2. iTunes를 열고 아이폰 요약 화면에서 **"Wi-Fi를 통해 이 iPhone과 동기화"** 를 켠다. (자동 갱신에 필요)
3. 작업 표시줄의 AltServer 아이콘 → **Install AltStore** → 내 아이폰 선택.
4. Apple ID로 로그인한다. 앱 서명용으로 **별도 Apple ID를 하나 만들어 쓰는 것**을 추천.
5. 아이폰 설정:
   - **설정 → 일반 → VPN 및 기기 관리** → 내 Apple ID 개발자 → 신뢰
   - **설정 → 개인정보 보호 및 보안 → 개발자 모드** 켜기 → 재시동

## 3. Someday.ipa 받기

둘 중 편한 방법:

- **릴리스 (main에 병합된 최신)**: 저장소 → Releases → `Someday 최신 IPA` (`ipa-latest`) → `Someday.ipa`
- **Actions 아티팩트 (브랜치별)**: 저장소 → Actions → `아이폰 설치 파일 (IPA)` → 최근 실행 → Artifacts의
  `Someday-ipa` 다운로드 → zip을 풀면 `Someday.ipa`

## 4. 설치

**방법 A — 아이폰에서 (추천)**
1. `Someday.ipa`를 아이폰의 **파일 앱**에 넣는다. (아이폰 Safari로 GitHub에 로그인해서 바로 받거나, PC에서 iCloud Drive에 올리기)
2. AltStore 앱 → **My Apps** → 왼쪽 위 **+** → `Someday.ipa` 선택.
3. PC의 AltServer가 켜져 있고 **같은 Wi-Fi**여야 한다.

**방법 B — PC에서**
- 아이폰을 USB로 연결하고, **Shift 키를 누른 채** AltServer 아이콘 → Install AltStore → 아이폰 선택 → `Someday.ipa` 선택.

새 버전을 받으면 같은 방법으로 다시 설치하면 업데이트된다.

## 5. 7일마다 갱신

- AltStore → **My Apps** → **Refresh All**. (PC의 AltServer 실행 + 같은 Wi-Fi)
- PC가 켜져 있고 같은 Wi-Fi면 AltStore가 백그라운드에서 알아서 갱신하기도 한다.
- 7일이 지나 앱이 안 열리면 Refresh만 하면 된다. 다시 설치할 필요 없음.

## 자주 생기는 문제

| 증상 | 확인할 것 |
|---|---|
| AltServer가 아이폰을 못 찾음 | iTunes에서 아이폰이 보이는지, 신뢰 눌렀는지, iTunes/iCloud가 Store 버전이 아닌지 |
| "Could not find AltServer" | PC와 아이폰이 같은 Wi-Fi인지, iTunes Wi-Fi 동기화가 켜져 있는지, AltServer 실행 중인지 |
| 로그인 실패 | iCloud가 Apple 웹사이트 버전인지, 다른 Apple ID로 시도 |
| 앱이 바로 꺼짐 | 개발자 모드를 켜고 재시동했는지, 7일이 지났는지 (Refresh) |
