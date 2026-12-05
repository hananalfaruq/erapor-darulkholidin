@echo off
chcp 65001 >nul
title E-Rapor — Preflight Check
color 0E

echo.
echo  ╔══════════════════════════════════════════════╗
echo  ║   E-RAPOR DARUL KHOLIDIN — PREFLIGHT CHECK  ║
echo  ║   Jalankan sebelum Hari H penginputan rapor  ║
echo  ╚══════════════════════════════════════════════╝
echo.

set "PASS=0"
set "WARN=0"
set "FAIL=0"

:: ============================================
:: 1. Cek PHP
:: ============================================
echo [1] PHP...
php -v >nul 2>&1
if %errorlevel%==0 (
    echo     [PASS] PHP tersedia
    set /a PASS+=1
) else (
    echo     [FAIL] PHP tidak ditemukan di PATH
    set /a FAIL+=1
)

:: ============================================
:: 2. Cek PostgreSQL
:: ============================================
echo [2] PostgreSQL...
pg_isready >nul 2>&1
if %errorlevel%==0 (
    echo     [PASS] PostgreSQL berjalan
    set /a PASS+=1
) else (
    echo     [FAIL] PostgreSQL tidak berjalan
    set /a FAIL+=1
)

:: ============================================
:: 3. Cek Koneksi Database
:: ============================================
echo [3] Koneksi Database...
php artisan db:monitor >nul 2>&1
if %errorlevel%==0 (
    echo     [PASS] Database terhubung
    set /a PASS+=1
) else (
    echo     [WARN] Tidak bisa cek koneksi database (manual check: php artisan tinker)
    set /a WARN+=1
)

:: ============================================
:: 4. Cek OPcache
:: ============================================
echo [4] OPcache...
php -m 2>nul | findstr /I "OPcache" >nul 2>&1
if %errorlevel%==0 (
    echo     [PASS] OPcache aktif
    set /a PASS+=1
) else (
    echo     [WARN] OPcache tidak aktif - performa akan lebih lambat
    echo            Aktifkan di php.ini: zend_extension=opcache
    set /a WARN+=1
)

:: ============================================
:: 5. Cek Extension pdo_pgsql
:: ============================================
echo [5] Extension pdo_pgsql...
php -m 2>nul | findstr /I "pdo_pgsql" >nul 2>&1
if %errorlevel%==0 (
    echo     [PASS] pdo_pgsql tersedia
    set /a PASS+=1
) else (
    echo     [FAIL] pdo_pgsql tidak tersedia - aplikasi tidak bisa jalan!
    set /a FAIL+=1
)

:: ============================================
:: 6. Cek APP_DEBUG
:: ============================================
echo [6] Mode Debug...
findstr /C:"APP_DEBUG=false" .env >nul 2>&1
if %errorlevel%==0 (
    echo     [PASS] APP_DEBUG=false (production)
    set /a PASS+=1
) else (
    echo     [WARN] APP_DEBUG=true - ubah ke false untuk hari H!
    echo            Edit .env: APP_DEBUG=false
    set /a WARN+=1
)

:: ============================================
:: 7. Cek Laravel Caching
:: ============================================
echo [7] Laravel Cache...
if exist "bootstrap\cache\config.php" (
    echo     [PASS] Config cache ada
    set /a PASS+=1
) else (
    echo     [WARN] Config belum di-cache
    echo            Jalankan: php artisan config:cache
    set /a WARN+=1
)

if exist "bootstrap\cache\routes-v7.php" (
    echo     [PASS] Route cache ada
    set /a PASS+=1
) else (
    echo     [WARN] Route belum di-cache
    echo            Jalankan: php artisan route:cache
    set /a WARN+=1
)

:: ============================================
:: 8. Cek Storage Permission
:: ============================================
echo [8] Storage Directory...
if exist "storage\logs" (
    echo     [PASS] Storage directory ada
    set /a PASS+=1
) else (
    echo     [FAIL] storage\logs tidak ada
    set /a FAIL+=1
)

:: ============================================
:: 9. Cek Firewall (port 8000)
:: ============================================
echo [9] Network Port 8000...
netstat -an 2>nul | findstr ":8000.*LISTEN" >nul 2>&1
if %errorlevel%==0 (
    echo     [PASS] Port 8000 sudah LISTEN (server berjalan)
    set /a PASS+=1
) else (
    echo     [INFO] Port 8000 belum LISTEN (server belum dijalankan)
    set /a WARN+=1
)

:: ============================================
:: 10. Cek IP Address
:: ============================================
echo [10] IP Address Lokal...
echo     Alamat IP komputer ini:
for /f "tokens=2 delims=:" %%a in ('ipconfig ^| findstr /C:"IPv4"') do (
    echo       %%a
)
echo     Guru LAN akses via: http://[IP-DI-ATAS]:8000
set /a PASS+=1

:: ============================================
:: RINGKASAN
:: ============================================
echo.
echo  ╔══════════════════════════════════════════════╗
echo  ║   HASIL PREFLIGHT CHECK                     ║
echo  ╠══════════════════════════════════════════════╣
echo  ║   PASS : %PASS%                                     ║
echo  ║   WARN : %WARN%                                     ║
echo  ║   FAIL : %FAIL%                                     ║
echo  ╚══════════════════════════════════════════════╝
echo.

if %FAIL% gtr 0 (
    echo  [!] Ada masalah KRITIS yang harus diperbaiki sebelum hari H!
    color 0C
) else if %WARN% gtr 0 (
    echo  [!] Ada peringatan — perbaiki untuk performa optimal.
    echo.
    echo  Quick Fix - Jalankan perintah ini untuk optimasi:
    echo.
    echo    1. Edit .env: APP_DEBUG=false
    echo    2. php artisan config:cache
    echo    3. php artisan route:cache
    echo    4. php artisan view:cache
    echo.
    color 0E
) else (
    echo  [OK] Semua pengecekan LULUS! Siap untuk hari H.
    color 0A
)

echo.
pause
