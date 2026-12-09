---
name: verify-ui
description: Chạy app EOL Tester máy 705715-C24 thật, chụp ảnh cửa sổ đúng chuẩn an toàn (PrintWindow, không full-screen capture) để xác minh 1 thay đổi giao diện. Gọi khi cần xác nhận trực quan sau khi sửa UI.
version: 1.1.0
updated: 2026-12-09 23:31
---

Áp dụng đúng quy tắc chụp ảnh bắt buộc của dự án (CLAUDE.md Phần I mục 7): **tuyệt đối không chụp toàn màn hình** (`Screen.Bounds`/`CopyFromScreen`) vì rủi ro chụp nhầm cửa sổ khác trên máy có DPI scaling khác 100%. Luôn dùng `SetProcessDPIAware()` + `PrintWindow` theo đúng `MainWindowHandle` của process.

Nếu thư mục scratchpad của phiên đã có sẵn script capture (thường đặt tên `capture.ps1`), dùng lại nó thay vì viết mới. Nếu chưa có, tạo 1 script PowerShell ngắn:

```powershell
param([int]$ProcessId, [string]$OutFile)
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Win32Cap {
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hWnd, IntPtr hdcBlt, uint nFlags);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
    public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }
}
"@
[Win32Cap]::SetProcessDPIAware() | Out-Null
$proc = Get-Process -Id $ProcessId
$hwnd = $proc.MainWindowHandle
if ($hwnd -eq [IntPtr]::Zero) { throw "No main window handle for process $ProcessId" }
[Win32Cap]::ShowWindow($hwnd, 9) | Out-Null
Start-Sleep -Milliseconds 300
[Win32Cap]::SetForegroundWindow($hwnd) | Out-Null
Start-Sleep -Milliseconds 300
$rect = New-Object Win32Cap+RECT
[Win32Cap]::GetWindowRect($hwnd, [ref]$rect) | Out-Null
$width = $rect.Right - $rect.Left
$height = $rect.Bottom - $rect.Top
$bmp = New-Object System.Drawing.Bitmap $width, $height
$g = [System.Drawing.Graphics]::FromImage($bmp)
$hdc = $g.GetHdc()
[Win32Cap]::PrintWindow($hwnd, $hdc, 2) | Out-Null
$g.ReleaseHdc($hdc)
$g.Dispose()
$bmp.Save($OutFile, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Output "Saved $OutFile ($width x $height)"
```

## Quy trình
1. Đảm bảo app đang chạy (build + khởi động nếu chưa) đúng bản build cần kiểm tra.
2. Điều hướng tới màn hình cần chụp (đăng nhập, chuyển tab...) bằng **UI Automation** (`SelectionItemPattern` chọn tab / tab con, `InvokePattern` bấm nút, `ValuePattern` gõ ô) — không click toạ độ. Chọn tab xong chờ ~2 s rồi mới chụp.
3. Gọi script capture, lưu PNG vào thư mục scratchpad của phiên (không lưu vào `src/`).
4. Đọc lại ảnh bằng tool Read và đối chiếu với yêu cầu trước khi báo cáo hoàn thành — không suy đoán kết quả từ code.
   Kiểm tra ảnh **đúng tab đang chọn** (09/12/2026 ảnh tab Thủ công từng bị chụp nhầm tab Cài đặt) và dữ liệu hợp lý.

## Bẫy đã gặp (đợt 1.0.24 → 1.1.0, 09/12/2026)
- **Cửa sổ bật lên** (popup "Cột hiển thị", ComboBox đang mở, hộp thoại) là cửa sổ riêng → `PrintWindow` cửa sổ chính
  không có. Chỉ trường hợp này mới chụp vùng màn hình theo `GetWindowRect` của app, rồi **cắt viền ngoài** (~8 px viền
  trong suốt lộ cửa sổ phía sau); xem lại ảnh không lộ cửa sổ khác / đường dẫn cá nhân.
- **Màn hình tắt → WPF không vẽ, ảnh trắng**: gọi `SetThreadExecutionState(ES_CONTINUOUS | ES_DISPLAY_REQUIRED)` trong
  lúc chụp.
- **Dữ liệu giả phải khớp giới hạn / hệ số của đúng máy** (C24 và C25 khác nhau) — không thì ô đỏ vô lý. `io-map.json`
  cũ thiếu điểm lỗi → xóa để nạp lại từ `io-map-seed.csv`. Sao lưu `Config`, `Logs`, `scanlog`, `Database` của bản
  Debug trước khi thử và trả lại sau khi xong.
- **C24 và C25 dùng chung khóa "chạy 1 bản"** → không chạy 2 app cùng lúc; phiên Claude song song phải chờ nhau.
- **PLC giả SLMP**: bật ≥ 15 s sau app (driver MC/SLMP lệch khung khi request chồng nhau).
- **Luồng quét mã**: không dùng SendKeys (bộ gõ tiếng Việt đổi ký tự, focus nhảy) → ghi "cần người dùng thử tay".
- **Sửa chữ hiển thị** → chụp cả tiếng Việt và tiếng Anh.
- **Bộ cài**: chụp các trang bộ cài bằng bản build `-TestRoot` (Inno: tìm nút bằng Win32 `EnumChildWindows` lớp
  `TNewButton`, UIA không thấy) — không chạy bộ cài thật trên máy dev.
