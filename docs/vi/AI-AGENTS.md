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

> **Languages:** [English](../AI-AGENTS.md) · [العربية](../ar/AI-AGENTS.md) · [Čeština](../cs/AI-AGENTS.md) · [Deutsch](../de/AI-AGENTS.md) · [Español](../es/AI-AGENTS.md) · [فارسی](../fa/AI-AGENTS.md) · [Français](../fr/AI-AGENTS.md) · [हिन्दी](../hi/AI-AGENTS.md) · [Bahasa Indonesia](../id/AI-AGENTS.md) · [Italiano](../it/AI-AGENTS.md) · [日本語](../ja/AI-AGENTS.md) · [한국어](../ko/AI-AGENTS.md) · [Nederlands](../nl/AI-AGENTS.md) · [Polski](../pl/AI-AGENTS.md) · [Português](../pt/AI-AGENTS.md) · [Русский](../ru/AI-AGENTS.md) · [Svenska](../sv/AI-AGENTS.md) · [ไทย](../th/AI-AGENTS.md) · [Türkçe](../tr/AI-AGENTS.md) · [Українська](../uk/AI-AGENTS.md) · Tiếng Việt · [中文](../zh/AI-AGENTS.md)

---

# Điều khiển VDBackup từ một tác nhân AI

VDBackup được xây dựng để một trợ lý hoặc tác nhân AI có thể quản trị **mọi** nội dung và
hành động của mô-đun theo kiểu headless, giống như cách một người làm qua WebUI. WebUI chỉ
là một trong các máy khách của một API JSON nhỏ, tác nhân của bạn là một máy khách khác. Hãy
dùng API, đừng quét (scrape) WebUI.

## Giao kèo

Mọi thứ đều đi qua một điểm vào duy nhất, chạy với quyền root trên thiết bị:

```
sh /data/adb/modules/vdbackup/scripts/helper.sh <verb> <base64(JSON-args)>
```

- Các đối số là một đối tượng JSON duy nhất, **được mã hóa base64**, truyền vào như một token argv.
- Lệnh in ra **một đối tượng JSON** trên stdout: `{"ok":true,...}` hoặc
  `{"ok":false,"code":"ERR_...","message":"..."}`. Hãy phân tích nó, đừng bao giờ quét văn bản.
- Các thao tác dài (`backup`, `restore`, `import` và mọi verb khác mà bảng bên dưới cho thấy trả về `{ok,opid}`)
  trả lời `{"ok":true,"opid":"..."}` ngay lập tức và chạy **tách rời (detached)** (chúng sống sót khi trình
  gọi/WebUI biến mất). Hãy thăm dò tiến trình của chúng, chúng chưa xong khi lệnh trả về.
- `progress` và `cancel` nhận **base64 của chuỗi opid thô**, không phải một đối tượng JSON.
- Một lần khôi phục đã hoàn tất có thể mang theo một `warn` không nghiêm trọng bên cạnh `ok:true`: `WARN_KEYSTORE_SECRETS` (một khóa KeyStore hoặc tài khoản nào đó của ứng dụng không thể đưa trở lại, người dùng có thể cần đăng nhập lại) hoặc `WARN_KEYSTORE_BACKEND_CHANGED` (backend KeyStore/KeyMint đã thay đổi kể từ bản sao lưu, nên các bí mật đó chắc chắn đã mất). Hãy nêu rõ nó ra, đừng coi nó là một thất bại. `WARN_ACCESS_NOT_RESTORED` nghĩa là ứng dụng đã trở lại, nhưng Android từ chối trả lại quyền truy cập thông báo hoặc trợ năng, nên người dùng phải bật lại.
- Mọi thao tác đều kết thúc bằng một kết quả. Thao tác bị hủy kết thúc với `done:true`, `ok:false` và
  `ERR_CANCELLED`, còn thao tác có worker bị chết (chẳng hạn bị hệ thống buộc dừng) kết thúc với
  `ERR_WORKER_DIED`.

Một trình trợ giúp nhỏ cho shell của bạn:

```sh
b64() { printf '%s' "$1" | base64 -w0; }
H=/data/adb/modules/vdbackup/scripts/helper.sh
sh "$H" backup "$(b64 '{"package":"com.example.app","mode":"full"}')"
```

Để điều khiển nó từ một máy trạm, hãy chạy lệnh đó qua kênh root thông thường của bạn tới
thiết bị (adb shell với quyền root, hoặc một thiết lập SSH-to-root). Mô-đun đi kèm các tệp nhị
phân đóng gói sẵn, nên sau khi cài đặt nó **không cần internet** cho backup/restore cục bộ, chỉ
các đích đám mây (`rclone`/`restic`/ssh) mới nói chuyện với mạng.

## Các động từ

| Động từ | Đối số (JSON) | Trả về |
|------|-------------|---------|
| `ping` | `{}` | `{ok,version,abi,crypto_ok}` (`crypto_ok` = có đủ các công cụ mà việc mã hóa bằng cụm mật khẩu cần) |
| `overview` | `{user?}` | `{ok:true,apps,instances,path_backups,jobs,backups_size,free,total}` số đếm (kích thước theo byte): ứng dụng có bản sao lưu, tổng số thực thể bản sao lưu, bản sao lưu đường dẫn độc lập, công việc đã lập lịch, tổng kích thước bản sao lưu, và dung lượng trống/tổng của hệ thống tệp bản sao lưu. Không tách rời, trả về ngay lập tức, được dùng bởi tổng quan trang chủ của WebUI. |
| `config-get` | `{}` | đối tượng config thô, không có lớp bọc `ok` (`{}` khi chưa lưu gì) |
| `config-set` | đối tượng config, hoặc chỉ những khóa cần thay đổi | `{ok,saved}` hợp nhất vào config đã lưu, nên các khóa bạn bỏ qua được giữ nguyên. Các danh sách và các ánh xạ theo ứng dụng `app_items`, `app_tags` và `app_note` được thay thế nguyên khối, nên hãy gửi chúng đầy đủ: mục nào bạn bỏ sót sẽ bị xóa |
| `keygen` | `{}` | `{ok,created,public}` hoặc `{ok,exists,public}` tạo cặp khóa `age` của thiết bị, vốn chỉ niêm phong phần liệt kê trên thiết bị của các bản sao lưu đã mã hóa. Bản thân các bản sao lưu được mã hóa bằng cụm mật khẩu, và cặp khóa này tự được tạo khi cần đến lần đầu |
| `list-apps` | `{user?}` | `{ok,source,apps:[{package,label,system,versionCode}]}`. Khi trình trợ giúp framework không khả dụng (`source:"shell"`), mỗi mục chỉ là `{package,base}` |
| `installed-packages` | `{}` | `{ok,packages}` tên các gói được cài cho bất kỳ người dùng Android nào, trong một lần gọi nhanh. Nếu không đọc được một danh sách nào đó, toàn bộ lần gọi sẽ thất bại |
| `icon` | `{package,user?,vc?}` | `{ok,package,icon}` (base64 PNG, lưu đệm theo package+`vc`) |
| `backup` | xem bên dưới | `{ok,opid}` (tách rời) |
| `restore` | xem bên dưới | `{ok,opid}` (tách rời) |
| `import` | `{from,ref,password,salt,user}` | `{ok,opid}` (tách rời) |
| `import-scan` | `{from,path}` | `{ok,from,backups:[...]}` |
| `progress` | base64(opid) | `progress-<opid>.json` trực tiếp |
| `cancel` | base64(opid) | `{ok,cancelled}` |
| `list-ops` | `{}` | `{ok,ops:[...]}` (gắn lại sau khi kết nối lại) |
| `icons` | `{user?,items:[{package,vc}]}` | `{ok,icons:{<package>:<b64>}}` là `icon` theo lô, các gói không có biểu tượng bị bỏ ra ngoài |
| `list-backups` | `{package?,user?}` | `{ok,backups:[{ref,package,label,versionName,versionCode,created_at,mode,note,tags,pinned,encrypted,locked,items}]}` (`encrypted` = siêu dữ liệu được niêm phong, `locked` = đã mã hóa và thiết bị này không thể đọc ngay cả stub liệt kê, ví dụ một bản sao lưu từ thiết bị khác, nó vẫn khôi phục được bằng cụm mật khẩu). Một mục Mirror còn mang `dest`. `keystore_secrets` và `keystore_backend` cho biết ứng dụng có giữ bí mật KeyStore hay không và trên backend nào |
| `backup-index` | `{user?}` | `{ok,index:{<package>:<versionCode>}}` một ánh xạ nhanh versionCode-mới-nhất-theo-gói cho badge và bộ lọc của tab Ứng dụng, không tốn chi phí của một `list-backups` đầy đủ, một mirror (không có versionCode trong tên thư mục) ánh xạ về `0`, mà UI xem như đã sao lưu, không bao giờ là một phiên bản cũ |
| `note-set` | `{ref,note?,tags?}` | `{ok}` đặt hoặc xóa tên tùy chỉnh của một bản sao lưu (`note`) và các `tags` tự do, được lưu trong một tệp đi kèm di chuyển cùng bản sao lưu, có thể tìm kiếm từ `list-backups`. `ref` phải nằm trong kho nội bộ hoặc một đích cục bộ đã cấu hình |
| `pin-set` | `{ref,pinned}` | `{ok,pinned}` ghim hoặc bỏ ghim một bản sao lưu để việc lưu giữ (`prune`) không bao giờ xóa nó, một dấu `.pinned` trong thư mục bản sao lưu đi theo nó khi xuất/nhập, cùng các quy tắc `ref` như `note-set` |
| `list-users` | `{}` | `{ok,users:[{id,name}]}` người dùng Android của thiết bị (đa người dùng). |
| `list-dirs` | `{path, files?}` | `{ok,path,parent,dirs:[...],files?:[...]}` thư mục con của một đường dẫn (bộ chọn tệp/thư mục), truyền `files:true` để liệt kê cả các tệp, cho các ô nhập chọn một tệp. |
| `make-dir` | `{path, name}` | `{ok,path}` tạo một thư mục con trong một đường dẫn lưu trữ (hành động Thư mục mới của bộ chọn), giới hạn trong lưu trữ, từ chối một tên có dấu gạch chéo. |
| `path-list` | `{user?}` | `{ok,backups:[{ref,source,created_at,encryption,compression,encrypted,locked}]}` các bản sao lưu thư mục/tệp độc lập. |
| `provenance` | `{}` | tệp kê khai kiểm toán các nhị phân đi kèm (`PROVENANCE.json`). |
| `backup-info` | `{ref,password?}` | `{ok,...}` toàn bộ chi tiết của một bản sao lưu (phiên bản, nguồn cài đặt, trạng thái, ngày, chế độ, kích thước, mục, số lượng quyền, thiết bị, `keystore_secrets`, `keystore_backend`). Với một bản sao lưu đã mã hóa, nó trả về `encrypted:true`, `unlocked:false` và chỉ các trường mức stub. Truyền cụm mật khẩu qua `password` để đọc phần chi tiết đã niêm phong mà không cần khôi phục (`unlocked:true`, hoặc `ERR_CRYPTO_PASS` khi nó sai). `keystore_secrets` = ứng dụng giữ các bí mật sau một khóa Android KeyStore mà không bản sao lưu nào có thể mang theo, `keystore_backend` = chữ ký của backend KeyStore/KeyMint tại thời điểm sao lưu |
| `keystore-info` | `{}` | `{ok,backend}` chữ ký của backend KeyStore/KeyMint đang hoạt động (ví dụ `teesim:77+trickystore`, hoặc `stock`). Việc đổi backend làm vô hiệu mọi khóa được tạo dưới cái cũ, nên các ứng dụng có bí mật dựa trên KeyStore (các lần đăng nhập) bị đăng xuất, dùng cái này để cho người dùng thấy các bí mật đó phụ thuộc vào điều gì. |
| `backup-icon` | `{ref}` | `{ok,icon}` PNG base64 từ manifest (hoạt động cả khi ứng dụng đã bị gỡ cài đặt) |
| `backup-icons` | `{refs:[...]}` | `{ok,icons:{<ref>:<b64 or "">}}` `backup-icon` theo lô, `""` = không có biểu tượng, các ref không xác định bị bỏ qua |
| `delete-backup` | `{ref,force?}` | `{ok,deleted}` (ref phải nằm dưới thư mục backups). Từ chối với `ERR_BASE_IN_USE` nếu có bản sao lưu vi sai dựa trên nó, `force:true` vẫn xóa. |
| `prune` | `{package,user?,keep}` | `{ok,pruned:[...]}` giữ N bản mới nhất của một gói. Chỉ hoạt động trên kho nội bộ: các bản sao lưu nằm ở một đích cục bộ khác hoặc trên remote không bao giờ bị tỉa. Các bản đã ghim, và một bản Full mà một bản Vi sai còn cần, luôn được giữ lại |
| `integrity-sweep` | `{user?}` | `{ok,opid}` (tách rời) kiểm tra lại mọi bản sao lưu ứng dụng Full và Vi sai đã lưu, cùng các bản sao lưu đặc biệt, thư mục, /data/adb và kho KeyStore, trong kho nội bộ và ở các đích cục bộ. Một bản sao lưu dạng văn bản thuần được băm lại các archive để đối chiếu với các checksum đã ghi lúc tạo, còn các APK của nó, vốn không có checksum ghi lại, được kiểm tra xem có hỏng không. Một bản đã mã hóa (không có cụm mật khẩu) được kiểm tra xem có tệp rỗng không, và có thiếu archive dữ liệu không nếu chính thiết bị này đã tạo ra nó. Mirror không được bao gồm. Chỉ đọc, luôn kết thúc ok, kết quả đếm nằm trong `sweep_result.json`, đọc nó bằng `sweep-result` |
| `sweep-result` | `{}` | `{ok,result}` kết quả đếm của lần quét toàn vẹn gần nhất (`{checked,ok,failed:[{package,backup,problem}]}`), hoặc `result:null` nếu chưa lần nào chạy |
| `log-read` | `{limit?}` | `{ok,entries:[...]}` nhật ký kiểm toán, mới nhất trước |
| `log-export` | `{user?}` | `{ok:true,path}` (đường dẫn tuyệt đối của một tệp `.txt` được ghi dưới thư mục bản sao lưu) hoặc `{ok:false,code:"ERR_LOG_EXPORT"}`. Ghi một tiêu đề bản dựng/thiết bị, 200 mục hoạt động gần nhất cùng các nhật ký thao tác và ảnh chụp tiến trình gần đây nhất vào một tệp văn bản duy nhất mà người dùng thấy được, dùng cho báo cáo lỗi. Tên ứng dụng, đích đến và đường dẫn được che đi. Không tách rời, trả về ngay lập tức. |
| `log-clear` | `{}` | `{ok,cleared}` xóa sạch nhật ký hoạt động (`audit.jsonl`), giữ lại một dấu duy nhất ghi lại việc xóa và thời điểm, nên chính việc xóa cũng có thể kiểm toán |
| `special-categories` | `{user?}` | `{ok,categories:[{id,available}]}` (messages/rcs/contacts/wifi/bluetooth/calendar/wallpaper/dns/system_settings, mục cuối còn được đánh dấu `opt_in`) |
| `special-backup` | `{categories,compression?,encrypt_data?,password?,portable?,system_settings?,dest?,user?}` | `{ok,opid}` sao lưu toàn hệ thống (tách rời). `dest` có thể là một đích cục bộ như thẻ SD, một đích đám mây bị từ chối với `ERR_DEST_INCOMPAT` và một ổ tháo rời chưa được gắn bị từ chối với `ERR_DEST_AUTH`. Hạng mục `system_settings` còn cần `system_settings:true`, xem bên dưới |
| `special-restore` | `{ref,confirm:true,categories?,password?,system_settings?,user?}` | `{ok,opid}` (cần khởi động lại, `confirm` canh gác nó). Khôi phục về người dùng mà bản sao lưu được tạo cho, `user` chỉ được dùng khi bản sao lưu không ghi lại người dùng nào |
| `special-list` | `{user?,dest?}` | `{ok,backups:[{ref,created_at,categories,encrypted,locked}]}` của kho nội bộ, hoặc của đích cục bộ nêu trong `dest` |
| `special-import` | `{ref,categories?,password?,user?}` | `{ok,opid}` (tách rời) HỢP NHẤT liên-thiết-bị các tệp đồng hành `sms`/`calls`/`calendar` của một bản sao lưu đặc biệt (nội bộ hoặc trên một đích cục bộ) vào các provider đang hoạt động qua `content insert`, mang tính cộng thêm nên nó có thể làm trùng lặp các hàng. Một hàng mà văn bản có dấu ngắt dòng, hoặc bị provider từ chối, sẽ bị bỏ qua và được đếm. `contacts` chỉ đưa vào nhật ký cuộc gọi, còn các mục danh bạ và `rcs` không được hỗ trợ và được báo cáo như vậy, kết quả đếm theo từng loại nằm trong `import_result.json`, đọc nó bằng `import-result` |
| `import-result` | `{}` | `{ok,result}` kết quả đếm của lần special-import liên-thiết-bị gần nhất (`{imported:[{category,status,count,skipped}]}`, trong đó `status` là `imported`, `locked`, `unsupported` hoặc `no_calendar`), hoặc `result:null` nếu chưa lần nào chạy |
| `path-backup` | `{path,compression?,encrypt_data?,password?,dest?,user?}` | `{ok,opid}` sao lưu bất kỳ đường dẫn tuyệt đối nào thành `tar.zst`+`manifest.json` dưới `.paths/` (tách rời). Nó được mã hóa khi `encrypt_data` là true hoặc khi có gửi `password` |
| `path-restore` | `{ref,confirm:true,password?}` | `{ok,opid}` khôi phục một bản sao lưu đường dẫn về vị trí gốc của nó (`confirm` canh gác nó, tách rời) |
| `adb-list` | `{path?}` | `{ok,path,entries:[{name,type,size,has_children}]}` một cấp lười của cây /data/adb (mặc định `/data/adb`), cho bộ chọn. |
| `adb-du` | `{path}` | `{ok,path,size}` kích thước byte đệ quy của một cây con /data/adb, theo yêu cầu. |
| `adb-backup` | `{paths?,exclude?,compression?,encrypt_data?,password?,dest?}` | `{ok,opid}` sao lưu /data/adb, toàn bộ (bỏ `paths`) hoặc các sub-path đã chọn, với độ trung thực SELinux/chủ sở hữu theo từng tệp, dưới `.adb/` (tách rời) |
| `adb-restore` | `{ref,paths?,confirm:true,password?}` | `{ok,opid}` khôi phục một bản sao lưu /data/adb ĐÈ LÊN cây đang hoạt động, toàn bộ hoặc các sub-path đã chọn, giữ nguyên ngữ cảnh của từng tệp (không bao giờ dùng chcon toàn cục), `confirm` canh gác nó (tách rời) |
| `adb-backups` | `{}` | `{ok,backups:[{ref,created_at,mode,paths,encryption,encrypted,locked}]}` các bản sao lưu hệ thống tệp /data/adb. |
| `adb-index` | `{ref,password?}` | `{ok,lines:[...]}` danh sách tệp chi tiết đã lưu của một bản sao lưu, cho bộ chọn cây khôi phục. Một bản sao lưu đã mã hóa niêm phong cả danh sách này, nên cần có `password`. |
| `keystore-backup` | `{password}` | `{ok,opid}` ảnh chụp KeyStore của thiết bị (`/data/misc/keystore`) + crypto của backend KeyMint đang hoạt động như một khối, LUÔN được mã hóa bằng cụm mật khẩu (vật liệu khóa thô), dưới `.keystore/` (tách rời). Vật liệu khôi phục thiết bị để các lần đăng nhập ứng dụng gắn với KeyStore sống sót qua một lần xóa sạch. |
| `keystore-restore` | `{ref,confirm:true,password}` | `{ok,opid}` khôi phục một kho. Từ chối với `ERR_KS_BACKEND_MISMATCH` nếu backend đã thay đổi (khóa sẽ không giải mã được), chụp nhanh keystore hiện tại để hoàn tác, và áp dụng việc hoán đổi ở lần khởi động lại TIẾP THEO (post-fs-data, trước khi keystore2 mở cơ sở dữ liệu). Kết thúc với `WARN_KS_REBOOT`. Với một khóa màn hình hoặc bản cài đặt khác, chỉ khóa của các ứng dụng đã cài được đưa trở lại, ngay khi hệ thống đang chạy, và nó kết thúc với `WARN_KS_APPS`, hoặc `ERR_KS_OTHER_LOCK` khi kho không cho biết được các ứng dụng. `confirm` kiểm soát nó (tách rời). |
| `keystore-backups` | `{}` | `{ok,backend,backups:[{ref,created_at,keystore_backend,sha256}]}` các bản sao lưu kho cục bộ + backend đang chạy bây giờ. |
| `keystore-safeguard` | `{}` | `{ok,saved\|skipped}` tạo một ảnh chụp đã-biết-tốt chủ động, cục bộ, chỉ-root, giữ-N-mới-nhất của keystore (+ crypto của backend), khử trùng lặp theo sha. Chạy khi khởi động bởi `service.sh`, tắt qua config `keystore_safeguard=false`, độ sâu qua `keystore_safeguard_keep` (mặc định 3). |
| `keystore-safeguards` | `{}` | `{ok,backend,safeguards:[{ref,ts,backend,size}]}` các bản bảo vệ chủ động (mới nhất trước). |
| `keystore-safeguard-restore` | `{ref,confirm:true}` | `{ok,opid}` khôi phục một bản bảo vệ (cùng cổng backend + hoàn tác + áp-dụng-khi-khởi-động như `keystore-restore`). Kết thúc với `WARN_KS_REBOOT` (tách rời). |
| `keystore-app-check` | `{package,user?}` | `{ok,keystore}` kiểm tra trước chỉ đọc: liệu một ứng dụng đã cài có giữ bí mật dựa trên KeyStore hay không (một dấu `shared_prefs` hoặc một khóa `keystore2` cho uid của nó), để hộp thoại sao lưu có thể cảnh báo trước khi sao lưu, không chỉ trong chi tiết của bản sao lưu sau đó. |
| `sysmount-status` | `{}` | `{ok,nomount,nm,ksu,live_capable,metamodule}` (`metamodule` = metamodule gắn kết đang hoạt động, rỗng khi không tìm thấy) |
| `sysmount-add` / `sysmount-del` / `sysmount-list` | `{package,priv?,force?}` | gắn một ứng dụng đã cài làm ứng dụng hệ thống (mô-đun con systemless, trực tiếp qua NoMount, nếu không thì ở lần khởi động kế tiếp), `priv:true` phục vụ nó từ `/system/priv-app` và tự động ghi danh sách cho phép privapp-permissions của nó. `sysmount-add` trả về `{ok,package,location,live,reboot_needed,install_source,install_source_opid,privapp_perms,hide_hint}` và cũng xóa nguồn cài đặt đã ghi của ứng dụng. Trả về `ERR_SYSMOUNT_BUSY` khi một thay đổi gắn kết khác đang chạy, và `ERR_ALREADY_MOUNTED` (kèm `by` và `sub`) khi gói đã được gắn trong vùng chứa dùng chung, truyền `force:true` để thay thế nó. `sysmount-del` gỡ một gắn kết và, khi đó là cái cuối cùng, tự hủy vùng chứa gắn kết đã rỗng (`container_removed:true`) (`sysmount-list`: `{ok,mounts:[{package,sub}]}`) |
| `sysmount-verify` | `{package?}` | `{ok,verifies:[{package,sub,ctx_ok,mounted_system,reboot_pending,healthy}]}` tình trạng của mỗi lần gắn (tất cả, hoặc một): `ctx_ok` là nhãn SELinux `system_file` mà PMS cần, `mounted_system` là liệu PMS đã phục vụ nó từ `/system` hay chưa, `reboot_pending` là đang chờ khởi động lại. Nguồn cài đặt (dấu hiệu nhận biết) được kiểm tra bởi `install-source-status` |
| `sysmount-gc` | `{}` | `{ok,container_removed}` tự chữa lành: xóa container gắn nếu không còn lần gắn nào (ví dụ người dùng đã xóa các ứng dụng đã gắn bằng tay). Chạy khi khởi động và có thể gọi từ UI |
| `hma-status` | `{packages:[...]}` | `{ok,hma_installed,config,results:[{package,hidden}]}` chỉ đọc: các gói đã cho có được cấu hình để ẩn trong HMA-OSS không? Một gói là `hidden` nếu nó nằm trong `appList` của một mẫu danh sách đen hoặc bất kỳ `extraAppList` theo từng mục tiêu nào của cấu hình trực tiếp. Không bao giờ thay đổi HMA-OSS (việc ẩn vẫn là nhiệm vụ của người dùng), dùng để xác minh và nhắc nhở, không phải để hành động |
| `sysmount-migrate` | `{}` | `{ok,migrated}` một lần, idempotent: chuyển các lần gắn từ mô-đun theo từng công cụ cũ sang mô-đun đội tàu dùng chung `vdsysmount` (cả hai mô-đun VD đều gắn ở đây). Các chuyển tiếp NoMount có hiệu lực trực tiếp, một metamodule overlay có hiệu lực ở lần khởi động kế tiếp (mô-đun cũ được đánh dấu để gỡ bỏ). Chạy khi khởi động |
| `sysmount-apk` | `{apk,splits?,priv?,package?,force?}` | gắn một tệp APK được tải ngoài trực tiếp làm ứng dụng hệ thống mà không cần cài đặt nó trước (`splits` là một mảng các đường dẫn split-APK được gắn bên cạnh bản gốc, `force:true` thay thế một lần gắn hiện có, nếu không thì trả về `ERR_ALREADY_MOUNTED` kèm `by` và `sub`) (không pm-install, không mục /data), một lần gắn mới không ghi nguồn cài đặt, nên nó trông như được tích hợp sẵn, `priv:true` phục vụ nó từ `/system/priv-app` nhưng KHÔNG tự động tạo danh sách cho phép privapp-permissions (gói không được cài đặt trước), thư mục gắn được đặt tên theo `package` khi được cung cấp, nếu không thì theo tên cơ sở của APK. Trả về `{ok,folder,location,live,reboot_needed,privapp_autogen,hide_hint}`, `hide_hint` yêu cầu UI đề xuất ẩn ứng dụng hệ thống mới bằng HMA-OSS và đường dẫn gắn của nó bằng SUSFS |
| `install-source-status` | `{package}` | `{ok,installer,initiating,originating,package_source,system,system_mounted,is_tell}` nguồn cài đặt trực tiếp của một ứng dụng và liệu nó có phải là một dấu hiệu nhận biết (tell) hay không (một ứng dụng hệ thống vẫn còn mang một trình cài đặt từ cửa hàng), chỉ đọc, giống nhau cho mọi người dùng |
| `install-source` | `{package,mode:"clear"\|"store",installer?}` | `{ok,opid}` đặt hoặc xóa nguồn cài đặt đã ghi của một ứng dụng đã cài (detached). `clear` làm cho nó trông như một ứng dụng hệ thống, `store` đặt trình cài đặt và gói khởi tạo thành Play Store. Cơ sở dữ liệu gói được sao lưu trước tiên, áp dụng sau khi khởi động lại |
| `verifier-health` | `{}` | `{ok,package_verifier_enable,user_consent,adb_installs,is_tell}` báo cáo chỉ-đọc về các cài đặt verifier lúc cài đặt, `is_tell` là true khi núm `package_verifier_enable` cũ hiện diện và không phải `1` (một dấu hiệu nhận diện mà một bản dựng cũ có thể để lại), có thể dọn về trạng thái vắng-mặt-như-nguyên-gốc |
| `verifier-clean` | `{}` | `{ok,cleaned}` chỉ do người dùng kích hoạt (không bao giờ tự động): xóa cài đặt `package_verifier_enable` cũ còn sót để nó trở về vắng-mặt-như-nguyên-gốc, các núm hiện đại được để nguyên |
| `companion-status` / `companion-install` | `{}` | trạng thái ứng dụng đồng hành Google Drive `{ok,installed,bundled,versionCode}` / cài đặt theo yêu cầu `{ok,installed,hma}` |
| `telegram-check` | `{}` | `{ok,is_auth}` trạng thái phiên Telegram, kèm tài khoản và kênh khi đã đăng nhập. `is_auth:true` nghĩa là đã đăng nhập, chỉ riêng `ok:true` thì chưa |
| `telegram-send-code` / `telegram-sign-in` | `{phone}` / `{phone,code,password?}` | đăng nhập Telegram, `sign-in` trả về `2FA_REQUIRED` nếu tài khoản có 2FA và thiếu `password` |
| `telegram-logout` | `{}` | `{ok,loggedout}`, xóa phiên Telegram |
| `telegram-list` | `{}` | `{ok,backups:[{message_id,name,size,date}]}`, các bản sao lưu được lưu trong kênh Telegram (tên có dạng `<pkg>__<ts>_<vc>.vdb.tar`) |
| `telegram-pull` | `{message_id,name,user?}` | `{ok,opid}` tải một bản sao lưu từ Telegram về bộ nhớ cục bộ (detached), rồi khôi phục qua luồng `restore` thông thường |
| `telegram-delete` | `{message_id}` | `{ok,deleted:[...]}` xóa một bản sao lưu khỏi kênh Telegram theo `message_id` (hàng loạt: ngăn bằng dấu phẩy) |
| `rclone-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,rref,package,tsvc,kind?,name?}]}`, các bản sao lưu Full chỉ lưu trên remote tại một đích rclone (`dest` là id đích, `rref` là `<pkg>/<ts_vc>`). Một Mirror ở đó đi kèm `mode:"mirror"`, `user` của nó, và tên gói làm `rref`. Một đích chưa có bản sao lưu nào trả về danh sách rỗng, một đích bị lỗi trả về `ERR_DEST_UNREACH`, `ERR_DEST_TIMEOUT`, `ERR_DEST_AUTH` (đăng nhập bị từ chối), `ERR_DEST_DENIED` hoặc `ERR_DEST_PATH`. `timeout` tính bằng giây (mặc định 30) |
| `rclone-pull` | `{dest,rref,user?}` | `{ok,opid}` tải một bản sao lưu rclone chỉ lưu trên remote về bộ nhớ cục bộ (detached), rồi khôi phục qua luồng `restore` thông thường |
| `rclone-delete` | `{dest,rref}` | `{ok,deleted}` xóa một bản sao lưu khỏi một remote rclone, `rref` phải chính xác là `<pkg>/<ts_vc>`. Để xóa một Mirror, hãy gửi `{dest,rref:"<pkg>",mode:"mirror",user?}` |
| `snapshot-list` | `{dest,timeout?}` | `{ok,dest,backups:[{dest,snapshot,sid,package,tsvc,host,user,size}]}` các snapshot restic mà công cụ này đã tạo trên một đích restic (`dest` là id của đích, `snapshot` là id ngắn của restic, `package` đến từ thẻ theo-từng-gói của snapshot). WebUI hợp nhất các mục này với danh sách rclone và Drive |
| `gdrive-list` | `{dest}` | `{ok,dest,backups:[{dest,rref,package,tsvc,folder}]}` các bản sao lưu Full được lưu trên một đích Google Drive (qua ứng dụng đồng hành), `rref` là `<pkg>/<ts_vc>` và `folder` là id thư mục Drive mà `gdrive-pull`/`gdrive-delete` nhận, hoặc `{ok:false,code:"ERR_DRIVE"}` |
| `gdrive-pull` | `{dest,rref,folder,user?}` | `{ok,opid}` (tách rời) tải một bản sao lưu chỉ-có-trên-Drive về bộ nhớ cục bộ (`rref` là `<pkg>/<ts_vc>`, `folder` là id thư mục Drive từ `gdrive-list`), sau đó nó khôi phục qua luồng `restore` thông thường |
| `gdrive-delete` | `{dest,folder}` | `{ok,deleted}` xóa một bản sao lưu khỏi một đích Google Drive theo id `folder` Drive của nó |
| `dests-list` / `dest-add` / `dest-test` / `dest-del` | `{}` / `{id,type,...}` / `{id,timeout?}` / `{id,force?}` | quản lý đích đến. `type` là `local` (`path`), `rclone` (`remote`, `path?`), `restic` (`repo`, `password`), `gdrive` (`path?`) hoặc `telegram` (`path?` = tên hoặc id của kênh). `dests-list` trả về `{ok,dests:[...]}`, `dest-add` trả về `{ok,saved,removable}` (`removable:true` = một thẻ SD hoặc ổ USB không được mã hóa), `dest-test` trả về `{ok,reachable}`, và `dest-del` từ chối một đích cục bộ còn chứa bản sao lưu ứng dụng với `ERR_DEST_HAS_BACKUPS` trừ khi có `force:true` |
| `remote-add` / `remote-list` / `remote-del` | `{name,backend,params:{...}}` | quản lý remote rclone (tạo mục `rclone.conf` mà một đích `type:"rclone"` trỏ tới), `backend` có thể là bất kỳ backend rclone nào, không có whitelist (`{ok,name,backend}` / `{ok,remotes:[{name,type}]}` / `{ok,deleted}`) |
| `remote-authorize` | `{backend,client_id?,client_secret?}` | `{ok:true,url}` (engine đã mở trình duyệt của điện thoại đến URL đồng ý đó qua một Android VIEW intent) hoặc `{ok:false,code:"ERR_AUTHORIZE"}`. Chạy `rclone authorize <backend>` trên một callback server cục bộ (`127.0.0.1:53682`) để OAuth ngay trên thiết bị. |
| `remote-authorize-poll` | `{}` | `{ok:true,done:false,url}` trong khi chờ, `{ok:true,done:true,token}` khi người dùng đã đồng ý (`token` để truyền cho `remote-add`), hoặc `{ok:false,code:"ERR_AUTHORIZE"}`. |
| `remote-authorize-cancel` | `{}` | `{ok:true,cancelled:true}`, dừng một ủy quyền đang chờ. |
| `cloud-status` | `{}` | `{ok,rclone,restic,fetchable,size}` (các tệp nhị phân `rclone`/`restic` có hiện diện không, phiên bản `lite` này có thể tải chúng không, kích thước tải xuống tính bằng byte) |
| `cloud-fetch` | `{}` | `{ok,opid}` (tách rời) tải+xác minh+cài đặt addon `rclone`/`restic` trên phiên bản `lite` |
| `schedule-set` / `schedule-list` / `schedule-delete` | xem bên dưới | các công việc theo lịch (một bản sao lưu hoặc một bản khôi phục, nhắm tới một ứng dụng, một tập hợp, hoặc tất cả ứng dụng) (`{ok,job}` / `{ok,jobs:[...]}` / `{ok,deleted}`) |
| `scheduler-tick` | `{}` | `{ok,now,checked,ran,auto}` chạy các công việc đến hạn + áp dụng lưu giữ + bộ quan sát tự động sao lưu (nhịp khởi động gọi cái này). Trả về `{ok,skipped:"ce_locked"}` trước lần mở khóa đầu tiên |
| `update-check` | `{timeout?}` | `{ok,current_version,current_code,latest_version,latest_code,update_available,zipUrl,changelog,notes}` (không tách rời, trả về ngay, `ERR_UPDATE_CHECK` khi thất bại, xem bên dưới) |
| `backup-batch` | `{packages:[...], ...backup args}` | `{ok,opid}` (detached) sao lưu nhiều ứng dụng trong một thao tác tách rời, tiến trình mang `n`/`of`. Một lỗi mỗi ứng dụng không dừng lô. |
| `restore-batch` | `{refs:[...],batch_password?,ssaid_pkgs?, ...restore args}` | `{ok,opid}` (detached) khôi phục nhiều bản sao lưu trong một thao tác tách rời, tiến trình mang `n`/`of`. Một lỗi mỗi ứng dụng không dừng lô. `batch_password` được thử với những ứng dụng mà cụm mật khẩu đã lưu không dùng được, `ssaid_pkgs` liệt kê những ứng dụng duy nhất được khôi phục SSAID. |
| `list-volumes` | `{}` | `{ok,volumes:[{path,removable,id?}]}` các ổ lưu trữ cho bộ chọn thư mục: trong máy cộng thẻ SD/USB rời. |
| `config-export` | `{password,dest?}` | `{ok,opid}` (detached) xuất cấu hình, công việc, đích đến, thông tin xác thực và khóa ra một tệp mã hóa bằng cụm mật khẩu dưới `.export/` trong thư mục sao lưu, hoặc trong đích cục bộ nêu ở `dest` (đích đám mây bị từ chối). Phiên đăng nhập Telegram không được bao gồm. |
| `config-import` | `{ref,password}` | `{ok,opid}` (detached) hợp nhất một tệp cấu hình đã xuất trở lại thiết bị này. Các mục trùng tên bị thay thế bằng mục được nhập, mọi thứ khác được giữ nguyên. Khóa mã hóa riêng của thiết bị này vẫn còn, và khóa được nhập sẽ được thêm vào đó. |
| `config-exports` | `{dest?}` | `{ok,exports:[{ref,name,size}]}` liệt kê các tệp cấu hình mã hóa có sẵn để nhập. |
| `wipe-credentials` | `{}` | `{ok,wiped}` xóa mọi thông tin đăng nhập đã lưu: mật khẩu của các đích, cụm mật khẩu mặc định, các remote rclone, phiên Telegram và khóa mã hóa thiết bị. Đích đến, công việc và bản sao lưu vẫn còn. |
| `reset-data` | `{config?,backups?}` | `{ok,reset}` bắt đầu lại từ đầu, và không thể hoàn tác (WebUI yêu cầu một xác nhận rõ ràng). Nó chỉ xóa trạng thái, thông tin đăng nhập và các thư mục sao lưu cục bộ của chính mô-đun. Nó không bao giờ chạm vào những gì được lưu trong một remote đám mây. `backups:true` xóa các thư mục sao lưu cục bộ. `config:true` xóa cấu hình, đích đến, công việc, khóa và thông tin đăng nhập của mô-đun này, kể cả thông tin đăng nhập rclone và phiên Telegram được lưu trên thiết bị này. `reset` nêu tên những gì đã bị xóa |
| `pass-set-global` | `{password}` | `{ok,set}` lưu (hoặc, với một `password` rỗng, xóa) cụm mật khẩu sao lưu mặc định toàn cục, chỉ-root và chỉ-ghi, giá trị không bao giờ được trả về, `set` cho biết hiện có một cụm mật khẩu được lưu hay không |
| `pass-set-app` | `{package,password}` | `{ok,set}` lưu hoặc xóa một cụm mật khẩu mặc định theo từng ứng dụng (`password` rỗng sẽ xóa), được dùng cho gói đó khi không có cụm mật khẩu rõ ràng nào được cung cấp |
| `pass-status` | `{package?}` | `{ok,global,app}` liệu một cụm mật khẩu mặc định toàn cục có được lưu hay không và, khi `package` được cung cấp, liệu ứng dụng đó có cụm riêng của nó hay không, chỉ là boolean, không bao giờ là chính cụm mật khẩu |
| `log-prune` | `{}` | `{ok,pruned}` cắt tỉa nhật ký thao tác đã hoàn tất từ lâu, giới hạn dấu vết kiểm toán và loại bỏ biểu tượng cũ (dịch vụ khởi động gọi cái này). |
| `sanitize` | `{}` | `{ok,sanitized}` tái khẳng định khả năng hiển thị (0755) của các thư mục sao lưu trên mọi người dùng Android, để trình quản lý tệp có thể mở các thư mục mà một bản sao root thô hoặc một bản sao lưu trước v1.03.2 đã để ở chế độ chỉ chủ sở hữu truy cập được, và giữ các thư mục đó không xuất hiện trong thư viện ảnh. |
| `boot-sweep` | `{}` | `{ok,reaped}` dọn phần còn sót lại từ một bản sao lưu bị gián đoạn hoặc bị buộc dừng (dịch vụ khởi động gọi cái này), một bản sao lưu bị lỗi hoặc bị hủy thì đã được worker của chính nó dọn dẹp. |
| `sysrestore-sweep` / `keystore-vault-apply` | không có | các hook khởi động, không dành cho tác nhân gọi: cái đầu áp dụng dữ liệu của một lần khôi phục làm ứng dụng hệ thống đang chờ, cái thứ hai hoán đổi vào một kho KeyStore đã được `keystore-restore` chuẩn bị sẵn |

> Các lần gắn ứng dụng hệ thống nằm trong mô-đun đội tàu dùng chung `/data/adb/modules/vdsysmount` (một mô-đun payload trung lập được gieo giống hệt từng byte bởi bất kỳ mô-đun VD nào gắn trước). Nguồn gốc của mỗi lần gắn được giữ dưới `vdsysmount/.vdmeta/<sub>/<pkg>` (bên ngoài cây `system/` được phủ lên), và mô-đun tự hủy ngay khi không còn lần gắn nào, từ một trong hai công cụ.

### Các trường của `progress`

Việc poll `progress` trả về `progress-<opid>.json` trực tiếp của thao tác. Đây là các
**trường cơ bản** (`item` bị bỏ đi khi thao tác đã xong):

| Trường | Kiểu | Ý nghĩa |
|--------|------|---------|
| `opid` | string | id của thao tác |
| `percent` | int | mức hoàn thành 0-100 |
| `phase` | string | nhãn giai đoạn hiện tại |
| `item` | string | loại mục đang được xử lý |
| `done` | bool | true ở lần ghi kết thúc (finish / dry-run / restore-test) |

Lần ghi kết thúc thêm `ok` (bool), `code` (`ERR_NONE` khi thành công) và đôi khi cả `warn`.

Một thao tác đang chạy cũng có thể mang các trường trực tiếp **tùy chọn** này. Chúng vắng mặt
hoặc rỗng khi chưa biết, và bị **bỏ qua ở các lần ghi kết thúc** (một lô đã xong vẫn giữ `n` và `of`):

| Trường | Kiểu | Ý nghĩa |
|--------|------|---------|
| `rate` | string | tốc độ truyền, ví dụ `"4.2 MiB/s"` (rỗng = chưa biết) |
| `eta` | string | thời gian còn lại ước tính, ví dụ `"1m12s"` (rỗng = chưa biết) |
| `n` | int | chỉ số mục hiện tại (0 = chưa biết) |
| `of` | int | tổng số mục (0 = chưa biết) |
| `cur` | string | tên mục hiện tại (rỗng = không có) |

Các lần truyền rclone điền `rate`/`eta` (percent đến từ rclone), các bản sao lưu Full cục bộ
điền `n`/`of`/`cur`, và một lô điền `eta` bằng ước tính riêng của nó. Các nhãn giai đoạn bao gồm giai đoạn
niêm phong checksum **`verified`** và, đối với các lần truyền đám mây, **`transfer`** và **`mirror <item>`**.

### Đối số của `backup`

```json
{
  "package": "com.example.app",
  "user": 0,
  "mode": "full",                 // full | snapshot | mirror | differential
  "compression": "zstd:10",       // none | lz4 | zstd[:N] | gzip
  "items": ["apk","data","data_de","obb","external","media"],
  "encrypt_data": false,
  "encrypt_apk": false,
  "password": "...",              // cần có khi encrypt_data hoặc encrypt_apk là true,
                                  // trừ khi đã lưu một cụm mật khẩu mặc định
  "dest": "local",                // local | <destination id>
  "verify": true,                 // băm lại mỗi kho lưu trữ so với manifest (mặc định bật cho Full)
  "dry_run": false,               // true = báo cáo kế hoạch kích thước, không ghi gì cả
  "ssaid": false,                 // OPT-IN, xem bên dưới
  "netpolicy": false,             // OPT-IN, chính sách mạng riêng của ứng dụng
  "manual": false                 // true = một bản sao lưu tương tác đơn lẻ, giữ đúng các mục này,
                                  // bỏ qua/false để config.app_items (ánh xạ mục theo ứng dụng) ghi đè
                                  // tập này ở các lần chạy hàng loạt, tự động và theo lịch
}
```

Yêu cầu mã hóa mà không có cụm mật khẩu, và cũng không lưu cụm mặc định nào, sẽ thất bại với
`ERR_CRYPTO_PASS`. Không có gì được ghi ở dạng không mã hóa: một chế độ không thể mã hóa sẽ từ chối
công việc, với `ERR_MIRROR_ENC` hoặc `ERR_DIFF_ENC`.

`restore`/`import` nhận `{ref}` (một thư mục sao lưu / ref quét). `restore` cũng chấp nhận:
`"items"` (một tập con các loại mục của bản sao lưu để khôi phục, bỏ qua để lấy tất cả, danh sách rỗng bị từ chối
với `ERR_RESTORE`),
`"test": true` (giải nén vào một thư mục tạm và xác minh, không chạm vào ứng dụng đang chạy),
`"password"` cho một bản sao lưu đã mã hóa, `"ssaid"` và `"netpolicy"` (cả hai đều opt-in),
và các tùy chọn nguồn cài đặt `"spoof_installer"` (mặc định lấy từ config, đặt trình cài đặt
thành Play Store tại thời điểm cài) cùng `"deep_spoof": true` (opt-in nâng cao, còn giả mạo gói
khởi tạo và nguồn gói bằng cách chỉnh sửa cơ sở dữ liệu gói, có hiệu lực sau khi khởi động lại),
`"as_system": true` (gắn (các) APK đã sao lưu làm ứng dụng hệ thống thay vì cài đặt chúng, nên ứng dụng
trở thành ứng dụng hệ thống ở lần khởi động lại kế tiếp, khi một boot hook áp dụng dữ liệu đã sao
lưu như một lần khôi phục chỉ-dữ-liệu (data-only). Dữ liệu đã mã hóa không bị hoãn lại mà được khôi
phục thủ công sau khi khởi động lại) và `"data_only": true` (chỉ khôi phục dữ liệu vào một ứng dụng
đã hiện diện, được dùng bởi boot hook đó). `sysrestore-sweep` chính là boot hook đó (chạy từ
service.sh khi khởi động, áp dụng mỗi lần khôi-phục-dưới-dạng-hệ-thống đang chờ ngay khi ứng dụng có
một uid). `import` nhận `"from": "neo" | "databackup"` và, với một bản sao lưu Neo đã mã hóa, `"password"`.

Một snapshot hoặc một mirror được khôi phục theo đích và gói, không có `ref`: gửi
`{"mode":"snapshot","dest":"<id>","package":"com.example.app","snapshot":"<id>"}` (bỏ qua
`snapshot` để lấy bản mới nhất của gói đó) hoặc
`{"mode":"mirror","dest":"<id>","package":"com.example.app"}`, thêm `"user"` khi đó không phải
là chủ sở hữu. Một mirror cũng tuân theo `"items"`.
Trên một đích dùng chung, mỗi người dùng Android có một Mirror riêng của ứng dụng.
`"test": true` chỉ dành cho bản sao lưu có `ref`, một ảnh chụp hoặc mirror sẽ từ chối nó với `ERR_INVALID_ARGS`.
Việc khôi phục kiểm tra mọi thứ trước thay đổi đầu tiên: không đủ dung lượng thì thất bại với
`ERR_RESTORE_SPACE`, không có mục nào trong `items` được yêu cầu thì thất bại với `ERR_NO_ITEMS`, và trong
cả hai trường hợp ứng dụng không bị chạm tới.

### Đối số của `schedule-set`

Một công việc theo lịch chọn **một** mục tiêu và một **hành động**:

```json
{
  "id": "nightly-games",
  "action": "backup",             // "backup" (mặc định) | "restore"
  "package": "com.example.app",   // một ứng dụng   (HOẶC)
  "packages": ["com.a","com.b"],  // một tập hợp ứng dụng   (HOẶC)
  "all": true,                    // tất cả ứng dụng do người dùng cài, trừ danh sách ứng dụng loại trừ
  "user": 0,                      // một người dùng Android để sao lưu (mặc định 0, chủ sở hữu)
  "users": "all",                 // HOẶC nhiều người dùng: "all" (mọi người dùng tại thời điểm chạy) | [0, 10]
  "cron": "daily",                // hourly | daily | weekly
  "at": "02:30",                  // HH:MM
  "mode": "full",
  "dest": "local",
  "keep": 5,
  "items": ["apk","data"],
  "require_wifi": false,          // cổng: chỉ chạy trên Wi-Fi
  "require_charging": false,      // cổng: chỉ chạy khi đang sạc
  "min_battery": 0,               // cổng: chỉ chạy khi pin >= mức % này (0-100)
  "days": [1,2,3,4,5]             // cổng: chỉ chạy vào các ngày này trong tuần (0=Chủ Nhật)
}
```

Hãy cung cấp đúng **một** trong số `package`, `packages` hoặc `all` cho mục tiêu. Một công việc
`backup` giữ nguyên `mode`/`dest`/`keep`/`items` thông thường (bỏ qua `items` để lấy tất cả). Một ứng dụng
có tập riêng trong ánh xạ `app_items` của config sẽ dùng tập đó. `keep` chỉ tỉa kho nội bộ, nên các bản sao
chỉ nằm ở một đích cục bộ khác hoặc trên remote không bị tỉa. Một công việc `restore`
(`action: "restore"`) khôi phục bản sao lưu **gần nhất** của mỗi ứng dụng mục tiêu (hoặc một
`ref` chỉ định rõ) và **ghi đè dữ liệu hiện tại của ứng dụng ở mỗi lần chạy**: điều này là có
chủ đích và phải tự chọn, nên chỉ đặt nó theo yêu cầu trực tiếp của người dùng.

Bản "gần nhất" được tìm trong kho nội bộ và ở các đích cục bộ đã cấu hình, và chỉ trong số bản sao lưu của
người dùng mà công việc nhắm tới. Khi bật mã hóa, công việc `mirror` bị từ chối với `ERR_MIRROR_ENC` trừ khi
có `encrypt_data: false` và `encrypt_apk: false`, vì Mirror là các tệp không mã hóa. `schedule-list` đánh dấu
một công việc đã lưu sẽ bị từ chối bằng `blocked`.

Nhắm tới người dùng bằng `user` (một id người dùng Android duy nhất, mặc định 0, chủ sở hữu) hoặc `users`: một mảng các id, hoặc chuỗi `"all"` để bao gồm mọi người dùng hiện có tại thời điểm chạy, nên một hồ sơ công việc được thêm sau vẫn được sao lưu. Công việc chạy một bản sao lưu cho mỗi người dùng. Nếu không cung cấp trường nào, nó dùng chủ sở hữu (người dùng 0).

### Chặn cổng bộ lập lịch

Một công việc theo lịch có thể mang các **điều kiện cổng tùy chọn**. Khi cổng của một công việc
đến hạn không được thỏa, công việc bị **bỏ qua và thử lại ở nhịp kế tiếp, mà không đẩy tiến lịch
của nó** (`last_run` của nó không được đóng dấu, nên nó kích hoạt ngay khi điều kiện được thỏa):

| Trường | Kiểu | Cổng |
|--------|------|------|
| `require_wifi` | bool | chỉ chạy khi đang trên Wi-Fi |
| `require_charging` | bool | chỉ chạy khi đang sạc |
| `min_battery` | int (0-100) | chỉ chạy khi pin ở mức này trở lên |
| `days` | array of int (0-6, 0=Chủ Nhật) | chỉ chạy vào các ngày này trong tuần |

Trên tất cả các cổng này, một kiểm tra **an toàn nhiệt** tối thiểu luôn được áp dụng: một thao
tác theo lịch bị bỏ qua khi thiết bị nóng tới mức nguy hiểm. Mỗi lần bỏ qua do cổng được ghi vào
nhật ký kiểm toán dưới dạng `op:"scheduler-gated"` với `reason` là `wifi` / `charging` /
`battery` / `days` / `thermal`.

### Độ tin cậy của lô

Một lô (`backup-batch` với `packages`, `restore-batch` với `refs`) chạy mỗi ứng dụng trong subshell riêng của nó, để một ứng dụng không thể làm hỏng các ứng dụng còn lại:

- **`batch_app_timeout`** (cấu hình, giây, mặc định `1800`, `0` tắt): nếu một ứng dụng mất nhiều thời gian hơn, cây tiến trình của nó bị kết thúc, nó được ghi là `ERR_TIMEOUT`, và lô tiếp tục, để một ứng dụng bị kẹt không bao giờ làm đóng băng toàn bộ lần chạy.
- **Kết quả một phần**: lần ghi kết thúc mang theo `ok`, `n` trên `of`, một bảng `fails` `{code:count}` (ví dụ `{"ERR_NO_SPACE":24}`), `failed` (`[{pkg,code}]`, những ứng dụng nào thất bại và vì sao), `skipped` (số ứng dụng được cố ý bỏ qua, chẳng hạn trình quản lý root), và `free` (số byte còn lại trên hệ thống tập tin sao lưu). Một lô một phần là `ERR_BATCH_PARTIAL`, không bao giờ là lỗi mù mờ.
- **Thử lại một lần**: một ứng dụng thất bại vì lý do nhất thời (một lần ghi chưa trọn, một lần truyền bị ngắt) được thử thêm một lần trước khi bị tính là thất bại.
- **Điều tiết nhiệt** (cấu hình `thermal_throttle`, mặc định bật): giữa các ứng dụng, worker tạm dừng để hạ nhiệt khi thiết bị nóng, phát ra một pha tiến trình `cooling`, để một lần chạy dài không làm thiết bị quá nóng.
- **Ước tính dung lượng trước khi chạy** (cấu hình `space_preflight`, mặc định bật): trước một lô đến đích cục bộ, dữ liệu ứng dụng chưa nén của các ứng dụng đã chọn được cộng lại, nếu nó đã vượt quá dung lượng trống của đích, lô sẽ dừng trước với `ERR_NO_SPACE` (cùng một trường `need`) thay vì lấp đầy đĩa nửa chừng. Bỏ qua đối với các đích từ xa truyền phát.

### Thư mục, đám mây và chỉnh sửa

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

`path-backup` với `paths` tạo một bản sao lưu cho mỗi thư mục, và `keep` dọn các bản cũ của
từng thư mục. Lịch có `kind` là `files` hoặc `adb` không nhận ứng dụng, và `files` từ chối
`/data/adb` với `ERR_JOB_PATH`. `restore-batch` với `cloud` tải từng mục, khôi phục rồi xóa bản
đã tải. Danh sách đám mây hiển thị bản sao lưu thư mục và `/data/adb` với `kind` là `path` hoặc
`adb` và `package` trống. `snapshot-delete` nhận `sid` đầy đủ từ `snapshot-list`, và cảnh báo
bằng `WARN_SNAPSHOT_SPACE` khi không giải phóng được chỗ. `remote-info` không bao giờ trả về
mật khẩu, và `edit` chỉ đổi các tham số bạn gửi.

Với khóa config `cloud_keep=true`, `keep` cũng xóa các bản cũ hơn trên đám mây hoặc trong kho
Ảnh chụp. Nó chỉ tính những gì thiết bị này đã gửi, và kết thúc với `WARN_CLOUD_KEEP` khi có
thứ không xóa được.

### Đối số của `remote-add`

Một đích đám mây là một đích `type:"rclone"` đặt tên cho một remote `rclone`, hãy tạo remote đó
trước bằng `remote-add`. `backend` có thể là **bất kỳ backend rclone nào**: không có whitelist.
`remote-add` chấp nhận bất kỳ tên backend nào (`dropbox`, `onedrive`, `box`, `pcloud`, `mega`,
`b2`, `s3`, `sftp`, `smb`, `webdav`, `ftp`, `drive` và khoảng ~70 backend khác mà rclone hỗ trợ),
và `params` được truyền thẳng vào cấu hình `rclone` dưới dạng các cặp `key=value`. Các trường mật
khẩu được lưu ở dạng che giấu, không bao giờ ở dạng rõ. Các backend thông dụng và `params` của chúng:

```
sftp   : host, port, user, pass           smb  : host, port, user, pass
ftp    : host, port, user, pass           webdav: url, vendor, user, pass
s3     : provider, access_key_id, secret_access_key, endpoint, region
drive  : token, scope                     (token = đầu ra của `rclone authorize "drive"`)
```

**OAuth ngay trên thiết bị (không cần PC).** Các backend cần đăng nhập qua trình duyệt (Google
Drive, Dropbox, OneDrive, Box, pCloud) không cần máy tính để bàn hay token dán thủ công. Gọi
`remote-authorize` với `{backend}`: engine chạy `rclone authorize <backend>` với một callback
server cục bộ (`127.0.0.1:53682`) và mở trình duyệt của chính điện thoại tại trang đồng ý của nhà
cung cấp qua một Android VIEW intent, trả về `{ok:true,url}` (hoặc `{ok:false,code:"ERR_AUTHORIZE"}`).
Poll `remote-authorize-poll` (`{}`): nó trả về `{ok:true,done:false,url}` trong khi chờ và
`{ok:true,done:true,token}` khi người dùng chấp thuận, truyền `token` đó cho `remote-add`.
`remote-authorize-cancel` (`{}`) dừng một ủy quyền đang chờ (`{ok:true,cancelled:true}`). Việc dán
thủ công đầu ra của `rclone authorize "<backend>"` từ bất kỳ máy tính nào vẫn được hỗ trợ như một
phương án dự phòng.

Google Drive có hai đường: remote `drive` này hoặc ứng dụng đồng hành tùy chọn. rclone đang ngừng OAuth client dùng
chung, vì vậy hãy dùng client của chính người dùng: truyền `client_id` và `client_secret` cho `remote-authorize`, và
cũng hai giá trị đó trong `params` của `remote-add` cùng với token. Token chỉ hoạt động với client đã yêu cầu nó.
Cả hai đều kết thúc như những đích thông thường.

### Chính sách mạng

Trường config `network_policy` kiểm soát loại kết nối nào mà các lần truyền đám mây có thể dùng:
`any` (mặc định), `wifi`, `mobile`, hoặc `off` (hoàn toàn không truyền đám mây). Đặt nó bằng
`config-set`. Khi nó là `wifi` hoặc `mobile`, mọi lần truyền đám mây (Full tải lên `rclone`/Drive, đồng bộ
Mirror, backup/restore snapshot `restic` từ xa, restore Mirror) sẽ kiểm tra phương tiện truyền dẫn đang hoạt
động trước và hủy với `ERR_NET_POLICY` nếu không khớp, cho cả công việc thủ công lẫn theo lịch. Với `off`,
tất cả đều hủy với mã đó. Các đích cục bộ không bao giờ bị chặn.

### Toàn vẹn và hạn mức đám mây

- **Niêm phong checksum (rclone, chế độ Full).** Sau một lần sao chép thành công tới một remote `rclone`,
  khi `verify` được bật, engine chạy một kiểm tra checksum từ xa (`rclone check`), một sai khớp khiến thao tác
  thất bại với `ERR_VERIFY`. Các backend không chia sẻ hàm băm chung nào với phía cục bộ sẽ bị bỏ qua (không
  phải là lỗi).
- **Kiểm tra hạn mức (đám mây, chế độ Full).** Trước một lần tải lên chế độ Full tới một remote
  `rclone`, engine truy vấn dung lượng trống của remote (`rclone about --json`) và từ chối với
  `ERR_QUOTA` nếu bản sao lưu sẽ không vừa. Các remote không báo cáo thông tin hạn mức sẽ bị bỏ
  qua. Chế độ Mirror là một đồng bộ delta và được miễn trừ.

### Tệp nhị phân đám mây (phiên bản `lite`)

Phiên bản `full` đóng gói tất cả tệp nhị phân và không bao giờ cần mạng. Phiên bản `lite` bỏ qua
hai tệp lớn nhất, `rclone` và `restic`, và tải chúng theo yêu cầu vào lần đầu tiên bạn chạy một
hành động đám mây hoặc snapshot. `cloud-status` báo cáo chúng đã hiện diện chưa, phiên bản này có
thể tải chúng không, và kích thước tải xuống tính bằng byte. `cloud-fetch` chạy **tách rời** (hãy
poll `progress` bằng `opid` của nó): nó tải addon `rclone`+`restic` theo kiến trúc, xác minh với
SHA-256 được nung vào module, và cài đặt vào bộ nhớ đệm thời gian chạy. Các pha tiến trình là
`downloading`, `verifying` và `installing`, mã cuối cùng là `ERR_NONE` khi thành công, hoặc
`ERR_FETCH` (tải thất bại) / `ERR_FETCH_VERIFY` (checksum không khớp, đã loại bỏ) khi thất bại.
Trên phiên bản `full` thì không cần. Một `backup`/`restore` tới đích đám mây hoặc snapshot trên
phiên bản `lite`, trước khi các tệp nhị phân hiện diện, sẽ thất bại với `ERR_CLOUD_FETCHABLE`,
client nên đề nghị chạy `cloud-fetch`, rồi thử lại.

### Các danh mục sao lưu đặc biệt

`special-categories` báo cáo một thiết bị có những danh mục toàn hệ thống nào, `special-backup` nắm
bắt những danh mục bạn truyền trong `categories` và `special-restore` áp dụng lại chúng. Các danh
mục là:

| Danh mục | Nó là gì | Ngữ nghĩa khôi phục |
|----------|-----------|-------------------|
| `messages` | SMS/MMS | thay thế qua provider (xóa + giải nén) |
| `rcs` | trò chuyện RCS (Google Messages, `bugle_db`), cũng được xuất di động sang `rcs.json` | thay thế dữ liệu ứng dụng (xóa + giải nén), cùng thiết bị |
| `contacts` | danh bạ và nhật ký cuộc gọi | thay thế qua provider (xóa + giải nén) |
| `wifi` | các mạng Wi-Fi đã lưu | thay thế qua provider (xóa + giải nén) |
| `bluetooth` | các cặp ghép nối Bluetooth | thay thế qua provider (xóa + giải nén) |
| `calendar` | provider lịch (`com.android.providers.calendar`, ứng dụng + dữ liệu), cũng được xuất khả chuyển sang `calendar.json` | thay thế qua provider (xóa + giải nén) |
| `wallpaper` | hình nền màn hình chính và màn hình khóa cùng `wallpaper_info.xml`, lưu ở dạng thô (nhị phân) | tệp bị thay thế |
| `dns` | chế độ và bộ định danh DNS riêng tư, đọc từ cài đặt | `settings put` idempotent |
| `system_settings` | bản dump đầy đủ các cài đặt system/global/secure | **opt-in**, `settings put` idempotent, ghi đè cài đặt thiết bị |

**`system_settings` là opt-in nghiêm ngặt và có tính phá hủy khi khôi phục.** Giống `ssaid`, nó ghi
đè các cài đặt trên toàn thiết bị khi được khôi phục, nên nó được canh gác sau sự đồng ý rõ ràng của
người dùng và được ghi vào dấu vết kiểm toán. Chỉ liệt kê hạng mục này là chưa đủ: lệnh gọi còn phải mang
`"system_settings": true`, cả khi sao lưu lẫn khi khôi phục, nếu không nó sẽ bị bỏ qua. Không bao giờ chọn nó
theo mặc định, chỉ theo một yêu cầu trực tiếp, có chủ ý của người dùng.
Những gì thuộc về chính thiết bị không bao giờ bị ghi: các ID của nó, gỡ lỗi USB, trình xác minh ứng dụng và trạng thái thiết lập ban đầu.

### Sao lưu đường dẫn độc lập

`path-backup` / `path-restore` sao lưu và khôi phục **bất kỳ đường dẫn tuyệt đối nào**: một thư mục
hoặc một tệp đơn, trên bộ nhớ dùng chung hoặc dưới `/data`, bên ngoài mô hình theo từng ứng dụng.
Kho lưu trữ được ghi dưới dạng `tar.zst` cộng một `manifest.json` theo định dạng riêng của VDBackup
(được niêm phong bằng SHA-256, kèm một bộ RECOVERY khi được mã hóa) dưới `.paths/` trong thư mục
backups.

```json
// path-backup
{ "path": "/sdcard/DCIM/Camera", "compression": "zstd:10",
  "encrypt_data": true, "password": "..." }
// path-restore
{ "ref": "<.paths ref>", "confirm": true, "password": "..." }
```

- Đường dẫn nguồn phải là **tuyệt đối** và nằm dưới một trong các gốc được phép: `/storage/emulated`,
  `/data/media`, `/sdcard`, `/data`, hoặc một thẻ SD hay ổ USB đã gắn (`/storage/<id>`,
  `/mnt/media_rw/<id>`). Một đường dẫn không tồn tại sẽ thất bại với `ERR_NO_PATH`, một đường dẫn bên ngoài
  các gốc được phép, hoặc một đường dẫn chứa `..`, sẽ thất bại với `ERR_BAD_PATH`.
- `path-restore` ghi lại về vị trí gốc, nên nó có tính phá hủy và yêu cầu `"confirm": true`, một
  cổng ma sát cao, giống `special-restore`. Một `ref` không phải là một bản sao lưu đường dẫn hợp lệ
  sẽ thất bại với `ERR_BAD_REF`.
- **Mã hóa** được bật khi `encrypt_data` là true, trong lệnh gọi hoặc trong config, hoặc khi lệnh gọi chỉ gửi
  một `password`. Cụm mật khẩu là `password`, hoặc cụm mặc định đã lưu. Nếu không có cả hai, bản sao lưu thất bại
  với `ERR_CRYPTO_PASS`, nó không bao giờ được ghi ở dạng không mã hóa.
- Cả hai đều chạy **tách rời**, thăm dò `progress` bằng `opid` được trả về.

### Sao lưu hệ thống tệp /data/adb

`adb-backup` / `adb-restore` sao lưu và khôi phục môi trường root dưới /data/adb (các module,
dữ liệu và cấu hình của chúng), được điều khiển bởi một bộ chọn cây lười (`adb-list` mỗi lần một
cấp, `adb-du` cho kích thước của một thư mục theo yêu cầu).

- Toàn bộ hoặc chọn lọc ở cả hai đầu: bỏ `paths` để lấy mọi thứ, hoặc truyền các sub-path đã chọn
  (tương đối so với /data/adb), việc khôi phục lấy cùng `paths`.
- **Độ trung thực theo từng tệp:** kho lưu trữ giữ ngữ cảnh SELinux, chủ sở hữu và xattrs của từng tệp,
  và việc khôi phục dựa vào đó, nó KHÔNG BAO GIỜ áp dụng một `chcon` toàn cục, điều sẽ làm phẳng các
  ngữ cảnh không đồng nhất của /data/adb và làm hỏng root. `adb-restore` giải nén ĐÈ LÊN cây đang hoạt
  động, nó không bao giờ xóa cây.
- **Có thể hoàn tác:** trước khi ghi đè bất cứ thứ gì, `adb-restore` chụp một ảnh rollback của đúng
  các đường dẫn mà nó sẽ ghi đè (với cùng độ trung thực theo từng tệp) vào `.adb_rollback/` bên
  ngoài /data/adb, không bao giờ tự động xóa, nên việc khôi phục có thể được hoàn tác, và nếu không
  chụp được ảnh đó thì nó hủy bỏ thay vì ghi đè không thể phục hồi.
  Nếu bản sao lưu được mã hóa, ảnh chụp để hoàn tác cũng được mã hóa bằng cùng cụm mật khẩu.
- Tự tham chiếu: đầu ra của chính bản sao lưu và staging của module bị loại trừ, nên một bản sao lưu
  không bao giờ chứa chính nó.
- `adb-index` trả về danh sách tệp đã lưu của một bản sao lưu để việc khôi phục có thể hiển thị cây của
  nó, lựa chọn UI được biểu đạt hoàn toàn qua `paths` (một thư mục được chọn đầy đủ là một path, một
  thư mục được chọn một phần sẽ đi xuống các con được chọn của nó, nên không cần danh sách exclude).
- `adb-restore` yêu cầu `"confirm": true` (cổng ma sát cao), cả hai đều chạy tách rời, thăm dò `progress`.

### `keystore-*` (kho KeyStore)

Các ứng dụng giữ bí mật (các lần đăng nhập, token) sau những khóa Android KeyStore nằm ngoài thư mục dữ liệu của ứng dụng. Một bản sao lưu Đầy đủ được mã hóa và một Ảnh chụp mang theo các khóa và tài khoản của ứng dụng (loại mục `login`, tắt bằng khóa config `app_logins=false`), và một lần khôi phục đặt chúng trở lại rồi thử từng khóa. Kho dành cho toàn bộ thiết bị: trên một backend phần mềm (TEESimulator, OhMyKeymint, TrickyStore), `keystore-backup` chụp nhanh `/data/misc/keystore` + crypto của backend đang hoạt động như một khối và `keystore-restore` đặt chúng trở lại trên CÙNG một backend.

- **Luôn được mã hóa:** kho là vật liệu khóa thô, nên `keystore-backup` từ chối nếu không có cụm mật khẩu và mã hóa bằng age.
- **Cổng backend:** `keystore-restore` từ chối với `ERR_KS_BACKEND_MISMATCH` khi backend hiện tại (xem `keystore-info`) khác với backend được ghi lại lúc sao lưu, vì các khóa sẽ không giải mã được dưới một gốc KeyMint khác.
- **Khóa màn hình:** keystore cũng chứa khóa mã hóa đứng sau khóa màn hình. Việc hoán đổi toàn bộ chỉ diễn ra khi khóa đó giống nhau trong kho và trên thiết bị, được kiểm tra lúc gọi và một lần nữa khi khởi động.
- **Có thể hoàn tác + áp dụng khi khởi động:** trước khi bất cứ thứ gì thay đổi, nó chụp nhanh keystore hiện tại vào `.keystore_rollback/` (không bao giờ bị tự động xóa), xác minh rằng cơ sở dữ liệu đã được dàn dựng mở được (`PRAGMA integrity_check`), và chuẩn bị một việc hoán đổi mà `post-fs-data.sh` áp dụng ở lần khởi động tiếp theo TRƯỚC KHI keystore2 mở cơ sở dữ liệu (ghi đè nó khi đang chạy sẽ làm hỏng nó). Thao tác kết thúc với `WARN_KS_REBOOT`. Khởi động lại để áp dụng.
  Nếu bản sao lưu được mã hóa, ảnh chụp để hoàn tác cũng được mã hóa bằng cùng cụm mật khẩu.
- **Các bản bảo vệ chủ động:** `keystore-safeguard` (chạy khi khởi động bởi `service.sh`, tắt qua config `keystore_safeguard=false`) giữ một ảnh chụp đã-biết-tốt cục bộ, chỉ-root, giữ-N-mới-nhất, khử trùng lặp theo sha, nên một sai lầm thực hiện BÊN NGOÀI VDBackup (một lần đổi backend) có thể hoàn tác qua `keystore-safeguard-restore` mà không cần đã tạo một bản sao lưu kho thủ công trước. Cùng nguyên tắc với các bản sao an toàn `.bak` của `ssaid`/`packages.xml`, mà `xml_edit` đã ghi trước mỗi lần chỉnh sửa system-XML.

### `update-check`

`update-check` báo cáo liệu một phiên bản mới hơn của mô-đun đã được phát hành hay chưa, để một
tác nhân (hoặc WebUI) có thể hiển thị nó. Đây là một **động từ đọc trả về ngay lập tức**: nó
**không** tách rời, nên không có `opid` để poll. WebUI gọi nó từ **Kiểm tra cập nhật** và tự gọi khi mở ra,
nhiều nhất một lần mỗi giờ. Nó tải manifest cập nhật đã phát hành của mô-đun (URL `updateJson` từ
`module.prop`) bằng `curl` đi kèm, hoặc `rclone` khi cách đó thất bại, qua một yêu cầu HTTP phía root, cái này
chạy ngoài WebView, nên không chịu ràng buộc bởi CSP của WebUI, và so sánh `versionCode` đã phát hành với cái
đã cài đặt. Đối số duy nhất là một `timeout` tùy chọn tính bằng giây (mặc định 20).

Khi thành công nó trả về:

| Trường | Kiểu | Ý nghĩa |
|--------|------|---------|
| `ok` | bool | `true` |
| `current_version` | string | versionName đã cài đặt |
| `current_code` | int | versionCode đã cài đặt |
| `latest_version` | string | versionName đã phát hành |
| `latest_code` | int | versionCode đã phát hành |
| `update_available` | bool | `true` khi `latest_code` lớn hơn `current_code` |
| `zipUrl` | string | URL của zip đã phát hành |
| `changelog` | string | URL của changelog đã phát hành |
| `notes` | string | ghi chú phát hành |

Nếu không có URL `updateJson`, yêu cầu mạng thất bại, hoặc manifest không thể phân tích, nó trả về
`{"ok":false,"code":"ERR_UPDATE_CHECK"}`.

`update-check` chỉ **báo cáo** tính khả dụng và ghi chú phát hành. Bản cập nhật thực sự được thực
hiện bởi trình cập nhật riêng của mô-đun (tab **Cập nhật**) hoặc bởi trình quản lý root của bạn (KernelSU /
APatch / Magisk) thông qua `updateJson` của mô-đun, không bao giờ bởi động từ này.

## Các lan can an toàn mà tác nhân của bạn phải tôn trọng

- **`ssaid` là opt-in nghiêm ngặt (mặc định tắt).** Nó sao lưu / khôi phục ANDROID_ID của thiết
  bị bằng cách ghi lại một tệp hệ thống, một lần khôi phục chỉ áp dụng sau khi khởi động lại, và
  tệp trước đó luôn được lưu trước để hoàn tác. Chỉ gửi `"ssaid": true` theo một yêu cầu trực
  tiếp, có chủ ý của người dùng, không bao giờ theo mặc định.
- **Các hành động làm thay đổi (restore, delete, import) có tính phá hủy** và được ghi vào một
  dấu vết kiểm toán cục bộ (`logs/audit.jsonl`). Khôi phục là trung thực (xóa-rồi-giải-nén), nên
  nó đưa ứng dụng về đúng trạng thái của bản sao lưu. Hãy xác nhận ý định trước khi gọi chúng.
- **`system_settings` là opt-in và có tính phá hủy, y hệt `ssaid`.** Khôi phục nó sẽ ghi đè các cài
  đặt trên toàn thiết bị, nên chỉ gửi nó theo một yêu cầu trực tiếp của người dùng, nó được canh gác
  bằng sự đồng ý rõ ràng và được ghi vào dấu vết kiểm toán.
- **Khôi phục là idempotent.** Các khôi phục provider thô (messages/contacts/wifi/bluetooth/calendar)
  **thay thế** thay vì hợp nhất, dữ liệu provider bị xóa và kho lưu trữ được giải nén đè lên, nên
  khôi phục lại cùng một bản sao lưu không thể tạo ra các hàng trùng lặp. `dns` và `system_settings`
  được áp dụng lại bằng `settings put` idempotent.
- **Việc giải nén kho lưu trữ được bảo vệ chống lại path traversal.** Khôi phục chạy với quyền root,
  nên mỗi kho lưu trữ (restore, import, special-restore, path-restore) đều được kiểm tra trước khi giải nén và
  trước khi dữ liệu mà nó thay thế bị xóa: một kho mà các thành viên dùng đường dẫn tuyệt đối hoặc chứa `..` sẽ
  bị từ chối với `ERR_UNSAFE_ARCHIVE`. Một kho lưu trữ bị giả mạo không bao giờ có thể thoát khỏi thư mục đích
  của nó.
- **Không bao giờ làm suy yếu** việc bảo tồn (SELinux/uid/gid/chế độ/xattr) hay quy tắc APK (APK
  luôn được nén, không bao giờ mã hóa trừ khi `encrypt_apk` được đặt).
- Hãy coi đầu ra JSON là nguồn sự thật, kiểm tra `ok`/`code`, thăm dò `progress`, và đưa ra các
  mã `ERR_*` thay vì đoán.

Xem [ARCHITECTURE.md](ARCHITECTURE.md) và
[FILE-STRUCTURE.md](FILE-STRUCTURE.md) để biết các chi tiết nội bộ.

<!-- doc-footer -->

---

> _Tài liệu này được tạo bằng Claude (Anthropic) và được duy trì bởi VD171. Chúng tôi hoan nghênh các chỉnh sửa và cải tiến, xem [CONTRIBUTING.md](CONTRIBUTING.md)._
