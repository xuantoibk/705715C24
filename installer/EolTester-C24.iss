; Bộ cài máy C24 (705715-C24) — phần riêng máy. Logic dùng chung ở EolTester.Platform\tools\installer\EolTester.Common.iss.
; Build: EolTester.Platform\tools\installer\Build-Installer.ps1 -IssFile <file này>  (sau khi publish APP).
; AppGuid KHÔNG ĐƯỢC ĐỔI — Windows dựa vào nó để nhận bản mới là "cập nhật" của bản đã cài.

#define AppGuid "2B719450-7570-411F-83BE-2C1C20A03DC4"
#define ProductTitle "EOL Tester C24"
#define OutputName "EOL-Tester-C24"
#define DataFolderName "EolTester-C24"
; Phải trùng SingleInstanceMutexName trong src\EolTester.App\App.xaml.cs
#define AppMutexName "EolTester705715_SingleInstance_7C2A9E3B-4F1D-4B8A-9E5C-2D6F8A1B3C7E"
#define SourceDir "..\APP"
#define SetupIcon "..\src\EolTester.App\Assets\Logo3.ico"

#include "..\..\EolTester.Platform\tools\installer\EolTester.Common.iss"
