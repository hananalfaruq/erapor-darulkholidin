@echo off
chcp 65001 >nul
title E-Rapor — Kembali ke Mode Development
color 0E

echo.
echo  Mengembalikan ke mode development...
echo.

cd /d "%~dp0"

:: Kembalikan .env dari backup
if exist ".env.dev-backup" (
    copy /Y .env.dev-backup .env >nul 2>&1
    echo  [OK] .env dikembalikan ke mode development.
) else (
    powershell -NoProfile -Command "$c = Get-Content '.env' -Raw; $c = $c -replace 'APP_DEBUG=false','APP_DEBUG=true'; $c = $c -replace 'CACHE_STORE=file','CACHE_STORE=database'; Set-Content '.env' $c"
    echo  [OK] APP_DEBUG=true, CACHE_STORE=database.
)

:: Bersihkan cache produksi
php artisan config:clear >nul 2>&1
php artisan route:clear  >nul 2>&1
php artisan view:clear   >nul 2>&1

echo  [OK] Cache produksi dibersihkan.
echo.
echo  Sekarang bisa development seperti biasa.
echo.
pause
