---
name: publish-app
description: Build + test + publish Release + smoke-test + đóng gói bộ cài cho máy 705715-C24 EOL Tester, cập nhật thư mục APP/ và installer/Output/. Gọi khi người dùng yêu cầu "publish app"/"build lại app"/"tạo bộ cài".
version: 1.1.0
updated: 2026-12-09 23:31
---
Dự án này tiêu thụ lõi dùng chung `EolTester.Platform.Wpf` qua NuGet (feed local `..\NugetLocalFeed`) — xem
CLAUDE.md mục 4 "Kiến trúc đa máy". Mọi lệnh dưới đây chạy bằng PowerShell **từ thư mục gốc repo này**
(`705715_C24\`, đường dẫn tương đối — không phụ thuộc vị trí workspace trên từng máy). Dừng lại báo lỗi ngay khi
1 bước thất bại.

0. **Phiên song song**: ListAgents — có phiên khác đang sửa / đóng gói lõi thì thống nhất trước. Không đóng gói đè
   cùng số phiên bản lõi (cache NuGet giữ bản cũ cùng số → app nhận nhầm DLL).
1. Dừng process cũ nếu đang chạy:
   ```powershell
   Get-Process EolTester.App, ResetCache -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
   ```
2. Build Debug, dừng nếu có lỗi (lỗi `NU1101`/`NU1102` = phiên bản `EolTester.Platform.Wpf` khai trong
   `EolTester.App.csproj` chưa có trong feed local — chạy `..\EolTester.Platform\pack.ps1` đúng commit lõi trước):
   ```powershell
   dotnet build EolTester.slnx -c Debug
   ```
2b. **Dò khóa chữ** (thiếu khóa không lỗi build, màn hình hiện nguyên tên khóa): chạy lệnh dò ở `CLAUDE.md` gốc
   (Git Bash, gốc workspace) — C25 và C24 phải không thiếu khóa nào; thiếu → dừng, báo.
3. Chạy unit test cho **lõi dùng chung** (repo này không có test riêng), dừng nếu có test fail:
   ```powershell
   dotnet test ..\EolTester.Platform\EolTester.Platform.slnx -c Debug
   ```
   Bước này test bản source của `EolTester.Platform`, KHÔNG phải `.nupkg` trong feed — xem cảnh báo version ở bước 4b.
4. Publish Release ứng dụng chính:
   ```powershell
   dotnet publish src\EolTester.App\EolTester.App.csproj -c Release -r win-x64 --self-contained true -o APP
   ```
4b. **Cảnh báo version package** — so `Version` của `PackageReference Include="EolTester.Platform.Wpf"` trong
   `EolTester.App.csproj` với `<Version>` trong `..\EolTester.Platform\Directory.Build.props`. Khác nhau → báo người
   dùng (app đang dùng lõi cũ hơn source). Chỉ CẢNH BÁO, không tự sửa/pack — hỏi người dùng trước.
   Kiểm tra thêm `(Get-Item APP\EolTester.Configuration.dll).VersionInfo.ProductVersion`: phần sau dấu `+` phải là
   commit lõi đang dùng (cache NuGet bẩn từng làm publish nhầm DLL build thử).
   Sai commit → đề xuất (hỏi người dùng trước): xóa đúng thư mục `%USERPROFILE%\.nuget\packages\eoltester.*\<version>`,
   chạy `..\EolTester.Platform\pack.ps1` ở đúng commit lõi, restore + publish lại, kiểm tra lại dấu commit (đã gặp
   09/12/2026 với 1.1.0).
5. Publish + copy lại tiện ích **ResetCache** (phải làm lại sau mỗi lần publish):
   ```powershell
   $tmp = "$env:TEMP\ResetCache-publish"
   Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
   dotnet publish ..\EolTester.Platform\tools\EolTester.ResetCache\EolTester.ResetCache.csproj -c Release -r win-x64 --self-contained true -p:PublishSingleFile=false -p:DebugType=none -p:DebugSymbols=false -o $tmp
   Copy-Item "$tmp\ResetCache.exe","$tmp\ResetCache.dll","$tmp\ResetCache.deps.json","$tmp\ResetCache.runtimeconfig.json" APP -Force
   ```
   Chỉ copy đúng 4 file trên (ResetCache dùng chung runtime .NET+WPF mà bản self-contained của app đã trải sẵn
   trong `APP/`). KHÔNG đóng single-file.
6. Smoke-test:
   - `APP\EolTester.App.exe`: khởi động, poll tới ~15 giây, xác nhận `MainWindowTitle` khác rỗng, rồi `Stop-Process`.
     Dòng log "Thư mục cấu hình/log" (`APP\AppData\Logs\eoltester-<ngày>.log`) phải ghi "(cạnh exe)" — APP trên máy
     dev không có `data-root.txt`.
   - `APP\ResetCache.exe`: khởi động, chờ ~4 giây, xác nhận có cửa sổ, rồi `Stop-Process`.
7. Đóng gói **bộ cài** (cần Inno Setup 6; version tự lấy từ `EolTester.App.csproj`):
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File ..\EolTester.Platform\tools\installer\Build-Installer.ps1 -IssFile installer\EolTester-C24.iss
   ```
   Kết quả: `installer\Output\Setup-EOL-Tester-C24-v<version>.exe` (gitignore). Bộ cài tự bỏ `APP\AppData`,
   `scanlog`, `DATA`, `csv_export`, `HUONG_DAN*.txt` (dữ liệu máy dev). Thử không cần admin: thêm
   `-TestRoot <thư mục tạm>` (cài vào thư mục tạm, xem `EolTester.Platform\CLAUDE.md` mục "Bộ cài đặt").
8. **Thử bộ cài ở chế độ thử** — bắt buộc khi đổi lõi, bộ cài hoặc thư mục dữ liệu. **KHÔNG chạy bộ cài thật trên máy
   dev** (09/12/2026 từng lỡ cài vào `C:\Program Files\EOL Tester C25` khi chụp ảnh):
   ```powershell
   $T = "<scratchpad phiên>\inst-test"
   powershell -NoProfile -ExecutionPolicy Bypass -File ..\EolTester.Platform\tools\installer\Build-Installer.ps1 -IssFile installer\EolTester-C24.iss -TestRoot $T
   $setup = "$T\setup\Setup-EOL-Tester-C24-v<version>.exe"
   ```
   - (a) Cài mới, để trống ô bản cũ: `Start-Process $setup '/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART' -Wait` →
     `$T\Program Files\EOL Tester C24\data-root.txt` trỏ `$T\ProgramData\EolTester-C24`; chạy exe ~15 s, log ghi
     "(bản cài đặt, theo data-root.txt)", thư mục dữ liệu có `Config`, `Database`, `Logs`.
   - (b) Chuyển cài đặt: xóa `$T\ProgramData`, tạo thư mục APP mẫu (có `EolTester.App.exe` + `AppData\Config\connection.json`
     có dấu nhận biết), cài lại với `/MIGRATEFROM="<thư mục mẫu>"` → dấu đó có trong `$T\ProgramData\EolTester-C24\Config`.
   - (c) Cài đè (chạy lại setup, không tham số chuyển) → cài đặt ở (b) giữ nguyên.
9. **Thử tình huống mất dữ liệu** trên bản cài thử ở bước 8 (bảng tình huống: `.claude/du-an/deployment-planner.md` ở
   gốc workspace):
   - Tắt app, xóa `$T\ProgramData\EolTester-C24\Database` → mở lại: tự tạo lại; có CSV cũ thì log "Đã chép N dòng
     dữ liệu cũ".
   - Xóa `Config\runtime-state.json`, đổi `connection.json` sang Slmp 127.0.0.1:<cổng>, PLC giả SLMP giữ D134–D145 ≠ 0
     (bật PLC giả ≥ 15 s sau app; dự án `FakePlc` trong scratchpad phiên 09/12/2026 — không còn thì viết lại theo
     `EolTester.Communication.Slmp.SlmpSlaveService`) → sau khi kết nối đọc lại D134–D145. **Lỗi đã biết, chưa sửa: bị
     ghi về 0** → báo "FAIL — lỗi đã biết" (không chặn phát hành trừ khi người dùng yêu cầu); lõi đã sửa thì phải PASS.
   - Xong thì xóa `$T` (thư mục thử của chính phiên).
10. Báo cáo ngắn gọn: build / dò khóa chữ / test lõi / publish / cảnh báo version + dấu commit / ResetCache / smoke-test
    (2 exe) / bộ cài / bộ cài thử (a, b, c) / tình huống mất dữ liệu — pass hay fail (kèm nguyên văn lỗi nếu có).
    Kèm mục **"Cần báo xưởng"**: đổi tiêu đề CSV (file `<ngày>-1.csv`), mã đã quét trước khi cài bị tính trùng tới hết
    ngày, thao tác / màn hình mới, việc phụ thuộc chương trình PLC...

Lưu ý: `ResetCache.*` chỉ chạy được khi `APP/` chứa runtime cùng phiên bản `Microsoft.NETCore.App`/
`Microsoft.WindowsDesktop.App` — luôn publish lại tiện ích ngay sau khi publish app (cùng SDK) như trình tự trên.
Gửi cho xưởng: file `Setup-...exe` (cài đặt/cập nhật) thay cho việc chép cả thư mục `APP`.
