@echo off
chcp 65001 >nul
title E-Rapor — Menghentikan Server

set "BASE_DIR=%~dp0"
set "PGSQL_DIR=%BASE_DIR%pgsql"
set "DATA_DIR=%BASE_DIR%data"
set "NGINX_DIR=%BASE_DIR%nginx"
set "PG_CTL=%PGSQL_DIR%\bin\pg_ctl.exe"

echo.
echo  Menghentikan E-Rapor Server...
echo.

:: Hentikan Nginx
taskkill /F /IM nginx.exe >nul 2>&1
echo  [OK] Nginx dihentikan.

:: Hentikan semua PHP-CGI workers
taskkill /F /IM php-cgi.exe >nul 2>&1
echo  [OK] PHP-CGI workers dihentikan.

:: Hentikan PostgreSQL
if exist "%PG_CTL%" (
    "%PG_CTL%" stop -D "%DATA_DIR%" -m fast >nul 2>&1
    if %errorlevel%==0 (
        echo  [OK] PostgreSQL dihentikan.
    ) else (
        echo  [--] PostgreSQL sudah tidak berjalan.
    )
) else (
    echo  [--] PostgreSQL tidak ditemukan.
)

echo.
echo  Semua server berhasil dihentikan.
echo.
if "%1"=="" pause
