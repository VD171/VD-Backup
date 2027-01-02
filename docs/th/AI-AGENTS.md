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

> **Languages:** [English](../AI-AGENTS.md) · [العربية](../ar/AI-AGENTS.md) · [Čeština](../cs/AI-AGENTS.md) · [Deutsch](../de/AI-AGENTS.md) · [Español](../es/AI-AGENTS.md) · [فارسی](../fa/AI-AGENTS.md) · [Français](../fr/AI-AGENTS.md) · [हिन्दी](../hi/AI-AGENTS.md) · [Bahasa Indonesia](../id/AI-AGENTS.md) · [Italiano](../it/AI-AGENTS.md) · [日本語](../ja/AI-AGENTS.md) · [한국어](../ko/AI-AGENTS.md) · [Nederlands](../nl/AI-AGENTS.md) · [Polski](../pl/AI-AGENTS.md) · [Português](../pt/AI-AGENTS.md) · [Русский](../ru/AI-AGENTS.md) · [Svenska](../sv/AI-AGENTS.md) · ไทย · [Türkçe](../tr/AI-AGENTS.md) · [Українська](../uk/AI-AGENTS.md) · [Tiếng Việt](../vi/AI-AGENTS.md) · [中文](../zh/AI-AGENTS.md)

---

# การควบคุม VDBackup จาก AI agent

VDBackup ถูกสร้างขึ้นเพื่อให้ผู้ช่วย AI หรือ agent สามารถจัดการเนื้อหาและการกระทำ **ทุกอย่าง**
ของโมดูลได้แบบ headless เช่นเดียวกับที่คนทำผ่าน WebUI WebUI เป็นเพียงไคลเอนต์หนึ่งของ JSON API
ขนาดเล็ก agent ของคุณก็เป็นอีกไคลเอนต์หนึ่ง จงใช้ API อย่าขูด (scrape) WebUI

## สัญญา (contract)

ทุกอย่างผ่านจุดเข้าเดียว รันเป็น root บนอุปกรณ์:

```
sh /data/adb/modules/vdbackup/scripts/helper.sh <verb> <base64(JSON-args)>
```

- อาร์กิวเมนต์เป็นอ็อบเจกต์ JSON เดียว **เข้ารหัสแบบ base64** ส่งเป็น argv token เดียว
- คำสั่งจะพิมพ์ **อ็อบเจกต์ JSON หนึ่งตัว** ออกทาง stdout: `{"ok":true,...}` หรือ
  `{"ok":false,"code":"ERR_...","message":"..."}` จง parse ค่านั้น อย่าขูดข้อความเด็ดขาด
- การทำงานที่ใช้เวลานาน (`backup`, `restore`, `import` และ verb อื่นทุกตัวที่ตารางด้านล่างแสดงว่ากู้คืน `{ok,opid}`)
  จะตอบ `{"ok":true,"opid":"..."}` ทันทีและรันแบบ **แยกออก (detached)** (ยังทำงานต่อแม้ผู้เรียก/WebUI จะหายไป)
  จง poll ความคืบหน้าของมัน งานยังไม่เสร็จเมื่อการเรียกกู้คืน
- `progress` และ `cancel` รับ **base64 ของสตริง opid ดิบ** ไม่ใช่อ็อบเจกต์ JSON
- การกู้คืนที่เสร็จสิ้นอาจมี `warn` ที่ไม่ร้ายแรงมาพร้อมกับ `ok:true`: `WARN_KEYSTORE_SECRETS` (มีคีย์ KeyStore หรือบัญชีบางรายการของแอปที่นำกลับมาไม่ได้ ผู้ใช้อาจต้องลงชื่อเข้าใช้อีกครั้ง) หรือ `WARN_KEYSTORE_BACKEND_CHANGED` (แบ็กเอนด์ KeyStore/KeyMint เปลี่ยนไปตั้งแต่ตอนสำรองข้อมูล ความลับเหล่านั้นจึงสูญหายอย่างแน่นอน) แสดงมันออกมา อย่าถือว่าเป็นความล้มเหลว `WARN_ACCESS_NOT_RESTORED` หมายความว่าแอปกลับมาแล้ว แต่ Android ปฏิเสธการคืนสิทธิ์เข้าถึงการแจ้งเตือนหรือการช่วยเหลือพิเศษ ผู้ใช้จึงต้องเปิดเองอีกครั้ง
- ทุกการทำงานจบลงด้วยผลลัพธ์ งานที่ถูกยกเลิกจะจบด้วย `done:true`, `ok:false` และ `ERR_CANCELLED`
  ส่วนงานที่ worker ตายไป (เช่น ถูกระบบ kill) จะจบด้วย `ERR_WORKER_DIED`

ตัวช่วยเล็ก ๆ สำหรับ shell ของคุณ:

```sh
b64() { printf '%s' "$1" | base64 -w0; }
H=/data/adb/modules/vdbackup/scripts/helper.sh
sh "$H" backup "$(b64 '{"package":"com.example.app","mode":"full"}')"
```

หากต้องการควบคุมจากเครื่องเวิร์กสเตชัน ให้รันคำสั่งนั้นผ่านช่องทาง root ปกติของคุณไปยังอุปกรณ์
(adb shell เป็น root หรือการตั้งค่า SSH-to-root) โมดูลมาพร้อมไบนารีที่ฝังมาให้แล้ว ดังนั้น
เมื่อติดตั้งแล้วจะ **ไม่ต้องใช้อินเทอร์เน็ต** สำหรับการ backup/restore ในเครื่อง มีเพียงปลายทาง
คลาวด์ (`rclone`/`restic`/ssh) เท่านั้นที่คุยกับเครือข่าย

## คำสั่ง (verbs)

| Verb | Args (JSON) | Returns |
|------|-------------|---------|
| `ping` | `{}` | `{ok,version,abi,crypto_ok}` (`crypto_ok` = มีเครื่องมือที่การเข้ารหัสด้วย passphrase ต้องใช้อยู่ครบ) |
| `overview` | `{user?}` | `{ok:true,apps,instances,path_backups,jobs,backups_size,free,total}` จำนวน (ขนาดเป็น bytes): แอปที่มี backup, จำนวน backup instance ทั้งหมด, path backup แบบเดี่ยว, งานที่ตั้งเวลา, ขนาด backup รวม และพื้นที่ว่าง/ทั้งหมดของระบบไฟล์ backup ไม่ detached กู้คืนทันที ใช้โดยภาพรวมหน้าแรกของ WebUI |
| `config-get` | `{}` | อ็อบเจกต์ config แบบดิบ ไม่มี `ok` ห่อไว้ (`{}` เมื่อยังไม่มีการจัดเก็บ) |
| `config-set` | อ็อบเจกต์ config หรือเฉพาะคีย์ที่ต้องการเปลี่ยน | `{ok,saved}` ผสานเข้ากับ config ที่จัดเก็บไว้ คีย์ที่คุณไม่ได้ส่งมาจึงยังคงอยู่ ส่วนรายการ (list) และ map รายแอป `app_items`, `app_tags` และ `app_note` จะถูกแทนที่ทั้งก้อน จึงต้องส่งมาให้ครบ: รายการใดที่คุณละไว้จะถูกลบออก |
| `keygen` | `{}` | `{ok,created,public}` หรือ `{ok,exists,public}` สร้างคู่กุญแจ `age` ของอุปกรณ์ ซึ่งใช้ผนึกเฉพาะรายการแสดงผลบนอุปกรณ์ของ backup ที่เข้ารหัสเท่านั้น ตัว backup เองเข้ารหัสด้วย passphrase และคู่กุญแจนี้จะถูกสร้างขึ้นเองเมื่อต้องใช้ครั้งแรก |
| `list-apps` | `{user?}` | `{ok,source,apps:[{package,label,system,versionCode}]}` เมื่อใช้ตัวช่วย framework ไม่ได้ (`source:"shell"`) แต่ละรายการจะมีเพียง `{package,base}` |
| `installed-packages` | `{}` | `{ok,packages}` ชื่อแพ็กเกจที่ติดตั้งไว้สำหรับผู้ใช้ Android คนใดก็ได้ ในการเรียกครั้งเดียวที่รวดเร็ว หากอ่านรายการใดไม่ได้ การเรียกทั้งหมดจะล้มเหลว |
| `icon` | `{package,user?,vc?}` | `{ok,package,icon}` (base64 PNG, แคชต่อ package+`vc`) |
| `backup` | ดูด้านล่าง | `{ok,opid}` (detached) |
| `restore` | ดูด้านล่าง | `{ok,opid}` (detached) |
| `import` | `{from,ref,password,salt,user}` | `{ok,opid}` (detached) |
| `import-scan` | `{from,path}` | `{ok,from,backups:[...]}` |
| `progress` | base64(opid) | ไฟล์ `progress-<opid>.json` แบบสด |
| `cancel` | base64(opid) | `{ok,cancelled}` |
| `list-ops` | `{}` | `{ok,ops:[...]}` (เชื่อมต่อใหม่หลังรีคอนเนกต์) |
| `icons` | `{user?,items:[{package,vc}]}` | `{ok,icons:{<package>:<b64>}}` คือ `icon` แบบกลุ่ม package ที่ไม่มีไอคอนจะไม่อยู่ในผลลัพธ์ |
| `list-backups` | `{package?,user?}` | `{ok,backups:[{ref,package,label,versionName,versionCode,created_at,mode,note,tags,pinned,encrypted,locked,items}]}` (`encrypted` = เมทาดาทาถูกผนึก, `locked` = เข้ารหัสและอุปกรณ์นี้อ่านแม้แต่ stub การแสดงรายการไม่ได้ เช่น backup จากอีกอุปกรณ์ ซึ่งยังกู้คืนได้ด้วย passphrase) รายการแบบ Mirror จะมี `dest` ด้วย ส่วน `keystore_secrets` และ `keystore_backend` บอกว่าแอปเก็บความลับของ KeyStore ไว้หรือไม่ และอยู่บนแบ็กเอนด์ใด |
| `backup-index` | `{user?}` | `{ok,index:{<package>:<versionCode>}}` แผนที่ versionCode ใหม่สุดต่อ package แบบเร็ว สำหรับป้ายและตัวกรองของแท็บแอป โดยไม่ต้องเสียต้นทุนของ `list-backups` ฉบับเต็ม mirror (ไม่มี versionCode ในชื่อไดเรกทอรี) จะแมปเป็น `0` ซึ่ง UI ถือว่าสำรองไว้แล้ว ไม่เคยถือว่าเป็นเวอร์ชันล้าสมัย |
| `note-set` | `{ref,note?,tags?}` | `{ok}` ตั้งหรือล้างชื่อที่กำหนดเองของการสำรองข้อมูล (`note`) และ `tags` อิสระ จัดเก็บในไฟล์ประกอบที่เดินทางไปพร้อมกับการสำรองข้อมูล ค้นหาได้จาก `list-backups` โดย `ref` ต้องอยู่ใน store ภายในหรือปลายทางในเครื่องที่ตั้งค่าไว้ |
| `pin-set` | `{ref,pinned}` | `{ok,pinned}` ปักหมุดหรือยกเลิกปักหมุด backup เพื่อให้การเก็บรักษา (`prune`) ไม่ลบมันทิ้ง เป็นเครื่องหมาย `.pinned` ในไดเรกทอรีของ backup ที่เดินทางไปกับมันเมื่อส่งออก/นำเข้า ใช้กฎของ `ref` แบบเดียวกับ `note-set` |
| `list-users` | `{}` | `{ok,users:[{id,name}]}` ผู้ใช้ Android ของอุปกรณ์ (หลายผู้ใช้). |
| `list-dirs` | `{path, files?}` | `{ok,path,parent,dirs:[...],files?:[...]}` ไดเรกทอรีย่อยของพาธ (ตัวเลือกไฟล์/โฟลเดอร์), ส่ง `files:true` เพื่อแสดงรายการไฟล์ด้วย สำหรับอินพุตที่เลือกไฟล์. |
| `make-dir` | `{path, name}` | `{ok,path}` สร้างโฟลเดอร์ย่อยในพาธที่จัดเก็บ (การกระทำ "โฟลเดอร์ใหม่" ของตัวเลือก), จำกัดอยู่ในที่จัดเก็บ ปฏิเสธชื่อที่มีเครื่องหมายทับ. |
| `path-list` | `{user?}` | `{ok,backups:[{ref,source,created_at,encryption,compression,encrypted,locked}]}` การสำรองโฟลเดอร์/ไฟล์แบบเดี่ยว |
| `provenance` | `{}` | รายการตรวจสอบไบนารีที่มากับแอป (`PROVENANCE.json`). |
| `backup-info` | `{ref,password?}` | `{ok,...}` รายละเอียดครบของ backup หนึ่งชุด (เวอร์ชัน, แหล่งติดตั้ง, สถานะ, วันที่, mode, ขนาด, items, จำนวนสิทธิ์, อุปกรณ์, `keystore_secrets`, `keystore_backend`) สำหรับ backup ที่เข้ารหัส มันกู้คืน `encrypted:true`, `unlocked:false` และเฉพาะฟิลด์ระดับ stub เท่านั้น ส่ง passphrase เป็น `password` เพื่ออ่านรายละเอียดที่ผนึกไว้โดยไม่ต้องกู้คืน (`unlocked:true` หรือ `ERR_CRYPTO_PASS` เมื่อ passphrase ผิด) `keystore_secrets` = แอปเก็บความลับไว้หลังคีย์ Android KeyStore ที่ไม่มีการสำรองข้อมูลใดนำพาไปได้, `keystore_backend` = ลายเซ็นของแบ็กเอนด์ KeyStore/KeyMint ณ เวลาที่สำรองข้อมูล |
| `keystore-info` | `{}` | `{ok,backend}` ลายเซ็นของแบ็กเอนด์ KeyStore/KeyMint ที่ใช้งานอยู่ (เช่น `teesim:77+trickystore` หรือ `stock`) การเปลี่ยนแบ็กเอนด์ทำให้คีย์ทุกดอกที่สร้างภายใต้ตัวเก่าใช้ไม่ได้ แอปที่มีความลับอิง KeyStore (การลงชื่อเข้าใช้) จึงถูกออกจากระบบ ใช้สิ่งนี้เพื่อแสดงให้ผู้ใช้เห็นว่าความลับเหล่านั้นขึ้นอยู่กับอะไร |
| `backup-icon` | `{ref}` | `{ok,icon}` base64 PNG จาก manifest (ใช้ได้แม้แอปถูกถอนการติดตั้ง) |
| `backup-icons` | `{refs:[...]}` | `{ok,icons:{<ref>:<b64 or "">}}` `backup-icon` แบบชุด `""` = ไม่มีไอคอน ref ที่ไม่รู้จักจะถูกละไว้ |
| `delete-backup` | `{ref,force?}` | `{ok,deleted}` (ref ต้องอยู่ใต้ไดเรกทอรี backups) ปฏิเสธด้วย `ERR_BASE_IN_USE` หากมีข้อมูลสำรองแบบดิฟเฟอเรนเชียลที่อ้างอิงอยู่ ส่วน `force:true` จะลบอยู่ดี |
| `prune` | `{package,user?,keep}` | `{ok,pruned:[...]}` เก็บ N ล่าสุดของ package ทำงานกับ store ภายในเท่านั้น: backup ที่เก็บไว้บนปลายทางอื่นในเครื่องหรือบน remote จะไม่ถูกตัดออกเลย backup ที่ปักหมุดไว้ และ Full ที่ Differential ยังต้องใช้ จะถูกเก็บไว้เสมอ |
| `integrity-sweep` | `{user?}` | `{ok,opid}` (detached) ตรวจซ้ำ backup แอปแบบ Full และ Differential ทุกชุดที่เก็บไว้ รวมถึง backup แบบพิเศษ แบบโฟลเดอร์ ของ /data/adb และของวอลต์ KeyStore ทั้งใน store ภายในและในปลายทางในเครื่อง backup แบบ plaintext จะถูก re-hash ทุก archive เทียบกับ checksum ที่บันทึกไว้ตอนเขียน ส่วน APK ซึ่งไม่มี checksum บันทึกไว้ จะถูกทดสอบหาความเสียหาย แบบที่เข้ารหัส (ไม่มี passphrase) จะถูกตรวจหาไฟล์ว่างเปล่า และตรวจหา archive ข้อมูลที่หายไปหากอุปกรณ์นี้เป็นผู้สร้าง ไม่ครอบคลุม Mirror อ่านอย่างเดียว เสร็จด้วย ok เสมอ ผลสรุปอยู่ใน `sweep_result.json` อ่านด้วย `sweep-result` |
| `sweep-result` | `{}` | `{ok,result}` ผลสรุปของ integrity sweep ครั้งล่าสุด (`{checked,ok,failed:[{package,backup,problem}]}`) หรือ `result:null` ถ้ายังไม่เคยรัน |
| `log-read` | `{limit?}` | `{ok,entries:[...]}` audit log, ใหม่สุดก่อน |
| `log-export` | `{user?}` | `{ok:true,path}` (path สัมบูรณ์ของไฟล์ `.txt` ที่เขียนไว้ใต้ไดเรกทอรี backup) หรือ `{ok:false,code:"ERR_LOG_EXPORT"}` เขียนส่วนหัว build/อุปกรณ์, รายการกิจกรรม 200 รายการล่าสุด และ log กับ snapshot ความคืบหน้าของการทำงานล่าสุด ลงในไฟล์ข้อความเดียวที่ผู้ใช้มองเห็นได้สำหรับแนบรายงานบั๊ก ชื่อแอป ปลายทาง และพาธจะถูกปกปิด ไม่ detached กู้คืนทันที |
| `log-clear` | `{}` | `{ok,cleared}` ล้าง activity log (`audit.jsonl`) โดยคงรอยประทับเดียวที่บันทึกการล้างและเวลาที่ล้าง เพื่อให้การล้างนั้นตรวจสอบย้อนได้เองด้วย |
| `special-categories` | `{user?}` | `{ok,categories:[{id,available}]}` (messages/rcs/contacts/wifi/bluetooth/calendar/wallpaper/dns/system_settings โดยตัวสุดท้ายมีเครื่องหมาย `opt_in` ด้วย) |
| `special-backup` | `{categories,compression?,encrypt_data?,password?,portable?,system_settings?,dest?,user?}` | `{ok,opid}` การสำรองระดับทั้งระบบ (detached) `dest` เป็นปลายทางในเครื่องได้ เช่น การ์ด SD ปลายทางคลาวด์จะถูกปฏิเสธด้วย `ERR_DEST_INCOMPAT` และวอลุ่มแบบถอดได้ที่ไม่ได้เมานต์จะถูกปฏิเสธด้วย `ERR_DEST_AUTH` หมวด `system_settings` ต้องส่ง `system_settings:true` ด้วย ดูด้านล่าง |
| `special-restore` | `{ref,confirm:true,categories?,password?,system_settings?,user?}` | `{ok,opid}` (ต้องรีบูต, `confirm` เป็นตัวกั้น) กู้คืนไปยังผู้ใช้ที่ backup นั้นสร้างไว้ให้ ใช้ `user` เฉพาะเมื่อ backup ไม่ได้บันทึกผู้ใช้ไว้ |
| `special-list` | `{user?,dest?}` | `{ok,backups:[{ref,created_at,categories,encrypted,locked}]}` ของ store ภายใน หรือของปลายทางในเครื่องที่ระบุใน `dest` |
| `special-import` | `{ref,categories?,password?,user?}` | `{ok,opid}` (detached) การ MERGE ข้ามอุปกรณ์ของ sidecar `sms`/`calls`/`calendar` จาก backup แบบพิเศษ (ภายในหรือบนปลายทางในเครื่อง) เข้าสู่ provider ที่ใช้งานอยู่ ผ่าน `content insert` เป็นแบบเพิ่มเข้าจึงอาจสร้างแถวซ้ำ แถวที่ข้อความมีการขึ้นบรรทัดใหม่ หรือที่ provider ปฏิเสธ จะถูกข้ามและนับไว้ `contacts` นำเข้าเฉพาะบันทึกการโทร ส่วนรายชื่อติดต่อและ `rcs` ไม่รองรับและถูกรายงานเช่นนั้น ผลสรุปต่อหมวดอยู่ใน `import_result.json` อ่านด้วย `import-result` |
| `import-result` | `{}` | `{ok,result}` ผลสรุปของ special-import ข้ามอุปกรณ์ครั้งล่าสุด (`{imported:[{category,status,count,skipped}]}` โดย `status` คือ `imported`, `locked`, `unsupported` หรือ `no_calendar`) หรือ `result:null` ถ้ายังไม่เคยรัน |
| `path-backup` | `{path,compression?,encrypt_data?,password?,dest?,user?}` | `{ok,opid}` สำรองพาธสัมบูรณ์ใด ๆ เป็น `tar.zst`+`manifest.json` ใต้ `.paths/` (detached) จะถูกเข้ารหัสเมื่อ `encrypt_data` เป็น true หรือเมื่อส่ง `password` มา |
| `path-restore` | `{ref,confirm:true,password?}` | `{ok,opid}` กู้คืนการสำรองพาธไปยังตำแหน่งเดิมของมัน (`confirm` เป็นตัวกั้น, detached) |
| `adb-list` | `{path?}` | `{ok,path,entries:[{name,type,size,has_children}]}` หนึ่งระดับแบบ lazy ของต้นไม้ /data/adb (ค่าเริ่มต้น `/data/adb`) สำหรับตัวเลือก |
| `adb-du` | `{path}` | `{ok,path,size}` ขนาดไบต์แบบเวียนเกิดของซับทรี /data/adb หนึ่งอัน ตามคำขอ |
| `adb-backup` | `{paths?,exclude?,compression?,encrypt_data?,password?,dest?}` | `{ok,opid}` สำรอง /data/adb ทั้งหมด (ละ `paths`) หรือเฉพาะซับพาธที่เลือก ด้วยความเที่ยงตรง SELinux/เจ้าของต่อไฟล์ ใต้ `.adb/` (detached) |
| `adb-restore` | `{ref,paths?,confirm:true,password?}` | `{ok,opid}` กู้คืนการสำรอง /data/adb ทับต้นไม้ที่ใช้งานอยู่ (ทั้งหมดหรือซับพาธที่เลือก) โดยคงบริบทของแต่ละไฟล์ (ไม่เคยใช้ chcon แบบเหมารวม), `confirm` เป็นตัวกั้น (detached) |
| `adb-backups` | `{}` | `{ok,backups:[{ref,created_at,mode,paths,encryption,encrypted,locked}]}` การสำรองระบบไฟล์ /data/adb |
| `adb-index` | `{ref,password?}` | `{ok,lines:[...]}` รายการไฟล์แบบละเอียดที่เก็บไว้ของการสำรอง สำหรับตัวเลือกต้นไม้กู้คืน backup ที่เข้ารหัสจะผนึกรายการนี้ด้วย จึงต้องใช้ `password` |
| `keystore-backup` | `{password}` | `{ok,opid}` สแนปช็อตของ KeyStore ของอุปกรณ์ (`/data/misc/keystore`) + คริปโตของแบ็กเอนด์ KeyMint ที่ใช้งานอยู่ เป็นหนึ่งหน่วย เข้ารหัสด้วยวลีรหัสผ่านเสมอ (วัสดุคีย์ดิบ) ใต้ `.keystore/` (detached) วัสดุกู้คืนอุปกรณ์เพื่อให้การลงชื่อเข้าใช้แอปที่ผูกกับ KeyStore รอดจากการล้างเครื่องได้ |
| `keystore-restore` | `{ref,confirm:true,password}` | `{ok,opid}` กู้คืนวอลต์ ปฏิเสธด้วย `ERR_KS_BACKEND_MISMATCH` ถ้าแบ็กเอนด์เปลี่ยนไป (คีย์จะถอดรหัสไม่ได้), ถ่ายสแนปช็อต keystore ปัจจุบันไว้สำหรับย้อนกลับ และใช้การสลับในการรีบูตครั้งถัดไป (post-fs-data, ก่อนที่ keystore2 จะเปิดฐานข้อมูล) จบด้วย `WARN_KS_REBOOT` หากการล็อกหน้าจอหรือการติดตั้งต่างออกไป จะนำกลับมาเฉพาะคีย์ของแอปที่ติดตั้งอยู่ ทันทีขณะระบบทำงาน แล้วจบด้วย `WARN_KS_APPS` หรือ `ERR_KS_OTHER_LOCK` เมื่อวอลต์ระบุแอปไม่ได้ `confirm` เป็นตัวกั้น (detached) |
| `keystore-backups` | `{}` | `{ok,backend,backups:[{ref,created_at,keystore_backend,sha256}]}` การสำรองวอลต์ภายในเครื่อง + แบ็กเอนด์ที่กำลังรันอยู่ตอนนี้ |
| `keystore-safeguard` | `{}` | `{ok,saved\|skipped}` สร้างสแนปช็อตที่รู้ว่าดีแบบเชิงรุก ภายในเครื่อง เฉพาะ root เก็บล่าสุด N ชุด ของ keystore (+ คริปโตของแบ็กเอนด์) ขจัดซ้ำด้วย sha รันตอนบูตโดย `service.sh`, เลือกไม่ใช้ผ่านคอนฟิก `keystore_safeguard=false`, ความลึกผ่าน `keystore_safeguard_keep` (ค่าเริ่มต้น 3) |
| `keystore-safeguards` | `{}` | `{ok,backend,safeguards:[{ref,ts,backend,size}]}` สแนปช็อตป้องกันเชิงรุก (ใหม่สุดก่อน) |
| `keystore-safeguard-restore` | `{ref,confirm:true}` | `{ok,opid}` กู้คืนสแนปช็อตป้องกัน (ตัวกั้นแบ็กเอนด์ + ย้อนกลับ + ใช้ตอนรีบูต แบบเดียวกับ `keystore-restore`) จบด้วย `WARN_KS_REBOOT` (detached) |
| `keystore-app-check` | `{package,user?}` | `{ok,keystore}` การตรวจสอบล่วงหน้าแบบอ่านอย่างเดียว: ว่าแอปที่ติดตั้งไว้เก็บความลับอิง KeyStore หรือไม่ (ตัวบ่งชี้ `shared_prefs` หรือคีย์ `keystore2` สำหรับ uid ของมัน) เพื่อให้ไดอะล็อกสำรองเตือนได้ก่อนการสำรอง ไม่ใช่เฉพาะในรายละเอียดของการสำรองหลังจากนั้น |
| `sysmount-status` | `{}` | `{ok,nomount,nm,ksu,live_capable,metamodule}` (`metamodule` = เมตาโมดูลสำหรับเมานต์ที่ใช้งานอยู่ ว่างเปล่าเมื่อไม่พบ) |
| `sysmount-add` / `sysmount-del` / `sysmount-list` | `{package,priv?,force?}` | เมานต์แอปที่ติดตั้งให้เป็นแอประบบ (โมดูลย่อยแบบ systemless มีผลทันทีผ่าน NoMount มิฉะนั้นเมื่อบูตครั้งถัดไป) `priv:true` เสิร์ฟมันจาก `/system/priv-app` และเขียนรายการอนุญาต privapp-permissions ของมันโดยอัตโนมัติ `sysmount-add` กู้คืน `{ok,package,location,live,reboot_needed,install_source,install_source_opid,privapp_perms,hide_hint}` และล้างแหล่งติดตั้งที่บันทึกไว้ของแอปด้วย กู้คืน `ERR_SYSMOUNT_BUSY` ขณะที่การเปลี่ยนแปลงการเมานต์อื่นกำลังทำงานอยู่ และ `ERR_ALREADY_MOUNTED` (พร้อม `by` และ `sub`) เมื่อแพ็กเกจถูกเมานต์อยู่แล้วในคอนเทนเนอร์ที่ใช้ร่วมกัน ส่ง `force:true` เพื่อแทนที่มัน `sysmount-del` นำการเมานต์ออกหนึ่งรายการ และเมื่อเป็นรายการสุดท้าย จะทำลายคอนเทนเนอร์การเมานต์ที่ว่างเปล่าทิ้งด้วย (`container_removed:true`) (`sysmount-list`: `{ok,mounts:[{package,sub}]}`) |
| `sysmount-verify` | `{package?}` | `{ok,verifies:[{package,sub,ctx_ok,mounted_system,reboot_pending,healthy}]}` สุขภาพของการเมานต์แต่ละรายการ (ทั้งหมด หรือรายการเดียว): `ctx_ok` คือป้าย SELinux `system_file` ที่ PMS ต้องการ, `mounted_system` คือว่า PMS เสิร์ฟมันจาก `/system` แล้วหรือไม่, `reboot_pending` คือกำลังรอการรีบูต แหล่งติดตั้ง (ตัวบ่งชี้) ตรวจสอบโดย `install-source-status` |
| `sysmount-gc` | `{}` | `{ok,container_removed}` ซ่อมแซมตัวเอง: ลบคอนเทนเนอร์การเมานต์หากไม่มีการเมานต์เหลืออยู่ (เช่น ผู้ใช้ลบแอปที่เมานต์ไว้ด้วยมือ) ทำงานตอนบูตและเรียกจาก UI ได้ |
| `hma-status` | `{packages:[...]}` | `{ok,hma_installed,config,results:[{package,hidden}]}` อ่านอย่างเดียว: แพ็กเกจที่ให้มาถูกตั้งค่าให้ซ่อนใน HMA-OSS หรือไม่? แพ็กเกจจะเป็น `hidden` หากอยู่ใน `appList` ของเทมเพลตบัญชีดำ หรือ `extraAppList` ต่อเป้าหมายใด ๆ ของการตั้งค่าสด ไม่เคยเปลี่ยน HMA-OSS (การซ่อนยังคงเป็นงานของผู้ใช้), ใช้เพื่อยืนยันและเตือน ไม่ใช่เพื่อลงมือทำ |
| `sysmount-migrate` | `{}` | `{ok,migrated}` ครั้งเดียว, idempotent: ย้ายการเมานต์จากโมดูลต่อเครื่องมือแบบเดิมไปยังโมดูลฟลีตที่ใช้ร่วมกัน `vdsysmount` (ทั้งสองโมดูล VD เมานต์ที่นี่) การเปลี่ยนผ่าน NoMount มีผลทันที ส่วนเมตาโมดูลแบบโอเวอร์เลย์มีผลในการรีบูตครั้งถัดไป (โมดูลเก่าถูกทำเครื่องหมายให้ลบ) ทำงานตอนบูต |
| `sysmount-apk` | `{apk,splits?,priv?,package?,force?}` | เมานต์ไฟล์ APK ที่ไซด์โหลดโดยตรงเป็นแอประบบโดยไม่ต้องติดตั้งก่อน (`splits` คืออาร์เรย์ของพาธ split-APK ที่เมานต์ควบคู่กับฐาน, `force:true` แทนที่การเมานต์ที่มีอยู่ มิฉะนั้นจะกู้คืน `ERR_ALREADY_MOUNTED` พร้อม `by` และ `sub`) (ไม่มี pm-install, ไม่มีรายการใน /data), การเมานต์ใหม่ไม่บันทึกแหล่งติดตั้ง จึงดูเหมือนติดตั้งมาในเครื่อง, `priv:true` เสิร์ฟมันจาก `/system/priv-app` แต่ไม่สร้างรายการอนุญาต privapp-permissions โดยอัตโนมัติ (แพ็กเกจไม่ได้ถูกติดตั้งก่อน), โฟลเดอร์การเมานต์ตั้งชื่อตาม `package` เมื่อให้มา มิฉะนั้นตามชื่อฐานของ APK กู้คืน `{ok,folder,location,live,reboot_needed,privapp_autogen,hide_hint}`, `hide_hint` ขอให้ UI แนะนำให้ซ่อนแอประบบใหม่ด้วย HMA-OSS และพาธการเมานต์ของมันด้วย SUSFS |
| `install-source-status` | `{package}` | `{ok,installer,initiating,originating,package_source,system,system_mounted,is_tell}` แหล่งติดตั้งสดของแอปและว่ามันเป็นตัวบ่งชี้ (tell) หรือไม่ (แอประบบที่ยังคงมีตัวติดตั้งจากสโตร์ติดอยู่), อ่านอย่างเดียว เหมือนกันสำหรับทุกผู้ใช้ |
| `install-source` | `{package,mode:"clear"\|"store",installer?}` | `{ok,opid}` ตั้งค่าหรือล้างแหล่งติดตั้งที่บันทึกไว้ของแอปที่ติดตั้งไว้ (detached). `clear` ทำให้มันดูเหมือนแอประบบ, `store` ตั้งตัวติดตั้งและ package ตัวเริ่มต้นเป็น Play Store ฐานข้อมูล package ของระบบจะถูกสำรองไว้ก่อน และมีผลหลังรีบูต |
| `verifier-health` | `{}` | `{ok,package_verifier_enable,user_consent,adb_installs,is_tell}` รายงานอย่างเดียวของการตั้งค่า verifier ตอนติดตั้ง `is_tell` เป็นจริงเมื่อปุ่มเก่า `package_verifier_enable` มีอยู่และไม่ใช่ `1` (ตัวบ่งชี้ความซื่อตรงที่ build เก่าอาจทิ้งไว้) ล้างให้กลับสู่สถานะไม่มีแบบ stock ได้ |
| `verifier-clean` | `{}` | `{ok,cleaned}` ผู้ใช้สั่งเท่านั้น (ไม่เคยอัตโนมัติ): ลบการตั้งค่าเก่าที่ตกค้าง `package_verifier_enable` เพื่อให้กลับสู่สถานะไม่มีแบบ stock ปุ่มสมัยใหม่ถูกปล่อยไว้ไม่แตะต้อง |
| `companion-status` / `companion-install` | `{}` | สถานะของแอปคู่หู Google Drive `{ok,installed,bundled,versionCode}` / การติดตั้งเมื่อต้องการ `{ok,installed,hma}` |
| `telegram-check` | `{}` | `{ok,is_auth}` สถานะเซสชัน Telegram พร้อมบัญชีและช่องเมื่อเข้าสู่ระบบแล้ว `is_auth:true` หมายถึงเข้าสู่ระบบแล้ว ส่วน `ok:true` เพียงอย่างเดียวไม่ได้หมายความเช่นนั้น |
| `telegram-send-code` / `telegram-sign-in` | `{phone}` / `{phone,code,password?}` | การเข้าสู่ระบบ Telegram, `sign-in` กู้คืน `2FA_REQUIRED` หากบัญชีมี 2FA และไม่มี `password` |
| `telegram-logout` | `{}` | `{ok,loggedout}` ปิดเซสชัน Telegram |
| `telegram-list` | `{}` | `{ok,backups:[{message_id,name,size,date}]}` การสำรองข้อมูลที่เก็บไว้ในช่อง Telegram (ชื่อเป็น `<pkg>__<ts>_<vc>.vdb.tar`) |
| `telegram-pull` | `{message_id,name,user?}` | `{ok,opid}` ดาวน์โหลดการสำรองข้อมูลจาก Telegram ไปยังที่เก็บในเครื่อง (detached) แล้วกู้คืนผ่านโฟลว์ `restore` ปกติ |
| `telegram-delete` | `{message_id}` | `{ok,deleted:[...]}` ลบการสำรองข้อมูลจากช่อง Telegram ด้วย `message_id` (ชุด: คั่นด้วยจุลภาค) |
| `rclone-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,rref,package,tsvc,kind?,name?}]}` การสำรองข้อมูล Full ที่จัดเก็บแบบ remote เท่านั้นบนปลายทาง rclone (`dest` คือ id ปลายทาง, `rref` คือ `<pkg>/<ts_vc>`) Mirror ที่อยู่ที่นั่นจะมาพร้อม `mode:"mirror"`, `user` ของมัน และใช้ชื่อแพ็กเกจเป็น `rref` ปลายทางที่ยังไม่มี backup จะคืนรายการว่าง ส่วนปลายทางที่ล้มเหลวจะคืน `ERR_DEST_UNREACH`, `ERR_DEST_TIMEOUT`, `ERR_DEST_AUTH` (การเข้าสู่ระบบถูกปฏิเสธ), `ERR_DEST_DENIED` หรือ `ERR_DEST_PATH` โดย `timeout` มีหน่วยเป็นวินาที (ค่าเริ่มต้น 30) |
| `rclone-pull` | `{dest,rref,user?}` | `{ok,opid}` ดาวน์โหลดการสำรองข้อมูล rclone ที่จัดเก็บแบบ remote เท่านั้นไปยังที่เก็บในเครื่อง (detached) แล้วกู้คืนผ่านโฟลว์ `restore` ปกติ |
| `rclone-delete` | `{dest,rref}` | `{ok,deleted}` ลบการสำรองข้อมูลหนึ่งรายการจาก remote ของ rclone, `rref` ต้องเป็น `<pkg>/<ts_vc>` พอดี หากต้องการลบ Mirror ให้ส่ง `{dest,rref:"<pkg>",mode:"mirror",user?}` |
| `snapshot-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,snapshot,sid,package,tsvc,host,user,size}]}` restic snapshot ที่เครื่องมือนี้สร้างบนปลายทาง restic (`dest` คือ id ปลายทาง, `snapshot` คือ short id ของ restic, `package` มาจาก tag ต่อ package ของ snapshot) WebUI รวมรายการเหล่านี้เข้ากับรายการ rclone และ Drive |
| `gdrive-list` | `{dest}` | `{ok,dest,backups:[{dest,rref,package,tsvc,folder}]}` การสำรองข้อมูล Full ที่จัดเก็บบนปลายทาง Google Drive (ผ่านแอปคู่), `rref` คือ `<pkg>/<ts_vc>` และ `folder` คือ id โฟลเดอร์ Drive ที่ `gdrive-pull`/`gdrive-delete` รับไป หรือ `{ok:false,code:"ERR_DRIVE"}` |
| `gdrive-pull` | `{dest,rref,folder,user?}` | `{ok,opid}` (detached) ดาวน์โหลดการสำรองข้อมูลแบบ remote เท่านั้นจาก Drive เข้าสู่ที่จัดเก็บในเครื่อง (`rref` คือ `<pkg>/<ts_vc>`, `folder` คือ id โฟลเดอร์ Drive จาก `gdrive-list`) จากนั้นมันจะกู้คืนผ่านขั้นตอน `restore` ปกติ |
| `gdrive-delete` | `{dest,folder}` | `{ok,deleted}` ลบการสำรองข้อมูลหนึ่งรายการจากปลายทาง Google Drive ด้วย id `folder` ของ Drive |
| `dests-list` / `dest-add` / `dest-test` / `dest-del` | `{}` / `{id,type,...}` / `{id,timeout?}` / `{id,force?}` | การจัดการปลายทาง `type` คือ `local` (`path`), `rclone` (`remote`, `path?`), `restic` (`repo`, `password`), `gdrive` (`path?`) หรือ `telegram` (`path?` = ชื่อหรือ id ของช่อง) `dests-list` กู้คืน `{ok,dests:[...]}`, `dest-add` กู้คืน `{ok,saved,removable}` (`removable:true` = การ์ด SD หรือไดรฟ์ USB ที่ไม่ได้เข้ารหัส), `dest-test` กู้คืน `{ok,reachable}` และ `dest-del` จะปฏิเสธปลายทางในเครื่องที่ยังมี backup ของแอปอยู่ด้วย `ERR_DEST_HAS_BACKUPS` เว้นแต่ส่ง `force:true` |
| `remote-add` / `remote-list` / `remote-del` | `{name,backend,params:{...}}` | การจัดการ rclone remote (สร้างรายการใน `rclone.conf` ที่ปลายทาง `type:"rclone"` ชี้ไป), `backend` เป็น rclone backend ใดก็ได้ ไม่มี whitelist (`{ok,name,backend}` / `{ok,remotes:[{name,type}]}` / `{ok,deleted}`) |
| `remote-authorize` | `{backend,client_id?,client_secret?}` | `{ok:true,url}` (เอนจินได้เปิดเบราว์เซอร์ของโทรศัพท์ไปยัง URL ขอความยินยอมนั้นแล้วผ่าน Android VIEW intent) หรือ `{ok:false,code:"ERR_AUTHORIZE"}` รัน `rclone authorize <backend>` บน callback server ในเครื่อง (`127.0.0.1:53682`) เพื่อทำ OAuth บนอุปกรณ์ |
| `remote-authorize-poll` | `{}` | `{ok:true,done:false,url}` ขณะกำลังรอ, `{ok:true,done:true,token}` เมื่อผู้ใช้ให้ความยินยอมแล้ว (`token` ที่จะส่งให้ `remote-add`), หรือ `{ok:false,code:"ERR_AUTHORIZE"}` |
| `remote-authorize-cancel` | `{}` | `{ok:true,cancelled:true}`, หยุดการอนุญาตที่ค้างอยู่ |
| `cloud-status` | `{}` | `{ok,rclone,restic,fetchable,size}` (ไบนารี `rclone`/`restic` มีอยู่หรือไม่, รุ่น `lite` นี้ดึงมาได้หรือไม่, ขนาดดาวน์โหลดเป็นไบต์) |
| `cloud-fetch` | `{}` | `{ok,opid}` (detached) ดาวน์โหลด+ตรวจสอบ+ติดตั้งส่วนเสริม `rclone`/`restic` บนรุ่น `lite` |
| `schedule-set` / `schedule-list` / `schedule-delete` | ดูด้านล่าง | งานที่ตั้งเวลาไว้ (การ backup หรือการกู้คืน, กำหนดเป้าหมายเป็นแอปเดียว ชุดของแอป หรือแอปทั้งหมด) (`{ok,job}` / `{ok,jobs:[...]}` / `{ok,deleted}`) |
| `scheduler-tick` | `{}` | `{ok,now,checked,ran,auto}` รันงานที่ถึงกำหนด + ใช้การเก็บรักษา (retention) + ตัวสังเกตการสำรองอัตโนมัติ (heartbeat ตอนบูตเรียกสิ่งนี้) กู้คืน `{ok,skipped:"ce_locked"}` ก่อนการปลดล็อกครั้งแรก |
| `update-check` | `{timeout?}` | `{ok,current_version,current_code,latest_version,latest_code,update_available,zipUrl,changelog,notes}` (ไม่ detached, กู้คืนทันที, `ERR_UPDATE_CHECK` เมื่อล้มเหลว, ดูด้านล่าง) |
| `backup-batch` | `{packages:[...], ...backup args}` | `{ok,opid}` (detached) สำรองข้อมูลหลายแอปในหนึ่งปฏิบัติการแบบแยก ความคืบหน้ามี `n`/`of` ความล้มเหลวรายแอปไม่หยุดชุด |
| `restore-batch` | `{refs:[...],batch_password?,ssaid_pkgs?, ...restore args}` | `{ok,opid}` (detached) กู้คืนหลายข้อมูลสำรองในหนึ่งปฏิบัติการแบบแยก ความคืบหน้ามี `n`/`of` ความล้มเหลวรายแอปไม่หยุดชุด `batch_password` จะถูกลองใช้กับแอปที่ passphrase ซึ่งจัดเก็บไว้ใช้ไม่ได้ ส่วน `ssaid_pkgs` ระบุเฉพาะแอปที่จะกู้คืน SSAID |
| `list-volumes` | `{}` | `{ok,volumes:[{path,removable,id?}]}` วอลุ่มที่จัดเก็บสำหรับตัวเลือกโฟลเดอร์: ภายในและการ์ด SD/USB แบบถอดได้ |
| `config-export` | `{password,dest?}` | `{ok,opid}` (detached) ส่งออกการตั้งค่า งาน ปลายทาง ข้อมูลรับรอง และคีย์ไปยังไฟล์เข้ารหัสด้วยวลีรหัสผ่านไฟล์เดียวใต้ `.export/` ในโฟลเดอร์สำรอง หรือในปลายทางในเครื่องที่ระบุใน `dest` (ปลายทางคลาวด์จะถูกปฏิเสธ) ไม่รวมการเข้าสู่ระบบ Telegram |
| `config-import` | `{ref,password}` | `{ok,opid}` (detached) ผสานไฟล์การตั้งค่าที่ส่งออกกลับเข้าอุปกรณ์นี้ รายการที่มีชื่อเดียวกันจะถูกแทนที่ด้วยรายการที่นำเข้า ส่วนอย่างอื่นทั้งหมดยังคงอยู่ คีย์เข้ารหัสของอุปกรณ์นี้เองยังคงอยู่ และคีย์ที่นำเข้าจะถูกเพิ่มเข้าไป |
| `config-exports` | `{dest?}` | `{ok,exports:[{ref,name,size}]}` แสดงรายการไฟล์การตั้งค่าที่เข้ารหัสที่พร้อมนำเข้า |
| `wipe-credentials` | `{}` | `{ok,wiped}` ลบการเข้าสู่ระบบที่จัดเก็บไว้ทั้งหมด: รหัสผ่านของปลายทาง วลีรหัสผ่านเริ่มต้น remote ของ rclone เซสชัน Telegram และคีย์เข้ารหัสของอุปกรณ์ ปลายทาง งาน และข้อมูลสำรองยังคงอยู่ |
| `reset-data` | `{config?,backups?}` | `{ok,reset}` เริ่มต้นใหม่ทั้งหมดและเลิกทำไม่ได้ (WebUI จะขอการยืนยันอย่างชัดแจ้ง) ลบเฉพาะสถานะ ข้อมูลรับรอง และโฟลเดอร์ backup ในเครื่องของโมดูลเองเท่านั้น ไม่แตะต้องสิ่งที่เก็บอยู่ใน remote บนคลาวด์เลยไม่ว่ากรณีใด `backups:true` ลบโฟลเดอร์ backup ในเครื่อง `config:true` ลบ config ปลายทาง งาน คีย์ และข้อมูลรับรองของโมดูลนี้ รวมถึงข้อมูลเข้าสู่ระบบของ rclone และเซสชัน Telegram ที่เก็บไว้ในอุปกรณ์นี้ `reset` ระบุว่าอะไรถูกล้างไปบ้าง |
| `pass-set-global` | `{password}` | `{ok,set}` เก็บ (หรือล้างด้วย `password` ว่าง) passphrase เริ่มต้นสากลสำหรับ backup, root เท่านั้นและเขียนอย่างเดียว ค่าจะไม่ถูกคืนออกมา `set` บอกว่าตอนนี้มีค่าเก็บไว้แล้วหรือไม่ |
| `pass-set-app` | `{package,password}` | `{ok,set}` เก็บหรือล้าง passphrase เริ่มต้นต่อแอป (`password` ว่างคือล้าง) ใช้กับ package นั้นเมื่อไม่มีการระบุ passphrase ชัดเจน |
| `pass-status` | `{package?}` | `{ok,global,app}` ว่ามี passphrase เริ่มต้นสากลเก็บไว้หรือไม่ และเมื่อระบุ `package` ว่าแอปนั้นมี passphrase ของตัวเองหรือไม่ เป็น boolean เท่านั้น ไม่เคยเป็นตัว passphrase เอง |
| `log-prune` | `{}` | `{ok,pruned}` ตัดบันทึกปฏิบัติการที่เสร็จนานแล้ว จำกัดร่องรอยการตรวจสอบ และลบไอคอนที่ล้าสมัย (บริการบูตเรียกสิ่งนี้) |
| `sanitize` | `{}` | `{ok,sanitized}` ยืนยันการมองเห็น (0755) ของโฟลเดอร์สำรองข้อมูลอีกครั้งในทุกผู้ใช้ Android เพื่อให้โปรแกรมจัดการไฟล์สามารถเปิดโฟลเดอร์ที่สำเนา root แบบดิบหรือข้อมูลสำรองก่อน v1.03.2 ปล่อยให้เข้าถึงได้เฉพาะเจ้าของ และกันไม่ให้โฟลเดอร์เหล่านี้ไปปรากฏในแกลเลอรี |
| `boot-sweep` | `{}` | `{ok,reaped}` เก็บกวาดเศษที่เหลือจากการสำรองข้อมูลที่ถูกขัดจังหวะหรือถูกบังคับปิด (บริการบูตเรียกสิ่งนี้) ส่วนการสำรองข้อมูลที่ล้มเหลวหรือถูกยกเลิกจะถูกเก็บกวาดโดย worker ของตัวเองอยู่แล้ว |
| `sysrestore-sweep` / `keystore-vault-apply` | ไม่มี | boot hook ที่ไม่ได้มีไว้ให้ agent เรียก: ตัวแรกนำข้อมูลของการกู้คืนเป็นแอประบบที่ค้างอยู่มาใช้ ตัวที่สองสลับวอลต์ KeyStore ที่ `keystore-restore` เตรียมไว้เข้ามาแทน |

> การเมานต์แอประบบอยู่ในโมดูลฟลีตที่ใช้ร่วมกัน `/data/adb/modules/vdsysmount` (โมดูลเพย์โหลดที่เป็นกลาง หว่านแบบไบต์ต่อไบต์เหมือนกันโดยโมดูล VD ตัวใดก็ตามที่เมานต์ก่อน) ที่มาของการเมานต์แต่ละรายการเก็บไว้ใต้ `vdsysmount/.vdmeta/<sub>/<pkg>` (นอกต้นไม้ `system/` ที่ถูกโอเวอร์เลย์) และโมดูลจะทำลายตัวเองทันทีที่ไม่มีการเมานต์เหลืออยู่ จากเครื่องมือใดก็ตาม

### ฟิลด์ของ `progress`

การ poll `progress` จะคืน `progress-<opid>.json` แบบสดของการดำเนินการนั้น ฟิลด์เหล่านี้คือ
**ฟิลด์พื้นฐาน** (`item` จะหายไปเมื่อการดำเนินการเสร็จแล้ว):

| ฟิลด์ | ชนิด | ความหมาย |
|-------|------|---------|
| `opid` | string | id ของการดำเนินการ |
| `percent` | int | ความคืบหน้า 0-100 |
| `phase` | string | ป้ายเฟสปัจจุบัน |
| `item` | string | ชนิด item ที่กำลังประมวลผลอยู่ |
| `done` | bool | เป็น true เมื่อเขียนครั้งสุดท้าย (finish / dry-run / restore-test) |

การเขียนครั้งสุดท้ายจะเพิ่ม `ok` (bool), `code` (`ERR_NONE` เมื่อสำเร็จ) และบางครั้งก็มี `warn`

การดำเนินการที่กำลังรันยังอาจมีฟิลด์สดแบบ **ทางเลือก (optional)** เหล่านี้ด้วย ฟิลด์เหล่านี้จะหายไป
หรือว่างเมื่อไม่ทราบค่า และ **ถูกละไว้เมื่อเขียนครั้งสุดท้าย** (ชุดงานที่เสร็จแล้วยังคงมี `n` และ `of`):

| ฟิลด์ | ชนิด | ความหมาย |
|-------|------|---------|
| `rate` | string | ความเร็วการถ่ายโอน เช่น `"4.2 MiB/s"` (ว่าง = ไม่ทราบ) |
| `eta` | string | เวลาที่เหลือโดยประมาณ เช่น `"1m12s"` (ว่าง = ไม่ทราบ) |
| `n` | int | ดัชนี item ปัจจุบัน (0 = ไม่ทราบ) |
| `of` | int | จำนวน item ทั้งหมด (0 = ไม่ทราบ) |
| `cur` | string | ชื่อ item ปัจจุบัน (ว่าง = ไม่มี) |

การถ่ายโอนด้วย rclone จะเติม `rate`/`eta` (percent มาจาก rclone) backup แบบ Full ในเครื่องจะเติม
`n`/`of`/`cur` และชุดงานจะเติม `eta` ด้วยค่าประมาณของตัวเอง ป้ายเฟสมีเฟสการผนึก checksum คือ
**`verified`** และสำหรับการถ่ายโอนแบบคลาวด์คือ **`transfer`** และ **`mirror <item>`**

### อาร์กิวเมนต์ของ `backup`

```json
{
  "package": "com.example.app",
  "user": 0,
  "mode": "full",                 // full | snapshot | mirror | differential
  "compression": "zstd:10",       // none | lz4 | zstd[:N] | gzip
  "items": ["apk","data","data_de","obb","external","media"],
  "encrypt_data": false,
  "encrypt_apk": false,
  "password": "...",              // ต้องมีเมื่อ encrypt_data หรือ encrypt_apk เป็น true
                                  // เว้นแต่จะเก็บ passphrase เริ่มต้นไว้แล้ว
  "dest": "local",                // local | <destination id>
  "verify": true,                 // re-hash แต่ละ archive เทียบกับ manifest (เปิดโดยค่าเริ่มต้นสำหรับ Full)
  "dry_run": false,               // true = รายงานแผนขนาด โดยไม่เขียนอะไรเลย
  "ssaid": false,                 // OPT-IN, ดูด้านล่าง
  "netpolicy": false,             // OPT-IN, นโยบายเครือข่ายต่อแอปของแอปนั้น
  "manual": false                 // true = backup เดี่ยวแบบโต้ตอบ ใช้ items ชุดนี้ตรงตามที่ระบุ
                                  // ละไว้/false ให้ config.app_items (map ของ items รายแอป) แทนที่
                                  // ชุดนี้ในการรันแบบกลุ่ม อัตโนมัติ และตามกำหนดเวลา
}
```

การขอเข้ารหัสโดยไม่มี passphrase และไม่มี passphrase เริ่มต้นจัดเก็บไว้ จะล้มเหลวด้วย
`ERR_CRYPTO_PASS` โดยไม่มีอะไรถูกเขียนแบบไม่เข้ารหัส โหมดที่เข้ารหัสไม่ได้จะปฏิเสธงานนั้น
ด้วย `ERR_MIRROR_ENC` หรือ `ERR_DIFF_ENC`

`restore`/`import` รับ `{ref}` (ไดเรกทอรี backup / scan ref) `restore` ยังรับ:
`"items"` (ชุดย่อยของประเภท item ในการสำรองที่จะกู้คืน, ละไว้เพื่อกู้คืนทั้งหมด รายการว่างจะถูกปฏิเสธด้วย `ERR_RESTORE`), `"test": true`
(แตกไฟล์ไปยังไดเรกทอรีชั่วคราวและตรวจสอบ โดยไม่แตะแอปที่ใช้งานจริง),
`"password"` สำหรับ backup ที่เข้ารหัส, `"ssaid"` และ `"netpolicy"` (ทั้งคู่เป็น opt-in) และตัวเลือกแหล่งติดตั้ง
`"spoof_installer"` (ค่าเริ่มต้นจาก config, ตั้ง installer เป็น Play Store ตอนติดตั้ง) และ
`"deep_spoof": true` (ขั้นสูงแบบ opt-in, ยังปลอมแปลง initiating package และ package source ด้วย
การแก้ไขฐานข้อมูล package มีผลหลังรีบูต), `"as_system": true` (เมานต์ APK จากการสำรองเป็นแอประบบแทนการติดตั้ง แอปจะกลายเป็นแอประบบเมื่อรีบูตครั้งถัดไป เมื่อ boot hook นำข้อมูลที่สำรองไว้มาใช้เป็นการกู้คืนแบบเฉพาะข้อมูล (data-only) ข้อมูลที่เข้ารหัสจะไม่ถูกเลื่อนออกไปและต้องกู้คืนด้วยมือหลังรีบูต) และ `"data_only": true` (กู้คืนเฉพาะข้อมูลไปยังแอปที่มีอยู่แล้ว ใช้โดย boot hook นั้น) `sysrestore-sweep` คือ boot hook นั้นเอง (รันจาก service.sh ตอนบูต ใช้การกู้คืน-เป็น-ระบบที่ค้างอยู่แต่ละรายการเมื่อแอปมี uid แล้ว) ส่วน `import` รับ `"from": "neo" | "databackup"` และสำหรับ
Neo backup ที่เข้ารหัสไว้ จะรับ `"password"`

snapshot หรือ mirror กู้คืนด้วยปลายทางและ package โดยไม่มี `ref`: ส่ง
`{"mode":"snapshot","dest":"<id>","package":"com.example.app","snapshot":"<id>"}` (ละ
`snapshot` เพื่อใช้ชุดล่าสุดของ package นั้น) หรือ
`{"mode":"mirror","dest":"<id>","package":"com.example.app"}` พร้อม `"user"` เมื่อไม่ใช่
เจ้าของเครื่อง mirror รองรับ `"items"` ด้วย
ในปลายทางที่ใช้ร่วมกัน ผู้ใช้ Android แต่ละคนจะมี Mirror ของแอปแยกกัน
`"test": true` ใช้กับ backup ที่มี `ref` เท่านั้น สแนปช็อตหรือ mirror จะปฏิเสธด้วย `ERR_INVALID_ARGS`
การกู้คืนจะตรวจสอบทุกอย่างก่อนการเปลี่ยนแปลงครั้งแรก: หากพื้นที่ไม่พอจะล้มเหลวด้วย `ERR_RESTORE_SPACE`
หากใน backup ไม่มี `items` ที่ขอเลยจะล้มเหลวด้วย `ERR_NO_ITEMS` และทั้งสองกรณีแอปจะไม่ถูกแตะต้อง

### อาร์กิวเมนต์ของ `schedule-set`

งานที่ตั้งเวลาจะเลือก **หนึ่ง** เป้าหมายและ **การกระทำ** หนึ่งอย่าง:

```json
{
  "id": "nightly-games",
  "action": "backup",             // "backup" (ค่าเริ่มต้น) | "restore"
  "package": "com.example.app",   // แอปเดียว   (หรือ)
  "packages": ["com.a","com.b"],  // ชุดของแอป   (หรือ)
  "all": true,                    // แอปทั้งหมดที่ผู้ใช้ติดตั้ง ลบด้วยรายการแอปที่ยกเว้น
  "user": 0,                      // ผู้ใช้ Android หนึ่งรายที่จะ backup (ค่าเริ่มต้น 0 คือเจ้าของ)
  "users": "all",                 // หรือหลายผู้ใช้: "all" (ผู้ใช้ทุกคน ณ เวลาที่รัน) | [0, 10]
  "cron": "daily",                // hourly | daily | weekly
  "at": "02:30",                  // HH:MM
  "mode": "full",
  "dest": "local",
  "keep": 5,
  "items": ["apk","data"],
  "require_wifi": false,          // เกต: รันเฉพาะเมื่ออยู่บน Wi-Fi
  "require_charging": false,      // เกต: รันเฉพาะขณะกำลังชาร์จ
  "min_battery": 0,               // เกต: รันเฉพาะเมื่อแบตเตอรี่ % นี้ขึ้นไป (0-100)
  "days": [1,2,3,4,5]             // เกต: รันเฉพาะวันเหล่านี้ (0=อาทิตย์)
}
```

ระบุ `package`, `packages` หรือ `all` อย่างใดอย่างหนึ่ง **เพียงหนึ่งเดียว** สำหรับเป้าหมาย งาน `backup`
จะคง `mode`/`dest`/`keep`/`items` ตามปกติไว้ (ละ `items` เพื่อเอาทั้งหมด) แอปที่มีชุดของตัวเองใน map
`app_items` ของ config จะใช้ชุดนั้นแทน `keep` ตัดเฉพาะ store ภายใน ดังนั้นสำเนาที่อยู่เฉพาะบนปลายทางอื่น
ในเครื่องหรือบน remote จะไม่ถูกตัดออก ส่วนงาน `restore` (`action: "restore"`) จะกู้คืน backup
**ล่าสุด** ของแต่ละแอปเป้าหมาย (หรือ `ref` ที่ระบุชัดเจน) และ
**เขียนทับข้อมูลปัจจุบันของแอปทุกครั้งที่รัน**: สิ่งนี้เป็นไปโดยเจตนาและเป็นแบบ opt-in
ดังนั้นจงตั้งค่ามันเฉพาะเมื่อผู้ใช้ร้องขอโดยตรงเท่านั้น

"ล่าสุด" จะค้นหาใน store ภายในและในปลายทางในเครื่องที่ตั้งค่าไว้ และเฉพาะในบรรดา backup
ของผู้ใช้ที่งานนั้นกำหนดไว้เท่านั้น เมื่อเปิดการเข้ารหัส งาน `mirror` จะถูกปฏิเสธด้วย `ERR_MIRROR_ENC`
เว้นแต่จะมี `encrypt_data: false` และ `encrypt_apk: false` เพราะ Mirror เป็นไฟล์ที่ไม่ได้เข้ารหัส
`schedule-list` จะทำเครื่องหมาย `blocked` ให้งานที่บันทึกไว้ซึ่งจะถูกปฏิเสธ

กำหนดเป้าหมายผู้ใช้ด้วย `user` (ID ผู้ใช้ Android รายเดียว ค่าเริ่มต้น 0 คือเจ้าของ) หรือ `users`: อาร์เรย์ของ ID หรือสตริง `"all"` เพื่อครอบคลุมผู้ใช้ทุกคนที่มีอยู่ ณ เวลาที่รัน ดังนั้นโปรไฟล์งานที่เพิ่มเข้ามาภายหลังก็ยังถูก backup งานจะรัน backup หนึ่งครั้งต่อผู้ใช้หนึ่งราย หากไม่ระบุทั้งสองฟิลด์ มันจะใช้เจ้าของ (ผู้ใช้ 0)

### การเกต (gating) ของตัวตั้งเวลา

งานที่ตั้งเวลาอาจมี **เงื่อนไขเกตแบบทางเลือก (gate conditions)** ได้ เมื่อเกตของงานที่ถึงกำหนดไม่เป็นไปตามเงื่อนไข
งานนั้นจะ **ถูกข้ามและลองใหม่ใน tick ถัดไป โดยไม่เลื่อนกำหนดการของมัน** (`last_run` ของมันจะไม่ถูกประทับ
ดังนั้นมันจะเริ่มทำงานทันทีที่เงื่อนไขเป็นจริง):

| ฟิลด์ | ชนิด | เกต |
|-------|------|------|
| `require_wifi` | bool | รันเฉพาะขณะอยู่บน Wi-Fi |
| `require_charging` | bool | รันเฉพาะขณะกำลังชาร์จ |
| `min_battery` | int (0-100) | รันเฉพาะเมื่อแบตเตอรี่อยู่ที่ระดับนี้ขึ้นไป |
| `days` | array of int (0-6, 0=อาทิตย์) | รันเฉพาะวันเหล่านี้ |

นอกเหนือจากนี้ จะมีการตรวจ **ความปลอดภัยด้านความร้อน (thermal safety)** ขั้นต่ำเสมอ: การดำเนินการที่ตั้งเวลา
จะถูกข้ามขณะที่อุปกรณ์ร้อนจัดจนอันตราย การข้ามด้วยเกตทุกครั้งจะถูกเขียนลง audit trail เป็น
`op:"scheduler-gated"` พร้อม `reason` อย่างใดอย่างหนึ่งใน `wifi` / `charging` / `battery` / `days` /
`thermal`

### ความน่าเชื่อถือของชุดงาน

ชุดงาน (`backup-batch` ที่มี `packages`, `restore-batch` ที่มี `refs`) จะรันแต่ละแอปในซับเชลล์ของตัวเอง เพื่อไม่ให้แอปหนึ่งทำให้แอปอื่นเสียหายได้:

- **`batch_app_timeout`** (การตั้งค่า, วินาที, ค่าเริ่มต้น `1800`, `0` คือปิด): หากแอปใช้เวลานานกว่านี้ ต้นไม้กระบวนการของมันจะถูกยุติ บันทึกเป็น `ERR_TIMEOUT` และชุดงานดำเนินต่อไป เพื่อไม่ให้แอปที่ค้างเพียงแอปเดียวหยุดการทำงานทั้งหมด
- **ผลลัพธ์บางส่วน**: การเขียนเมื่อเสร็จจะมี `ok`, `n` จาก `of`, สรุป `fails` แบบ `{code:count}` (เช่น `{"ERR_NO_SPACE":24}`), `failed` (`[{pkg,code}]` คือแอปใดล้มเหลวและเพราะอะไร), `skipped` (จำนวนที่ถูกเว้นไว้โดยตั้งใจ เช่น ตัวจัดการ root) และ `free` (ไบต์ที่เหลือในระบบไฟล์ของข้อมูลสำรอง) ชุดงานบางส่วนคือ `ERR_BATCH_PARTIAL` ไม่ใช่ข้อผิดพลาดแบบไร้ที่มา
- **ลองใหม่หนึ่งครั้ง**: แอปที่ล้มเหลวด้วยเหตุชั่วคราว (การเขียนไม่ครบ การถ่ายโอนที่หลุด) จะถูกลองอีกครั้งก่อนจะนับว่าล้มเหลว
- **การกำหนดจังหวะตามอุณหภูมิ** (การตั้งค่า `thermal_throttle`, เปิดโดยค่าเริ่มต้น): ระหว่างแอป เวิร์กเกอร์จะหยุดชั่วคราวเพื่อลดอุณหภูมิเมื่อเครื่องร้อน โดยส่งเฟสความคืบหน้า `cooling` เพื่อไม่ให้การทำงานนานทำให้เครื่องร้อนเกินไป
- **การประเมินพื้นที่ก่อนรัน** (การตั้งค่า `space_preflight`, เปิดโดยค่าเริ่มต้น): ก่อนการทำงานเป็นชุดไปยังปลายทางในเครื่อง ข้อมูลแอปที่ยังไม่บีบอัดของแอปที่เลือกจะถูกรวมเข้าด้วยกัน หากเกินพื้นที่ว่างของปลายทางอยู่แล้ว การทำงานเป็นชุดจะหยุดล่วงหน้าด้วย `ERR_NO_SPACE` (พร้อมฟิลด์ `need`) แทนที่จะเติมดิสก์ไปได้ครึ่งทาง ข้ามสำหรับปลายทางระยะไกลแบบสตรีม

### โฟลเดอร์ คลาวด์ และการแก้ไข

```
path-backup      {"paths":["/sdcard/DCIM","/sdcard/Documents"],"dest":"<dest>","keep":5}
schedule-set     {"id":"photos","kind":"files","paths":["/sdcard/DCIM"],"cron":"daily","at":"02:30","dest":"<dest>","keep":5}
schedule-set     {"id":"root","kind":"adb","cron":"weekly","dest":"<dest>"}
restore-batch    {"cloud":[{"type":"rclone","dest":"<dest>","rref":"<rref>","package":"<pkg>"},
                           {"type":"gdrive","dest":"<dest>","rref":"<rref>","folder":"<folder>","package":"<pkg>"},
                           {"type":"telegram","message_id":"<id>","name":"<name>","package":"<pkg>"},
                           {"type":"mirror","dest":"<dest>","package":"<pkg>"},
                           {"type":"restic","dest":"<dest>","snapshot":"<snapshot>","package":"<pkg>"}]}
snapshot-delete  {"dest":"<dest>","snapshots":["<sid>"]}
remote-info      {"name":"<remote>"}
remote-add       {"name":"<remote>","backend":"sftp","params":{"host":"nas"},"edit":true}
```

`path-backup` ที่มี `paths` สร้างข้อมูลสำรองหนึ่งชุดต่อโฟลเดอร์ และ `keep` ตัดชุดเก่าของแต่ละโฟลเดอร์ออก กำหนดการที่ `kind` เป็น `files` หรือ `adb` ไม่รับแอป และ `files` ปฏิเสธ `/data/adb` ด้วย `ERR_JOB_PATH` `restore-batch` ที่มี `cloud` ดาวน์โหลดแต่ละรายการ กู้คืน แล้วลบสำเนาที่ดาวน์โหลดมา รายการบนคลาวด์แสดงข้อมูลสำรองของโฟลเดอร์และ `/data/adb` ด้วย `kind` เป็น `path` หรือ `adb` และ `package` ว่าง `snapshot-delete` รับ `sid` แบบเต็มจาก `snapshot-list` และเตือนด้วย `WARN_SNAPSHOT_SPACE` เมื่อคืนพื้นที่ไม่ได้ `remote-info` ไม่ส่งคืนรหัสผ่าน และ `edit` เปลี่ยนเฉพาะพารามิเตอร์ที่คุณส่ง

เมื่อตั้งคีย์คอนฟิก `cloud_keep=true` ค่า `keep` จะลบสำเนาเก่าบนคลาวด์หรือใน repository ของสแนปช็อตด้วย โดยนับเฉพาะสิ่งที่อุปกรณ์นี้ส่งไป และจบด้วย `WARN_CLOUD_KEEP` เมื่อมีบางอย่างลบไม่ได้

### อาร์กิวเมนต์ของ `remote-add`

ปลายทางคลาวด์คือปลายทาง `type:"rclone"` ที่ระบุชื่อ `rclone` remote จงสร้าง remote นั้นก่อน
ด้วย `remote-add` ค่า `backend` เป็น **rclone backend ใดก็ได้**: ไม่มี whitelist `remote-add`
รับชื่อ backend ใดก็ได้ (`dropbox`, `onedrive`, `box`, `pcloud`, `mega`, `b2`, `s3`, `sftp`,
`smb`, `webdav`, `ftp`, `drive` และอีก ~70 ตัวที่ rclone รองรับ) และ `params` จะถูกส่งต่อตรงไป
ยังคอนฟิก `rclone` เป็นคู่ `key=value` ช่องรหัสผ่านจะถูกเก็บแบบบดบัง (obscured) ไม่เคยเก็บแบบ
ข้อความเปล่า backend ที่พบบ่อยและ `params` ของมัน:

```
sftp   : host, port, user, pass           smb  : host, port, user, pass
ftp    : host, port, user, pass           webdav: url, vendor, user, pass
s3     : provider, access_key_id, secret_access_key, endpoint, region
drive  : token, scope                     (token = output of `rclone authorize "drive"`)
```

**OAuth บนอุปกรณ์ (ไม่ต้องใช้พีซี)** backend ที่ต้องการการลงชื่อเข้าใช้ผ่านเบราว์เซอร์ (Google Drive,
Dropbox, OneDrive, Box, pCloud) ไม่จำเป็นต้องใช้เดสก์ท็อปหรือการวาง token ด้วยมือ เรียก
`remote-authorize` ด้วย `{backend}`: เอนจินจะรัน `rclone authorize <backend>` กับ callback server
ในเครื่อง (`127.0.0.1:53682`) และเปิดเบราว์เซอร์ของโทรศัพท์เองไปยังหน้าขอความยินยอมของผู้ให้บริการ
ผ่าน Android VIEW intent โดยกู้คืน `{ok:true,url}` (หรือ `{ok:false,code:"ERR_AUTHORIZE"}`) แล้ว
poll `remote-authorize-poll` (`{}`): มันจะคืน `{ok:true,done:false,url}` ขณะกำลังรอ และ
`{ok:true,done:true,token}` เมื่อผู้ใช้อนุมัติ จากนั้นส่ง `token` นั้นให้ `remote-add` ส่วน
`remote-authorize-cancel` (`{}`) จะหยุดการอนุญาตที่ค้างอยู่ (`{ok:true,cancelled:true}`)
การวางผลลัพธ์ของ `rclone authorize "<backend>"` จากคอมพิวเตอร์เครื่องใดก็ได้ด้วยมือยังคงรองรับเป็นทางเลือกสำรอง

Google Drive มีสองเส้นทาง: `drive` remote นี้ หรือแอปคู่หูที่เลือกติดตั้งได้ rclone กำลังยกเลิก OAuth client ที่ใช้ร่วมกัน
จึงให้ใช้ของผู้ใช้เอง: ส่ง `client_id` และ `client_secret` ให้ `remote-authorize` และส่งสองค่าเดียวกันใน `params`
ของ `remote-add` พร้อมกับ token โดย token ใช้ได้เฉพาะกับ client ที่ขอมันมา ทั้งสองทางลงเอยเป็นปลายทางธรรมดา

### นโยบายเครือข่าย

ฟิลด์ config `network_policy` ควบคุมว่าการโอนย้ายไปคลาวด์จะใช้การเชื่อมต่อแบบใดได้:
`any` (ค่าเริ่มต้น), `wifi`, `mobile` หรือ `off` (ไม่มีการโอนย้ายไปคลาวด์เลย) ตั้งค่าด้วย `config-set`
เมื่อเป็น `wifi` หรือ `mobile` การโอนย้ายไปคลาวด์ทุกครั้ง (การอัปโหลด Full `rclone`/Drive, การ sync
แบบ Mirror, การ backup/restore snapshot `restic` ระยะไกล, การ restore แบบ Mirror) จะตรวจทรานสปอร์ต
ที่ใช้งานอยู่ก่อนและยกเลิกด้วย `ERR_NET_POLICY` หากไม่ตรงกัน ทั้งสำหรับงานที่ทำเองและงานที่ตั้งเวลา
เมื่อเป็น `off` ทุกการโอนย้ายจะยกเลิกด้วยรหัสนั้น ปลายทางในเครื่องจะไม่ถูกจำกัดเลย

### ความถูกต้องและโควตาของคลาวด์

- **การผนึก checksum (rclone, โหมด Full)** หลังจากการคัดลอกไปยัง `rclone` remote สำเร็จโดยเปิด `verify` ไว้
  เอนจินจะรันการตรวจ checksum ระยะไกล (`rclone check`) หากไม่ตรงกันจะทำให้การดำเนินการล้มเหลวด้วย
  `ERR_VERIFY` ส่วนแบ็กเอนด์ที่ไม่มีแฮชร่วมกับฝั่งในเครื่องจะถูกข้าม (ไม่ถือว่าล้มเหลว)
- **การตรวจโควตา (คลาวด์, โหมด Full)** ก่อนการอัปโหลดโหมด Full ไปยัง `rclone` remote เอนจินจะสอบถาม
  พื้นที่ว่างของ remote (`rclone about --json`) และปฏิเสธด้วย `ERR_QUOTA` หาก backup จะใส่ไม่พอ
  remote ที่ไม่รายงานข้อมูลโควตาจะถูกข้าม โหมด Mirror เป็นการซิงก์แบบเดลตาจึงได้รับการยกเว้น

### ไบนารีคลาวด์ (รุ่น `lite`)

รุ่น `full` รวมไบนารีทั้งหมดไว้ในตัวและไม่ต้องใช้เครือข่ายเลย ส่วนรุ่น `lite` ละไว้สองตัวที่ใหญ่ที่สุดคือ
`rclone` และ `restic` และดึงมาแบบตามต้องการในครั้งแรกที่คุณรันการกระทำแบบคลาวด์หรือ snapshot
`cloud-status` รายงานว่ามีอยู่แล้วหรือไม่ รุ่นนี้ดึงมาได้หรือไม่ และขนาดดาวน์โหลดเป็นไบต์ `cloud-fetch`
ทำงานแบบ **detached** (ให้ poll `progress` ด้วย `opid` ของมัน): มันดาวน์โหลดส่วนเสริม
`rclone`+`restic` ตามสถาปัตยกรรม ตรวจสอบกับ SHA-256 ที่ฝังไว้ในโมดูล และติดตั้งลงในแคชรันไทม์
เฟสความคืบหน้าคือ `downloading`, `verifying` และ `installing` รหัสสุดท้ายคือ `ERR_NONE` เมื่อสำเร็จ
หรือ `ERR_FETCH` (ดาวน์โหลดล้มเหลว) / `ERR_FETCH_VERIFY` (เช็กซัมไม่ตรง ถูกทิ้ง) เมื่อล้มเหลว
บนรุ่น `full` ไม่จำเป็นต้องใช้ การทำ `backup`/`restore` ไปยังปลายทางคลาวด์หรือ snapshot บนรุ่น `lite`
ก่อนที่ไบนารีจะมีอยู่ จะล้มเหลวด้วย `ERR_CLOUD_FETCHABLE` ไคลเอนต์ควรเสนอให้รัน `cloud-fetch`
แล้วลองใหม่

### หมวดหมู่การสำรองพิเศษ

`special-categories` รายงานว่าอุปกรณ์มีหมวดหมู่ระดับทั้งระบบใดบ้าง, `special-backup` จับหมวดที่คุณส่งใน
`categories` และ `special-restore` นำกลับมาใช้ใหม่ หมวดหมู่มีดังนี้:

| หมวดหมู่ | มันคืออะไร | ความหมายของการกู้คืน |
|----------|-----------|-------------------|
| `messages` | SMS/MMS | แทนที่ผ่าน provider (ล้าง + แตกไฟล์) |
| `rcs` | แชท RCS (Google Messages, `bugle_db`), ส่งออกแบบพกพาไปยัง `rcs.json` ด้วย | แทนที่ข้อมูลแอป (ล้าง + แตกไฟล์) อุปกรณ์เดิม |
| `contacts` | รายชื่อติดต่อและบันทึกการโทร | แทนที่ผ่าน provider (ล้าง + แตกไฟล์) |
| `wifi` | เครือข่าย Wi-Fi ที่บันทึกไว้ | แทนที่ผ่าน provider (ล้าง + แตกไฟล์) |
| `bluetooth` | การจับคู่ Bluetooth | แทนที่ผ่าน provider (ล้าง + แตกไฟล์) |
| `calendar` | provider ปฏิทิน (`com.android.providers.calendar`, แอป + ข้อมูล), ยังส่งออกแบบพกพาไปยัง `calendar.json` ด้วย | แทนที่ผ่าน provider (ล้าง + แตกไฟล์) |
| `wallpaper` | วอลเปเปอร์หน้าจอหลักและหน้าจอล็อก พร้อม `wallpaper_info.xml` เก็บแบบดิบ (ไบนารี) | แทนที่ไฟล์ |
| `dns` | โหมดและตัวระบุ DNS ส่วนตัว อ่านจากการตั้งค่า | `settings put` แบบ idempotent |
| `system_settings` | ดัมป์การตั้งค่า system/global/secure แบบเต็ม | **opt-in**, `settings put` แบบ idempotent, เขียนทับการตั้งค่าของอุปกรณ์ |

**`system_settings` เป็น opt-in อย่างเคร่งครัดและทำลายข้อมูลเมื่อกู้คืน** เช่นเดียวกับ `ssaid` มันเขียนทับ
การตั้งค่าระดับทั้งอุปกรณ์เมื่อถูกกู้คืน จึงถูกกั้นไว้หลังความยินยอมที่ชัดแจ้งของผู้ใช้และบันทึกลงใน audit trail
การใส่หมวดนี้ในรายการอย่างเดียวไม่พอ: การเรียกต้องส่ง `"system_settings": true` ด้วย ทั้งตอนสำรองและตอนกู้คืน
มิฉะนั้นหมวดนี้จะถูกข้าม อย่าเลือกมันโดยค่าเริ่มต้นเด็ดขาด ให้เลือกเฉพาะเมื่อผู้ใช้ร้องขอโดยตรงและตั้งใจเท่านั้น
สิ่งที่เป็นของตัวอุปกรณ์เองจะไม่ถูกเขียนทับเลย ได้แก่ รหัสประจำอุปกรณ์ การแก้ไขข้อบกพร่อง USB ตัวตรวจสอบแอป และสถานะการตั้งค่าเริ่มแรก

### การสำรองพาธแบบ standalone

`path-backup` / `path-restore` สำรองและกู้คืน **พาธสัมบูรณ์ใด ๆ**: โฟลเดอร์หรือไฟล์เดี่ยว บนที่จัดเก็บ
ที่แชร์หรือใต้ `/data` นอกโมเดลต่อแอป archive ถูกเขียนเป็น `tar.zst` บวก `manifest.json` ในรูปแบบของ
VDBackup เอง (ผนึกด้วย SHA-256 พร้อมชุด RECOVERY เมื่อเข้ารหัส) ใต้ `.paths/` ในไดเรกทอรี backups

```json
// path-backup
{ "path": "/sdcard/DCIM/Camera", "compression": "zstd:10",
  "encrypt_data": true, "password": "..." }
// path-restore
{ "ref": "<.paths ref>", "confirm": true, "password": "..." }
```

- พาธต้นทางต้องเป็น **สัมบูรณ์** และอยู่ใต้รากที่อนุญาตอย่างใดอย่างหนึ่ง: `/storage/emulated`,
  `/data/media`, `/sdcard`, `/data` หรือการ์ด SD หรือไดรฟ์ USB ที่เมานต์อยู่
  (`/storage/<id>`, `/mnt/media_rw/<id>`) พาธที่ไม่มีอยู่จะล้มเหลวด้วย `ERR_NO_PATH`
  ส่วนพาธที่อยู่นอกรากที่อนุญาต หรือที่มี `..` จะล้มเหลวด้วย `ERR_BAD_PATH`
- `path-restore` เขียนกลับไปยังตำแหน่งเดิม จึงเป็นการทำลายข้อมูลและต้องการ `"confirm": true`
  ซึ่งเป็นตัวกั้นที่มีแรงเสียดทานสูง เช่นเดียวกับ `special-restore` `ref` ที่ไม่ใช่การสำรองพาธที่ถูกต้องจะล้มเหลวด้วย
  `ERR_BAD_REF`
- **การเข้ารหัส** จะเปิดเมื่อ `encrypt_data` เป็น true ในการเรียกหรือใน config หรือเมื่อการเรียกส่งมาเพียง
  `password` passphrase คือ `password` หรือ passphrase เริ่มต้นที่จัดเก็บไว้ หากไม่มีทั้งสองอย่าง
  การสำรองจะล้มเหลวด้วย `ERR_CRYPTO_PASS` และจะไม่ถูกเขียนแบบไม่เข้ารหัสเลย
- ทั้งคู่รันแบบ **detached**, poll `progress` ด้วย `opid` ที่คืนมา

### การสำรองระบบไฟล์ /data/adb

`adb-backup` / `adb-restore` สำรองและกู้คืนสภาพแวดล้อม root ใต้ /data/adb (โมดูล ข้อมูลและการตั้งค่าของมัน)
ขับเคลื่อนด้วยตัวเลือกต้นไม้แบบ lazy (`adb-list` ทีละระดับ, `adb-du` สำหรับขนาดของโฟลเดอร์ตามคำขอ)

- ทั้งหมดหรือเลือกเฉพาะที่ทั้งสองปลาย: ละ `paths` สำหรับทุกอย่าง หรือส่งซับพาธที่เลือก
  (สัมพัทธ์กับ /data/adb), การกู้คืนรับ `paths` เดียวกัน
- **ความเที่ยงตรงต่อไฟล์:** archive เก็บบริบท SELinux เจ้าของ และ xattrs ของแต่ละไฟล์ และการกู้คืน
  พึ่งพาสิ่งนั้น มันไม่เคยใช้ `chcon` แบบเหมารวม ซึ่งจะทำให้บริบทที่หลากหลายของ /data/adb แบนราบ
  และทำให้ root พัง `adb-restore` แตกไฟล์ทับต้นไม้ที่ใช้งานอยู่ ไม่เคยล้างมันทิ้ง
- **ย้อนกลับได้:** ก่อนจะเขียนทับสิ่งใด `adb-restore` จะถ่ายสแนปช็อตสำหรับย้อนกลับของพาธที่มันจะเขียนทับพอดี
  (ด้วยความเที่ยงตรงต่อไฟล์เดียวกัน) ไปยัง `.adb_rollback/` นอก /data/adb ซึ่งไม่ถูกลบอัตโนมัติ ดังนั้นการกู้คืนจึง
  ย้อนกลับได้ และถ้าถ่ายสแนปช็อตนั้นไม่ได้ มันจะยกเลิกแทนที่จะเขียนทับแบบกู้ไม่ได้
  หากข้อมูลสำรองถูกเข้ารหัส สแนปช็อตสำหรับย้อนกลับจะถูกเข้ารหัสด้วยวลีรหัสผ่านเดียวกัน
- การอ้างอิงตัวเอง: เอาต์พุตของการสำรองเองและ staging ของโมดูลถูกยกเว้น ดังนั้นการสำรองจึงไม่เคยบรรจุตัวมันเอง
- `adb-index` คืนรายการไฟล์ที่เก็บไว้ของการสำรองเพื่อให้การกู้คืนแสดงต้นไม้ของมันได้ การเลือกใน UI
  ถูกแสดงออกทั้งหมดผ่าน `paths` (โฟลเดอร์ที่ติ๊กเต็มคือหนึ่งพาธ, ที่ติ๊กบางส่วนจะลงไปยังลูกที่ติ๊กไว้
  จึงไม่ต้องใช้รายการ exclude)
- `adb-restore` ต้องการ `"confirm": true` (ตัวกั้นที่มีแรงเสียดทานสูง), ทั้งคู่รันแบบ detached, poll `progress`

### `keystore-*` (ที่เก็บ KeyStore)

แอปเก็บความลับ (การลงชื่อเข้าใช้, โทเคน) ไว้หลังคีย์ Android KeyStore ซึ่งอยู่นอกโฟลเดอร์ข้อมูลของแอป ข้อมูลสำรองแบบเต็มที่เข้ารหัสและสแนปช็อตนำคีย์และบัญชีของแอปติดไปด้วย (ชนิดรายการ `login`, ปิดได้ด้วยคีย์คอนฟิก `app_logins=false`) และการกู้คืนจะนำกลับมาแล้วทดลองใช้ทุกคีย์ ส่วนวอลต์มีไว้สำหรับทั้งอุปกรณ์: บนแบ็กเอนด์ซอฟต์แวร์ (TEESimulator, OhMyKeymint, TrickyStore) `keystore-backup` ถ่ายสแนปช็อต `/data/misc/keystore` + คริปโตของแบ็กเอนด์ที่ใช้งานอยู่เป็นหนึ่งหน่วย และ `keystore-restore` นำกลับไปใส่บนแบ็กเอนด์เดิม

- **เข้ารหัสเสมอ:** วอลต์คือวัสดุคีย์ดิบ ดังนั้น `keystore-backup` จะปฏิเสธถ้าไม่มีวลีรหัสผ่าน และเข้ารหัสด้วย age
- **ตัวกั้นแบ็กเอนด์:** `keystore-restore` ปฏิเสธด้วย `ERR_KS_BACKEND_MISMATCH` เมื่อแบ็กเอนด์ปัจจุบัน (ดู `keystore-info`) ต่างจากที่บันทึกไว้ตอนสำรอง เพราะคีย์จะถอดรหัสไม่ได้ภายใต้รากของ KeyMint ที่ต่างกัน
- **การล็อกหน้าจอ:** keystore ยังเก็บคีย์ที่อยู่เบื้องหลังการล็อกหน้าจอด้วย การสลับทั้งหมดจะเกิดขึ้นเฉพาะเมื่อคีย์นั้นในวอลต์ตรงกับบนอุปกรณ์ โดยตรวจตอนเรียกใช้และตรวจอีกครั้งตอนบูต
- **ย้อนกลับได้ + ใช้ตอนบูต:** ก่อนที่อะไรจะเปลี่ยน มันถ่ายสแนปช็อต keystore ปัจจุบันไปที่ `.keystore_rollback/` (ไม่ถูกลบอัตโนมัติ), ตรวจว่าฐานข้อมูลที่จัดเตรียมไว้เปิดได้ (`PRAGMA integrity_check`), และตั้งการสลับที่ `post-fs-data.sh` จะใช้ในการบูตครั้งถัดไป ก่อนที่ keystore2 จะเปิดฐานข้อมูล (การเขียนทับแบบสดจะทำให้มันเสียหาย) การดำเนินการจบด้วย `WARN_KS_REBOOT` รีบูตเพื่อใช้งาน
  หากข้อมูลสำรองถูกเข้ารหัส สแนปช็อตสำหรับย้อนกลับจะถูกเข้ารหัสด้วยวลีรหัสผ่านเดียวกัน
- **สแนปช็อตป้องกันเชิงรุก:** `keystore-safeguard` (รันตอนบูตโดย `service.sh`, เลือกไม่ใช้ผ่านคอนฟิก `keystore_safeguard=false`) เก็บสแนปช็อตที่รู้ว่าดี ภายในเครื่อง เฉพาะ root เก็บล่าสุด N ชุด ขจัดซ้ำด้วย sha ดังนั้นความผิดพลาดที่เกิดขึ้นนอก VDBackup (การสลับแบ็กเอนด์) สามารถย้อนกลับได้ผ่าน `keystore-safeguard-restore` โดยไม่ต้องทำการสำรองวอลต์ด้วยมือไว้ก่อน หลักการเดียวกับสำเนาความปลอดภัย `.bak` ของ `ssaid`/`packages.xml` ที่ `xml_edit` เขียนไว้แล้วก่อนการแก้ไข system-XML ทุกครั้ง

### `update-check`

`update-check` รายงานว่ามีการเผยแพร่เวอร์ชันใหม่กว่าของโมดูลหรือไม่ เพื่อให้ agent (หรือ WebUI)
แสดงได้ มันเป็น **read verb ที่กู้คืนทันที**: มัน**ไม่ใช่** detached จึงไม่มี `opid` ให้ poll
WebUI เรียกมันจาก **ตรวจหาการอัปเดต** และเรียกเองเมื่อเปิดขึ้นมา มากสุดชั่วโมงละครั้ง มันดึง manifest
การอัปเดตที่เผยแพร่ของโมดูล (URL `updateJson` จาก `module.prop`) ด้วย `curl` ที่มาพร้อมกัน หรือ `rclone`
เมื่อ `curl` ล้มเหลว ผ่านคำขอ HTTP ฝั่ง root ซึ่งทำงานนอก WebView จึงไม่อยู่ภายใต้ CSP ของ WebUI
แล้วเปรียบเทียบ `versionCode` ที่เผยแพร่กับที่ติดตั้งอยู่ อาร์กิวเมนต์เดียวที่รับคือ `timeout`
แบบไม่บังคับ มีหน่วยเป็นวินาที (ค่าเริ่มต้น 20)

เมื่อสำเร็จจะกู้คืน:

| ฟิลด์ | ชนิด | ความหมาย |
|-------|------|----------|
| `ok` | bool | `true` |
| `current_version` | string | versionName ที่ติดตั้ง |
| `current_code` | int | versionCode ที่ติดตั้ง |
| `latest_version` | string | versionName ที่เผยแพร่ |
| `latest_code` | int | versionCode ที่เผยแพร่ |
| `update_available` | bool | `true` เมื่อ `latest_code` มากกว่า `current_code` |
| `zipUrl` | string | URL ของ zip ที่เผยแพร่ |
| `changelog` | string | URL ของ changelog ที่เผยแพร่ |
| `notes` | string | บันทึกการเผยแพร่ |

หากไม่มี URL `updateJson` คำขอเครือข่ายล้มเหลว หรือ parse manifest ไม่ได้ มันจะกู้คืน
`{"ok":false,"code":"ERR_UPDATE_CHECK"}`

`update-check` เพียง **รายงาน** ความพร้อมใช้งานและบันทึกการเผยแพร่เท่านั้น ส่วนการอัปเดตจริงทำโดย
ตัวอัปเดตของโมดูลเอง (แท็บ **อัปเดต**) หรือโดยตัวจัดการ root ของคุณ (KernelSU / APatch / Magisk)
ผ่าน `updateJson` ของโมดูล ไม่ใช่โดย verb นี้

## ราวกันภัยที่ agent ของคุณต้องเคารพ

- **`ssaid` เป็น opt-in อย่างเคร่งครัด (ค่าเริ่มต้นปิด)** มันสำรอง/กู้คืน ANDROID_ID ของอุปกรณ์
  โดยการเขียนทับไฟล์ระบบ การ restore จะมีผลหลังรีบูตเท่านั้น และไฟล์เดิมจะถูกบันทึกไว้ก่อนเสมอ
  เพื่อการย้อนกลับ ส่ง `"ssaid": true` เฉพาะเมื่อผู้ใช้ร้องขอโดยตรงและตั้งใจเท่านั้น
  ไม่เคยทำโดยปริยาย
- **การกระทำที่เปลี่ยนแปลงข้อมูล (restore, delete, import) เป็นการทำลายข้อมูล** และถูกบันทึกลงใน
  audit trail ในเครื่อง (`logs/audit.jsonl`) การ restore เป็นไปอย่างซื่อตรง (ล้างแล้วจึงแตกไฟล์)
  จึงย้อนแอปกลับไปสู่สถานะที่ตรงเป๊ะของ backup นั้น จงยืนยันเจตนาก่อนเรียกใช้มัน
- **`system_settings` เป็น opt-in และทำลายข้อมูล เหมือน `ssaid` ทุกประการ** การกู้คืนมันจะเขียนทับ
  การตั้งค่าระดับทั้งอุปกรณ์ จงส่งมันเฉพาะเมื่อผู้ใช้ร้องขอโดยตรง มันถูกกั้นด้วยความยินยอมที่ชัดแจ้งและถูกบันทึกใน
  audit trail
- **การกู้คืนเป็นแบบ idempotent** การกู้คืน provider แบบดิบ (messages/contacts/wifi/bluetooth/
  calendar) จะ **แทนที่** ไม่ใช่ผสาน ข้อมูล provider ถูกล้างและ archive ถูกแตกทับลงไป ดังนั้น
  การกู้คืน backup เดิมซ้ำจึงไม่สามารถสร้างแถวซ้ำได้ ส่วน `dns` และ `system_settings` ถูกนำกลับมาใช้ด้วย
  `settings put` แบบ idempotent
- **การแตก archive มีการป้องกัน path traversal** การ restore รันเป็น root ดังนั้นแต่ละ archive (restore,
  import, special-restore, path-restore) จะถูกตรวจก่อนแตกไฟล์และก่อนล้างข้อมูลที่จะถูกแทนที่: archive
  ที่สมาชิกใช้พาธสัมบูรณ์หรือมี `..` จะถูกปฏิเสธด้วย `ERR_UNSAFE_ARCHIVE` archive ที่ถูกดัดแปลงไม่มีวันหลุดออก
  จากไดเรกทอรีเป้าหมายได้
- **ห้ามลดทอน** การคงรักษา (SELinux/uid/gid/modes/xattr) หรือกฎของ APK (APK จะถูกบีบอัดเสมอ
  ไม่เคยเข้ารหัสเว้นแต่ตั้ง `encrypt_apk`)
- จงถือเอาเอาต์พุต JSON เป็นแหล่งความจริง ตรวจ `ok`/`code`, poll `progress`,
  และแสดงรหัส `ERR_*` ออกมาแทนที่จะเดา

ดู [ARCHITECTURE.md](ARCHITECTURE.md) และ
[FILE-STRUCTURE.md](FILE-STRUCTURE.md) สำหรับรายละเอียดภายใน

<!-- doc-footer -->

---

> _เอกสารนี้สร้างขึ้นด้วย Claude (Anthropic) และดูแลโดย VD171 ยินดีรับการแก้ไขและการปรับปรุง ดู [CONTRIBUTING.md](CONTRIBUTING.md)_
