---
name: publish-app
description: Build + test + publish Release + smoke-test + đóng gói bộ cài cho máy 705715-C24 EOL Tester, cập nhật thư mục APP/ và installer/Output/. Gọi khi người dùng yêu cầu "publish app"/"build lại app"/"tạo bộ cài".
---
Dự án này tiêu thụ lõi dùng chung `EolTester.Platform.Wpf` qua NuGet (feed local `..\NugetLocalFeed`) — xem
CLAUDE.md mục 4 "Kiến trúc đa máy". Mọi lệnh dưới đây chạy bằng PowerShell **từ thư mục gốc repo này**
(`705715_C24\`, đường dẫn tương đối — không phụ thuộc vị trí workspace trên từng máy). Dừng lại báo lỗi ngay khi
1 bước thất bại.

1. Dừng process cũ nếu đang chạy:
   ```powershell
   Get-Process EolTester.App, ResetCache -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
   ```
2. Build Debug, dừng nếu có lỗi (lỗi `NU1101`/`NU1102` = phiên bản `EolTester.Platform.Wpf` khai trong
   `EolTester.App.csproj` chưa có trong feed local — chạy `..\EolTester.Platform\pack.ps1` đúng commit lõi trước):
   ```powershell
   dotnet build EolTester.slnx -c Debug
   ```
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
8. Báo cáo ngắn gọn: build / test lõi / publish / cảnh báo version / ResetCache / smoke-test (2 exe) / bộ cài — pass
   hay fail (kèm nguyên văn lỗi nếu có).

Lưu ý: `ResetCache.*` chỉ chạy được khi `APP/` chứa runtime cùng phiên bản `Microsoft.NETCore.App`/
`Microsoft.WindowsDesktop.App` — luôn publish lại tiện ích ngay sau khi publish app (cùng SDK) như trình tự trên.
Gửi cho xưởng: file `Setup-...exe` (cài đặt/cập nhật) thay cho việc chép cả thư mục `APP`.
