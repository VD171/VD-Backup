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

> **Languages:** [English](../../module/etc/RECOVERY.md) · [العربية](../ar/RECOVERY.md) · [Čeština](../cs/RECOVERY.md) · [Deutsch](../de/RECOVERY.md) · [Español](../es/RECOVERY.md) · [فارسی](../fa/RECOVERY.md) · [Français](../fr/RECOVERY.md) · [हिन्दी](../hi/RECOVERY.md) · [Bahasa Indonesia](../id/RECOVERY.md) · [Italiano](../it/RECOVERY.md) · [日本語](../ja/RECOVERY.md) · 한국어 · [Nederlands](../nl/RECOVERY.md) · [Polski](../pl/RECOVERY.md) · [Português](../pt/RECOVERY.md) · [Русский](../ru/RECOVERY.md) · [Svenska](../sv/RECOVERY.md) · [ไทย](../th/RECOVERY.md) · [Türkçe](../tr/RECOVERY.md) · [Українська](../uk/RECOVERY.md) · [Tiếng Việt](../vi/RECOVERY.md) · [中文](../zh/RECOVERY.md)

---

# VDBackup: PC에서 백업 복구하기 (Windows / macOS / Linux)

VDBackup 백업은 **표준 형식**을 사용하므로, 이 모듈 없이 어디서나 열 수 있습니다.
백업 폴더에는 `manifest.json`, APK (`*.apk.zst`), 데이터 아카이브
(`<item>.tar.zst`, `.tar.gz`, `.tar.lz4` 또는 일반 `.tar`)가 들어 있으며, 선택적으로 끝에 `.age`가
붙어 암호화됩니다. 특수, 폴더, `/data/adb` 백업도 같은 종류의 폴더이며, 아카이브 이름은 담긴 내용에
따라 붙습니다.

**데이터가 암호화된 경우**, 메타데이터도 함께 암호화되므로 파일만 가진 사람에게는 아무것도
새어 나가지 않습니다. 이 경우 폴더에는 `manifest.full.age`(전체 manifest)와 두 개의 작은
`stub.*.age` 파일도 들어 있습니다. 이때 `manifest.json`은 민감하지 않은 작은 표시자일
뿐이며, 실제 세부 정보는 `manifest.full.age`에 있습니다. 이식 가능한 모든 것(데이터
아카이브와 `manifest.full.age`)은 **암호 문구**만으로 복호화됩니다. 1단계를 참조하세요.
`stub.dev.age` / `stub.pass.age` 파일은 모듈의 기기 내 목록 캐시일 뿐이므로, PC에서는
무시해도 됩니다.

## 필요할 수 있는 도구

- **zstd**: https://github.com/facebook/zstd/releases  (macOS: `brew install zstd`, Linux: `apt install zstd`)
- **age** (`.age` 파일에만 필요): https://github.com/FiloSottile/age/releases
- `tar`는 macOS, Linux, 최신 Windows 10/11에 내장되어 있습니다.
- `gzip`은 어디에나 내장되어 있습니다. `.tar.gz`에는 추가로 필요한 것이 없습니다.
- **lz4** (`.tar.lz4`에만 필요): https://github.com/lz4/lz4/releases
- **GNU tar** (차등 백업에만 필요, macOS: `brew install gnu-tar` 후 `gtar` 사용).
- **restic** (스냅샷 백업에만 필요): https://github.com/restic/restic/releases

## 1. 복호화 (파일이 `.age`로 끝나는 경우에만)

암호 문구 (이식 가능한 방법, 암호 문구만 있으면 어떤 PC에서든 동작):

```
age -d -o data.tar.zst  data.tar.zst.age      # age will prompt for the passphrase
```

각 `*.age` 파일(APK와 데이터 아카이브)에 대해 동일하게 하세요. 백업이 암호화된 경우,
전체 manifest를 읽으려면 같은 방식으로 `manifest.full.age`도 복호화하세요:

```
age -d -o manifest.json  manifest.full.age    # the full, readable manifest
```

## 2. 압축 해제 + 추출

`.tar.zst`:

```
zstd -d data.tar.zst            # -> data.tar
tar  -xf data.tar               # extracts the files
```

`.tar.gz`:

```
tar -xzf data.tar.gz
```

`.tar.lz4`:

```
lz4 -d data.tar.lz4 data.tar
tar -xf data.tar
```

`.tar` (압축 끔):

```
tar -xf data.tar
```

APK는 그저 zstd로 압축된 APK (ZIP) 파일입니다:

```
zstd -d base.apk.zst            # -> base.apk  (a normal installable APK)
```

## 3. 차등 백업

차등 백업(Differential)에는 그 기반이 된 Full 백업 이후 변경된 것만 들어 있습니다. Full을 먼저 추출한
다음, 같은 폴더에서 GNU tar로 그 위에 차등 백업을 추출하세요. 아래 옵션을 쓰면 tar가 삭제도 반영합니다:

```
tar --listed-incremental=/dev/null -xf full/data.tar
tar --listed-incremental=/dev/null -xf differential/data.tar
```

## 4. 폴더가 아닌 백업

- **Telegram:** 각 백업은 `.vdb.tar` 파일 하나입니다. `tar -xf`로 추출하면 위에서 설명한 폴더가
  나옵니다.
- **스냅샷(restic):** 저장소에 무엇이 있는지 나열한 다음, id로 하나를 복원하세요:

```
restic -r <repository> snapshots --tag vdbackup
restic -r <repository> restore <id> --target restored
```

- **미러:** 그대로 복사된 일반 파일입니다. APK만 압축되어 있습니다(`*.apk.zst`).
- **설정 내보내기:** `vdbackup-config-<date>.tar.zst.age`이며, 1단계와 2단계로 엽니다. 저장된 자격
  증명이 들어 있으므로 비밀번호처럼 다루세요.
## 참고

- 추출된 파일은 상대 경로를 유지합니다. SELinux 컨텍스트, uid/gid, modes는
  tar 안에 있습니다 (그리고 Android에서 복원할 때만 제대로 재적용됩니다).
- `manifest.json`은 각 파일이 정확히 무엇인지, 앱 버전, 원래 소유자/컨텍스트를
  설명합니다. 그것이 진실의 원천입니다. 암호화된 백업의 경우 전체 manifest는
  `manifest.full.age`입니다(1단계처럼 복호화하세요). 평문 `manifest.json`은 작은
  표시자일 뿐이며 민감한 데이터를 담고 있지 않습니다.
- 여기 있는 어떤 것도 특정 장치에 묶여 있지 않습니다: 동일한 암호 문구가
  어떤 기계에서든 작동합니다.

<!-- doc-footer -->

---

> _이 문서는 Claude (Anthropic)로 생성되었으며 VD171이 유지 관리합니다. 수정 및 개선을 환영합니다. [CONTRIBUTING.md](CONTRIBUTING.md)를 참조하세요._
