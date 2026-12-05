@echo off
chcp 65001 >nul
title E-Rapor Darul Kholidin — HARI H
color 0A

echo.
echo  ========================================
echo    E-RAPOR DARUL KHOLIDIN - SERVER HARI H
echo  ========================================
echo.

:: Pindah ke folder project
cd /d "%~dp0"

:: ============================================
:: 1. BACKUP .ENV & SET PRODUKSI
:: ============================================
echo [1/5] Mengatur mode produksi...

:: Backup .env
if not exist ".env.dev-backup" copy .env .env.dev-backup >nul 2>&1

:: Set production settings via PowerShell (escape $ dengan backtick)
powershell -NoProfile -Command "$c = Get-Content '.env' -Raw; $c = $c -replace 'APP_DEBUG=true','APP_DEBUG=false'; $c = $c -replace 'CACHE_STORE=database','CACHE_STORE=file'; Set-Content '.env' $c"

echo       APP_DEBUG=false
echo       CACHE_STORE=file

:: ============================================
:: 2. CACHE LARAVEL
:: ============================================
echo [2/5] Membuat cache produksi...

php artisan config:clear  >nul 2>&1
php artisan route:clear   >nul 2>&1
php artisan view:clear    >nul 2>&1
php artisan cache:clear   >nul 2>&1

php artisan config:cache  >nul 2>&1
php artisan route:cache   >nul 2>&1
php artisan view:cache    >nul 2>&1

echo       Config, route, view ter-cache.

:: ============================================
:: 3. CEK OPCACHE
:: ============================================
echo [3/5] Memeriksa OPcache...
php -m 2>nul | findstr /I "OPcache" >nul 2>&1
if %errorlevel%==0 (
    echo       OPcache AKTIF - performa optimal!
) else (
    echo       [!] OPcache belum aktif.
)

:: ============================================
:: 4. TAMPILKAN INFO AKSES
:: ============================================
echo [4/5] Informasi akses...
echo.
echo  ========================================
echo.
echo   AKSES LOKAL (browser di PC ini):
echo   http://127.0.0.1:8000
echo.
echo   AKSES LAN (guru di sekitar/WiFi sama):

for /f "tokens=2 delims=:" %%a in ('ipconfig ^| findstr /C:"IPv4"') do (
    echo   http://%%a:8000
)

echo.
echo   AKSES JARAK JAUH (guru di luar):
echo   Buka CMD BARU, ketik:
echo   cloudflared tunnel --url http://localhost:8000
echo   Lalu bagikan URL yang muncul ke guru.
echo.
echo  ========================================
echo.

:: ============================================
:: 5. JALANKAN SERVER
:: ============================================
echo [5/5] Menjalankan server...
echo       Server berjalan. Jangan tutup jendela ini!
echo       Tekan Ctrl+C untuk berhenti.
echo.

:: Buka browser
start "" "http://127.0.0.1:8000"

:: Jalankan server (0.0.0.0 agar bisa diakses dari LAN)
php artisan serve --host=0.0.0.0 --port=8000

:: Jika server berhenti/gagal, jangan langsung tutup
echo.
echo  Server berhenti.
pause
