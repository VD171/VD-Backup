<!--
  ======================================================================
   VD BACKUP  ::  root backup & restore, no grant prompt
   Full app/data backup & restore as root: KernelSU/APatch/Magisk WebUI.

   Copyright (C) 2026  VD171
   SPDX-License-Identifier: AGPL-3.0-or-later

   Free software under the GNU AGPL v3 or later. NETWORK COPYLEFT: run a
   modified version, even as a service, and you MUST offer its source.

   Site           : https://vd171.ru
   Site           : https://vd.priv8.ru
   Site           : https://vd171.github.io/VD-Modules/
   Source         : https://github.com/VD171/VD-Backup
   GitHub         : @VD171 https://github.com/VD171
   XDA-Developers : @VD171 https://xdaforums.com/m/vd171.4699873/
   XDA thread     : https://xdaforums.com/t/VD-Backup.4807267/
   Telegram       : @VD_Priv8 https://t.me/VD_Priv8
   Channel        : @Priv8_VD https://t.me/Priv8_VD
   Discord        : @VD.Priv8 https://discord.com/users/1296831918989639721
   E-mail         : vd.priv8@pm.me
  ======================================================================
-->

> **Languages:** [English](../FILE-STRUCTURE.md) · [العربية](../ar/FILE-STRUCTURE.md) · [Čeština](../cs/FILE-STRUCTURE.md) · [Deutsch](../de/FILE-STRUCTURE.md) · [Español](../es/FILE-STRUCTURE.md) · [فارسی](../fa/FILE-STRUCTURE.md) · [Français](../fr/FILE-STRUCTURE.md) · [हिन्दी](../hi/FILE-STRUCTURE.md) · [Bahasa Indonesia](../id/FILE-STRUCTURE.md) · [Italiano](../it/FILE-STRUCTURE.md) · [日本語](../ja/FILE-STRUCTURE.md) · 한국어 · [Nederlands](../nl/FILE-STRUCTURE.md) · [Polski](../pl/FILE-STRUCTURE.md) · [Português](../pt/FILE-STRUCTURE.md) · [Русский](../ru/FILE-STRUCTURE.md) · [Svenska](../sv/FILE-STRUCTURE.md) · [ไทย](../th/FILE-STRUCTURE.md) · [Türkçe](../tr/FILE-STRUCTURE.md) · [Українська](../uk/FILE-STRUCTURE.md) · [Tiếng Việt](../vi/FILE-STRUCTURE.md) · [中文](../zh/FILE-STRUCTURE.md)

---

# 파일 구조

어디서 시작해야 할지 알 수 있도록 주석을 단 저장소 지도입니다.

```
VD-Backup/
├── module/                         # 플래시 가능한 모듈 (이것이 바로 zip 루트)
│   ├── module.prop                 # id, 이름, 버전 (v1.0, v1.01...), versionCode, 작성자
│   ├── customize.sh                # 설치: 가드, 설정 시드, 권한 설정
│   ├── service.sh                  # 부트 훅: 부팅을 기다렸다가 스케줄러를 시작
│   ├── uninstall.sh                # 사용자 데이터는 유지하고 일시적 상태만 제거
│   ├── sepolicy.rule               # SELinux 규칙 (아직 필요 없음)
│   ├── update.json                 # 인앱 업데이터 매니페스트
│   ├── scripts/                    # shell 백엔드 (디스패처 + 분리된 엔진)
│   │   ├── common.sh               # 공유 백엔드 SSOT, helper + worker에서 소싱
│   │   ├── helper.sh               # WebUI 명령 디스패처 (verb -> JSON)
│   │   └── worker.sh               # 분리된 백업/복원 엔진 (UI를 닫아도 유지됨)
│   ├── META-INF/.../update-binary  # 표준 설치 프로그램 스텁 (Magisk/KernelSU/APatch)
│   ├── bin/<abi>/                  # ABI별 정적 바이너리 (tar, zstd, rclone, ...)
│   │   ├── arm64-v8a/  armeabi-v7a/  x86/  x86_64/
│   ├── etc/                        # notify.sh, curl-ca.sh, authorize-landing.html (OAuth), RECOVERY.md, vdbackup_helper.dex, companion.apk
│   └── webroot/                    # WebUI
│       ├── index.html              # layout (탭: Apps, Backups, Destinations, Settings)
│       ├── ns.js                   # WebUI namespace prime (가장 먼저 로드됨)
│       ├── boot.js                 # <head>의 anti-FOUC 테마/배율 prime
│       ├── shell.js                # 공유 shell: 테마, 인터페이스 배율, 강조색, 언어 레이블
│       ├── scripts.js              # 앱 로직 + root 브리지 (execCommand/helper)
│       ├── i18n.js                 # 번역 엔진 (I18N.t / apply / init / set)
│       ├── cs-dropdown.js          # 테마가 적용된 사용자 지정 드롭다운 (공유 컴포넌트)
│       ├── cs-dropdown.css         # 테마가 적용된 사용자 지정 드롭다운, 스타일
│       ├── vdlu.js                 # VDLiveUpdate WebUI 패널 (증분 자체 업데이트)
│       ├── vdlu.css                # VDLiveUpdate 패널 스타일
│       ├── vdlu-i18n/              # VDLiveUpdate 패널 번역, 언어별
│       ├── theme.css               # 공유 테마 tokens + 3가지 상태 (라이트 / 다크 / auto) + 배율
│       ├── fonts.css               # 자체 호스팅 Poppins + Roboto Mono @font-face
│       ├── styles.css              # VDBackup 전용 스타일 (팔레트 + theme.css의 body 기본값)
│       ├── config.json             # WebUI 매니페스트 (제목, 아이콘, 엄격한 CSP, 네트워크 없음)
│       ├── assets/                 # logo-icon.svg, logo-wordmark.svg
│       ├── fonts/                  # Poppins + Roboto Mono woff2
│       └── lang/                   # en.js (fallback) + en.json + 추가로 21개의 <code>.json
├── README.md + README.<code>.md    # 영어 + 표준 21개 언어
├── CHANGELOG.md                    # 영어만
├── CONTRIBUTING.md                 # 기여 방법
├── CODE_OF_CONDUCT.md              # 기여자 행동 강령
├── SECURITY.md                     # 보안 정책 + 신고 방법
├── LICENSE                         # GNU AGPL-3.0-or-later
├── docs/                           # 모든 공개 문서 (아래에 펼침)
├── tools/screenshots/              # 개발용 harness: WebUI를 렌더링 -> docs/screenshots (패키지에 포함되지 않음)
└── .github/
    ├── workflows/ci.yml            # 모든 push와 PR에서 빌드/정상성 검사
    ├── workflows/VD-Backup.yml     # 수동 릴리스 (workflow_dispatch)
    ├── workflows/refresh-release-notes.yml  # 릴리스 노트 재게시 (bot, 재빌드 없음)
    ├── scripts/version.sh          # 버전 범프 (v1.0 -> v1.01 ...) + update.json
    ├── scripts/build_bin.sh        # ABI별 정적 바이너리 빌드
    ├── scripts/release-notes-body.sh  # 릴리스 본문: changelog + @Priv8_VD 배너
    ├── ISSUE_TEMPLATE/             # 버그 / 기능 템플릿
    └── PULL_REQUEST_TEMPLATE.md
```

## 어디서 시작할까

- **WebUI/UX 또는 번역:** `module/webroot/` (그리고 `lang/`).
- **백업/복원 로직:** `module/scripts/helper.sh`와 `module/scripts/worker.sh`.
- **패키징/CI:** `.github/`.

## 문서 (docs/)

```
docs/                               # 모든 공개 문서
├── USER-GUIDE.md                   # 최종 사용자 가이드
├── ARCHITECTURE.md                 # VDBackup의 내부 동작 방식
├── FILE-STRUCTURE.md               # 이 파일
├── BINARIES.md                     # 번들된 바이너리: 출처, 버전, sha256
├── AI-AGENTS.md                    # repo에서 작업하는 AI 에이전트를 위한 노트
├── <code>/                         # 21개 번역 (ar cs de es fa fr hi id it ja ko nl pl pt ru sv th tr uk vi zh)
│   ├── USER-GUIDE.md  ARCHITECTURE.md  FILE-STRUCTURE.md  BINARIES.md  AI-AGENTS.md
│   ├── SECURITY.md  CODE_OF_CONDUCT.md  CONTRIBUTING.md
│   └── RECOVERY.md  bug_report.md  feature_request.md  PULL_REQUEST_TEMPLATE.md
└── screenshots/<code>/             # 생성된 WebUI 스크린샷, 언어별
```

<!-- doc-footer -->

---

> _이 문서는 Claude (Anthropic)로 생성되었으며 VD171이 유지 관리합니다. 수정 및 개선을 환영합니다. [CONTRIBUTING.md](CONTRIBUTING.md)를 참조하세요._
