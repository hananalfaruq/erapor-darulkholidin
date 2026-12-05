@echo off
chcp 65001 >nul
title E-Rapor — Optimasi Produksi
color 0A

echo.
echo  ╔══════════════════════════════════════════════╗
echo  ║  OPTIMASI E-RAPOR UNTUK HARI H              ║
echo  ║  Jalankan di folder project (development)    ║
echo  ╚══════════════════════════════════════════════╝
echo.

:: Pindah ke folder project
cd /d "%~dp0\.."

echo [1/5] Mengatur .env ke mode produksi...
:: Backup .env lama
copy .env .env.backup >nul 2>&1

:: Ubah APP_DEBUG ke false
powershell -Command "(Get-Content .env) -replace 'APP_DEBUG=true', 'APP_DEBUG=false' | Set-Content .env"
powershell -Command "(Get-Content .env) -replace 'CACHE_STORE=database', 'CACHE_STORE=file' | Set-Content .env"
echo       APP_DEBUG=false, CACHE_STORE=file

echo [2/5] Membersihkan cache lama...
php artisan cache:clear >nul 2>&1
php artisan config:clear >nul 2>&1
php artisan route:clear >nul 2>&1
php artisan view:clear >nul 2>&1
echo       Cache lama dibersihkan.

echo [3/5] Membuat cache produksi baru...
php artisan config:cache >nul 2>&1
php artisan route:cache >nul 2>&1
php artisan view:cache >nul 2>&1
echo       Config, route, dan view di-cache.

echo [4/5] Memeriksa OPcache...
php -m 2>nul | findstr /I "OPcache" >nul 2>&1
if %errorlevel%==0 (
    echo       OPcache aktif.
) else (
    echo       [WARN] OPcache tidak aktif.
    echo       Untuk mengaktifkan, edit php.ini dan tambahkan:
    echo         zend_extension=opcache
    echo         opcache.enable=1
    echo         opcache.jit=tracing
    echo         opcache.jit_buffer_size=64M
)

echo [5/5] Menjalankan server produksi...
echo.
echo  ╔══════════════════════════════════════════════╗
echo  ║                                              ║
echo  ║   E-Rapor siap PRODUKSI!                     ║
echo  ║   http://127.0.0.1:8000                      ║
echo  ║                                              ║
echo  ║   Akses LAN dari PC lain:                    ║
for /f "tokens=2 delims=:" %%a in ('ipconfig ^| findstr /C:"IPv4"') do (
echo  ║   http://%%a:8000               ║
)
echo  ║                                              ║
echo  ║   Cloudflare Tunnel:                          ║
echo  ║   cloudflared tunnel --url localhost:8000     ║
echo  ║                                              ║
echo  ║   Tekan Ctrl+C untuk berhenti.               ║
echo  ║                                              ║
echo  ╚══════════════════════════════════════════════╝
echo.

:: Buka browser
start "" "http://127.0.0.1:8000"

:: Jalankan server (bind ke semua interface untuk LAN)
php artisan serve --host=0.0.0.0 --port=8000
