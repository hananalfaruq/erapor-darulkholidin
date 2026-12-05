@echo off
chcp 65001 >nul
title E-Rapor Darul Kholidin — Server
color 0A

echo.
echo  ╔══════════════════════════════════════════════╗
echo  ║      E-RAPOR DARUL KHOLIDIN — LAUNCHER      ║
echo  ║     Production-Ready Server (Nginx + PHP)    ║
echo  ╚══════════════════════════════════════════════╝
echo.

:: ============================================
:: KONFIGURASI PATH
:: ============================================
set "BASE_DIR=%~dp0"
set "PHP_DIR=%BASE_DIR%php"
set "PGSQL_DIR=%BASE_DIR%pgsql"
set "NGINX_DIR=%BASE_DIR%nginx"
set "APP_DIR=%BASE_DIR%app"
set "DATA_DIR=%BASE_DIR%data"
set "LOG_DIR=%BASE_DIR%logs"
set "BACKUP_DIR=%APP_DIR%\storage\app\backups"

set "PHP_EXE=%PHP_DIR%\php.exe"
set "PHP_CGI=%PHP_DIR%\php-cgi.exe"
set "PG_CTL=%PGSQL_DIR%\bin\pg_ctl.exe"
set "INITDB=%PGSQL_DIR%\bin\initdb.exe"
set "CREATEDB=%PGSQL_DIR%\bin\createdb.exe"
set "PSQL=%PGSQL_DIR%\bin\psql.exe"
set "NGINX_EXE=%NGINX_DIR%\nginx.exe"

set "DB_NAME=erapor_darulkholidin"
set "DB_USER=postgres"
set "DB_PORT=5433"
set "SERVER_PORT=8000"
set "PHP_CGI_WORKERS=4"

:: Tambahkan PHP dan PostgreSQL ke PATH
set "PATH=%PHP_DIR%;%PGSQL_DIR%\bin;%NGINX_DIR%;%PATH%"

:: Pastikan folder logs ada
if not exist "%LOG_DIR%" mkdir "%LOG_DIR%"
if not exist "%BACKUP_DIR%" mkdir "%BACKUP_DIR%"

:: ============================================
:: CEK KOMPONEN
:: ============================================
echo [1/8] Memeriksa komponen...

if not exist "%PHP_EXE%" (
    echo  [ERROR] PHP tidak ditemukan di: %PHP_DIR%
    echo  Jalankan build.ps1 terlebih dahulu.
    pause & exit /b 1
)
if not exist "%PG_CTL%" (
    echo  [ERROR] PostgreSQL tidak ditemukan di: %PGSQL_DIR%
    echo  Jalankan build.ps1 terlebih dahulu.
    pause & exit /b 1
)
if not exist "%NGINX_EXE%" (
    echo  [ERROR] Nginx tidak ditemukan di: %NGINX_DIR%
    echo  Jalankan build.ps1 terlebih dahulu.
    pause & exit /b 1
)

echo        PHP       : OK
echo        PostgreSQL: OK
echo        Nginx     : OK

:: ============================================
:: INISIALISASI DATABASE (Pertama kali)
:: ============================================
if not exist "%DATA_DIR%\PG_VERSION" (
    echo.
    echo [2/8] Inisialisasi database PostgreSQL (pertama kali)...
    "%INITDB%" -D "%DATA_DIR%" -U %DB_USER% -E UTF8 --locale=C -A trust >"%LOG_DIR%\initdb.log" 2>&1
    if errorlevel 1 (
        echo  [ERROR] Gagal inisialisasi database. Lihat logs\initdb.log
        pause & exit /b 1
    )
    echo        Database diinisialisasi.

    :: Konfigurasi PostgreSQL untuk performa & koneksi LAN
    (
        echo.
        echo # === E-Rapor Production Config ===
        echo port = %DB_PORT%
        echo listen_addresses = '*'
        echo max_connections = 50
        echo shared_buffers = 128MB
        echo work_mem = 8MB
        echo effective_cache_size = 256MB
        echo maintenance_work_mem = 64MB
        echo synchronous_commit = on
        echo checkpoint_completion_target = 0.9
        echo random_page_cost = 1.1
        echo log_destination = 'stderr'
        echo logging_collector = off
    ) >> "%DATA_DIR%\postgresql.conf"

    :: Izinkan koneksi dari jaringan lokal
    (
        echo.
        echo # Izinkan koneksi dari LAN
        echo host all all 0.0.0.0/0 trust
        echo host all all ::/0 trust
    ) >> "%DATA_DIR%\pg_hba.conf"
) else (
    echo [2/8] Database PostgreSQL sudah ada.
)

:: ============================================
:: START POSTGRESQL
:: ============================================
echo [3/8] Menjalankan PostgreSQL (port %DB_PORT%)...

"%PG_CTL%" status -D "%DATA_DIR%" >nul 2>&1
if %errorlevel%==0 (
    echo        PostgreSQL sudah berjalan.
) else (
    "%PG_CTL%" start -D "%DATA_DIR%" -l "%LOG_DIR%\postgresql.log" -w -t 30 >nul 2>&1
    if errorlevel 1 (
        echo  [ERROR] Gagal menjalankan PostgreSQL. Lihat logs\postgresql.log
        pause & exit /b 1
    )
    echo        PostgreSQL berhasil dijalankan.
)

:: ============================================
:: BUAT DATABASE (Jika belum ada)
:: ============================================
echo [4/8] Memeriksa database...

"%PSQL%" -U %DB_USER% -p %DB_PORT% -lqt 2>nul | findstr /C:"%DB_NAME%" >nul 2>&1
if errorlevel 1 (
    echo        Membuat database %DB_NAME%...
    "%CREATEDB%" -U %DB_USER% -p %DB_PORT% %DB_NAME% >nul 2>&1
    if errorlevel 1 (
        echo  [ERROR] Gagal membuat database.
        pause & exit /b 1
    )
    echo        Database %DB_NAME% berhasil dibuat.
) else (
    echo        Database %DB_NAME% sudah ada.
)

:: ============================================
:: MIGRASI LARAVEL
:: ============================================
echo [5/8] Menjalankan migrasi Laravel...

cd /d "%APP_DIR%"
"%PHP_EXE%" artisan migrate --force --no-interaction >"%LOG_DIR%\migrate.log" 2>&1
if errorlevel 1 (
    echo  [WARNING] Migrasi mungkin gagal. Lihat logs\migrate.log
) else (
    echo        Migrasi selesai.
)

:: ============================================
:: OPTIMASI LARAVEL (Production Caching)
:: ============================================
echo [6/8] Mengoptimasi Laravel untuk produksi...

cd /d "%APP_DIR%"
"%PHP_EXE%" artisan config:cache  >nul 2>&1
"%PHP_EXE%" artisan route:cache   >nul 2>&1
"%PHP_EXE%" artisan view:cache    >nul 2>&1
echo        Config, route, dan view di-cache.

:: ============================================
:: GENERATE NGINX CONFIG
:: ============================================
echo [7/8] Menyiapkan Nginx...

:: Buat nginx.conf dengan path absolut yang benar
set "APP_PUBLIC=%APP_DIR%\public"
:: Ganti backslash ke forward slash untuk Nginx
set "APP_PUBLIC_UNIX=%APP_PUBLIC:\=/%"
set "LOG_DIR_UNIX=%LOG_DIR:\=/%"
set "NGINX_DIR_UNIX=%NGINX_DIR:\=/%"

(
    echo worker_processes 2;
    echo.
    echo events {
    echo     worker_connections 128;
    echo }
    echo.
    echo http {
    echo     include       mime.types;
    echo     default_type  application/octet-stream;
    echo     sendfile      on;
    echo     tcp_nopush    on;
    echo     tcp_nodelay   on;
    echo     keepalive_timeout  65;
    echo     types_hash_max_size 2048;
    echo     client_max_body_size 100M;
    echo.
    echo     # Gzip compression
    echo     gzip on;
    echo     gzip_types text/plain text/css application/json application/javascript text/xml;
    echo     gzip_min_length 1000;
    echo.
    echo     # PHP-CGI worker pool ^(round-robin^)
    echo     upstream php_workers {
) > "%NGINX_DIR%\conf\nginx.conf"

:: Tambahkan setiap PHP-CGI worker ke upstream
set /a "CGI_PORT_START=9001"
for /L %%i in (1,1,%PHP_CGI_WORKERS%) do (
    set /a "CGI_PORT=%CGI_PORT_START% + %%i - 1"
    call echo         server 127.0.0.1:%%CGI_PORT%%;
) >> "%NGINX_DIR%\conf\nginx.conf"

(
    echo     }
    echo.
    echo     server {
    echo         listen %SERVER_PORT%;
    echo         server_name localhost;
    echo         root "%APP_PUBLIC_UNIX%";
    echo         index index.php;
    echo.
    echo         access_log "%LOG_DIR_UNIX%/nginx_access.log";
    echo         error_log  "%LOG_DIR_UNIX%/nginx_error.log";
    echo.
    echo         # Static files — langsung dilayani Nginx ^(cepat^)
    echo         location ~* \.(js^|css^|png^|jpg^|jpeg^|gif^|ico^|svg^|woff2?^|ttf^|eot)$ {
    echo             expires 7d;
    echo             add_header Cache-Control "public, immutable";
    echo             try_files $uri =404;
    echo         }
    echo.
    echo         location / {
    echo             try_files $uri $uri/ /index.php?$query_string;
    echo         }
    echo.
    echo         location ~ \.php$ {
    echo             fastcgi_pass   php_workers;
    echo             fastcgi_index  index.php;
    echo             fastcgi_param  SCRIPT_FILENAME $document_root$fastcgi_script_name;
    echo             include        fastcgi_params;
    echo             fastcgi_read_timeout 120s;
    echo             fastcgi_connect_timeout 10s;
    echo             fastcgi_buffer_size 16k;
    echo             fastcgi_buffers 4 16k;
    echo         }
    echo     }
    echo }
) >> "%NGINX_DIR%\conf\nginx.conf"

echo        Nginx dikonfigurasi (%PHP_CGI_WORKERS% PHP workers^).

:: ============================================
:: START NGINX + PHP-CGI WORKERS
:: ============================================
echo [8/8] Menjalankan Nginx + PHP-CGI workers...

:: Hentikan proses lama jika ada
taskkill /F /IM nginx.exe >nul 2>&1
taskkill /F /IM php-cgi.exe >nul 2>&1
timeout /t 1 /nobreak >nul

:: Jalankan PHP-CGI workers (masing-masing di port berbeda)
set "PHP_FCGI_MAX_REQUESTS=0"

set /a "CGI_PORT_START=9001"
for /L %%i in (1,1,%PHP_CGI_WORKERS%) do (
    set /a "CGI_PORT=%CGI_PORT_START% + %%i - 1"
    call start "PHP-CGI Worker %%i" /B /MIN "%PHP_CGI%" -b 127.0.0.1:%%CGI_PORT%%
)
echo        %PHP_CGI_WORKERS% PHP-CGI workers dijalankan.

:: Tunggu PHP-CGI siap
timeout /t 2 /nobreak >nul

:: Jalankan Nginx
cd /d "%NGINX_DIR%"
start "Nginx" /B /MIN "%NGINX_EXE%"
echo        Nginx dijalankan pada port %SERVER_PORT%.

echo.
echo  ╔══════════════════════════════════════════════╗
echo  ║                                              ║
echo  ║   E-Rapor SIAP PRODUKSI!                     ║
echo  ║                                              ║
echo  ║   Akses lokal:                                ║
echo  ║   http://127.0.0.1:%SERVER_PORT%                     ║
echo  ║                                              ║
echo  ║   Akses dari PC lain (LAN):                   ║
echo  ║   http://[IP-KOMPUTER-INI]:%SERVER_PORT%             ║
echo  ║                                              ║
echo  ║   Mode: Nginx + %PHP_CGI_WORKERS% PHP Workers (Concurrent) ║
echo  ║   Database: PostgreSQL (port %DB_PORT%)             ║
echo  ║                                              ║
echo  ║   Tekan ENTER untuk menghentikan server.     ║
echo  ║                                              ║
echo  ╚══════════════════════════════════════════════╝
echo.

:: Tampilkan IP komputer
echo  IP Address komputer ini:
for /f "tokens=2 delims=:" %%a in ('ipconfig ^| findstr /C:"IPv4"') do echo   %%a
echo.

:: Buka browser otomatis
start "" "http://127.0.0.1:%SERVER_PORT%"

:: Tunggu user menekan Enter untuk stop
pause >nul

:: Hentikan semua server
echo.
echo  Menghentikan server...
call "%BASE_DIR%stop.bat"
