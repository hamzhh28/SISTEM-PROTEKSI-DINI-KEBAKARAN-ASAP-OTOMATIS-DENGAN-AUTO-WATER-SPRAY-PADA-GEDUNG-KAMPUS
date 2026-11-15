@echo off
setlocal
cd /d "%~dp0"
echo === Memeriksa Flutter SDK ===
where flutter >nul 2>nul
if errorlevel 1 (
  echo Flutter belum tersedia di PATH. Instal Flutter SDK dan Dart/Flutter extension di VS Code.
  pause
  exit /b 1
)
echo === Menyiapkan berkas platform Android dan Web ===
flutter create --platforms=android,web --project-name proteksi_dini_kebakaran .
if errorlevel 1 goto failed
echo === Memasang dependency ===
flutter pub get
if errorlevel 1 goto failed
echo.
echo Selesai! Buka folder ini di VS Code lalu tekan F5.
echo Jika Android belum muncul, buka emulator atau sambungkan HP dengan USB Debugging.
pause
exit /b 0
:failed
echo Ada masalah pada setup. Periksa output di atas.
pause
exit /b 1
