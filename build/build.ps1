#Requires -Version 5.1
<#
.SYNOPSIS
    Build script untuk membuat E-Rapor Darul Kholidin portable package.

.DESCRIPTION
    Mengunduh PHP, PostgreSQL, dan Nginx portable, lalu merakit seluruh
    aplikasi menjadi satu folder siap produksi yang bisa dijalankan di PC
    mana pun tanpa install apa pun.

    Web server menggunakan Nginx + PHP-CGI (multi-worker) agar bisa
    melayani 10-20 pengguna bersamaan tanpa antri.

.NOTES
    Jalankan dari root project: .\build\build.ps1
    Hasil build ada di: build\dist\erapor-portable\
#>

param(
    [string]$PhpVersion   = "8.4.8",
    [string]$PgsqlVersion = "17.5-1",
    [string]$NginxVersion = "1.27.4",
    [string]$OutputDir    = "$PSScriptRoot\dist\erapor-portable"
)

$ErrorActionPreference = "Stop"
$ProgressPreference    = "SilentlyContinue"

# ============================================
# KONFIGURASI
# ============================================
$ProjectRoot = (Resolve-Path "$PSScriptRoot\..").Path
$DownloadDir = "$PSScriptRoot\downloads"
$PhpZipUrl   = "https://windows.php.net/downloads/releases/php-${PhpVersion}-nts-Win32-vs17-x64.zip"
$PgsqlZipUrl = "https://get.enterprisedb.com/postgresql/postgresql-${PgsqlVersion}-windows-x64-binaries.zip"
$NginxZipUrl = "https://nginx.org/download/nginx-${NginxVersion}.zip"
$PhpZip      = "$DownloadDir\php.zip"
$PgsqlZip    = "$DownloadDir\pgsql.zip"
$NginxZip    = "$DownloadDir\nginx.zip"

Write-Host ""
Write-Host "  ==========================================" -ForegroundColor Green
Write-Host "  E-RAPOR DARUL KHOLIDIN — PRODUCTION BUILD" -ForegroundColor Green
Write-Host "  ==========================================" -ForegroundColor Green
Write-Host ""
Write-Host "  PHP Version    : $PhpVersion"
Write-Host "  PostgreSQL     : $PgsqlVersion"
Write-Host "  Nginx          : $NginxVersion"
Write-Host "  Output         : $OutputDir"
Write-Host ""

# ============================================
# 1. BUAT DIREKTORI
# ============================================
Write-Host "[1/9] Menyiapkan direktori..." -ForegroundColor Cyan

if (Test-Path $OutputDir) {
    Write-Host "       Menghapus build lama..."
    Remove-Item -Recurse -Force $OutputDir
}

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
New-Item -ItemType Directory -Force -Path $DownloadDir | Out-Null
New-Item -ItemType Directory -Force -Path "$OutputDir\logs" | Out-Null

# ============================================
# 2. UNDUH PHP
# ============================================
Write-Host "[2/9] Mengunduh PHP $PhpVersion..." -ForegroundColor Cyan

if (-not (Test-Path $PhpZip)) {
    try {
        Invoke-WebRequest -Uri $PhpZipUrl -OutFile $PhpZip -UseBasicParsing
        Write-Host "       PHP berhasil diunduh."
    } catch {
        Write-Host "       [ERROR] Gagal mengunduh PHP dari: $PhpZipUrl" -ForegroundColor Red
        Write-Host "       Unduh manual ke: $PhpZip" -ForegroundColor Yellow
        exit 1
    }
} else {
    Write-Host "       PHP sudah ada (cache)."
}

# ============================================
# 3. UNDUH POSTGRESQL
# ============================================
Write-Host "[3/9] Mengunduh PostgreSQL $PgsqlVersion..." -ForegroundColor Cyan

if (-not (Test-Path $PgsqlZip)) {
    try {
        Invoke-WebRequest -Uri $PgsqlZipUrl -OutFile $PgsqlZip -UseBasicParsing
        Write-Host "       PostgreSQL berhasil diunduh."
    } catch {
        Write-Host "       [ERROR] Gagal mengunduh PostgreSQL dari: $PgsqlZipUrl" -ForegroundColor Red
        Write-Host "       Unduh manual ke: $PgsqlZip" -ForegroundColor Yellow
        exit 1
    }
} else {
    Write-Host "       PostgreSQL sudah ada (cache)."
}

# ============================================
# 4. UNDUH NGINX
# ============================================
Write-Host "[4/9] Mengunduh Nginx $NginxVersion..." -ForegroundColor Cyan

if (-not (Test-Path $NginxZip)) {
    try {
        Invoke-WebRequest -Uri $NginxZipUrl -OutFile $NginxZip -UseBasicParsing
        Write-Host "       Nginx berhasil diunduh."
    } catch {
        Write-Host "       [ERROR] Gagal mengunduh Nginx dari: $NginxZipUrl" -ForegroundColor Red
        Write-Host "       Unduh manual ke: $NginxZip" -ForegroundColor Yellow
        exit 1
    }
} else {
    Write-Host "       Nginx sudah ada (cache)."
}

# ============================================
# 5. EKSTRAK PHP
# ============================================
Write-Host "[5/9] Mengekstrak & mengkonfigurasi PHP..." -ForegroundColor Cyan

$phpDest = "$OutputDir\php"
Expand-Archive -Path $PhpZip -DestinationPath $phpDest -Force

# Buat php.ini production-optimized
$phpIniSrc = "$phpDest\php.ini-production"
$phpIniDst = "$phpDest\php.ini"

if (Test-Path $phpIniSrc) {
    Copy-Item $phpIniSrc $phpIniDst
} else {
    Set-Content -Path $phpIniDst -Value ""
}

$iniContent = Get-Content $phpIniDst -Raw

# Set extension_dir
$iniContent = $iniContent -replace ';?\s*extension_dir\s*=\s*"ext"', 'extension_dir = "ext"'

# Aktifkan extensions
$extensions = @(
    "curl", "fileinfo", "gd", "intl", "mbstring", "exif",
    "openssl", "pdo_pgsql", "pdo_sqlite", "pgsql", "sqlite3", "zip", "opcache"
)

foreach ($ext in $extensions) {
    $iniContent = $iniContent -replace ";\s*extension=$ext", "extension=$ext"
}

foreach ($ext in $extensions) {
    if ($iniContent -notmatch "(?m)^\s*extension=$ext") {
        $iniContent += "`nextension=$ext"
    }
}

# OPcache uncomment
$iniContent = $iniContent -replace ";\s*zend_extension=opcache", "zend_extension=opcache"
if ($iniContent -notmatch "(?m)^\s*zend_extension=opcache") {
    $iniContent += "`nzend_extension=opcache"
}

# Tambahkan pengaturan production-optimized
$extraIni = @"

; === E-Rapor Production Settings ===
memory_limit = 256M
upload_max_filesize = 100M
post_max_size = 110M
max_execution_time = 120
max_input_vars = 5000
date.timezone = Asia/Jakarta
realpath_cache_size = 4096k
realpath_cache_ttl = 600

; === OPcache (KRITIS untuk performa) ===
opcache.enable = 1
opcache.enable_cli = 0
opcache.memory_consumption = 128
opcache.interned_strings_buffer = 8
opcache.max_accelerated_files = 10000
opcache.validate_timestamps = 0
opcache.revalidate_freq = 0
opcache.save_comments = 1
opcache.jit = tracing
opcache.jit_buffer_size = 64M

; === FastCGI Settings ===
cgi.fix_pathinfo = 0
fastcgi.impersonate = 1
"@

$iniContent += $extraIni
Set-Content -Path $phpIniDst -Value $iniContent

Write-Host "       PHP + OPcache + JIT dikonfigurasi."

# ============================================
# 6. EKSTRAK POSTGRESQL
# ============================================
Write-Host "[6/9] Mengekstrak PostgreSQL..." -ForegroundColor Cyan

$pgsqlTemp = "$DownloadDir\pgsql_temp"
if (Test-Path $pgsqlTemp) { Remove-Item -Recurse -Force $pgsqlTemp }

Expand-Archive -Path $PgsqlZip -DestinationPath $pgsqlTemp -Force

$pgsqlSrc = Get-ChildItem -Path $pgsqlTemp -Directory | Where-Object { $_.Name -eq "pgsql" } | Select-Object -First 1
if ($pgsqlSrc) {
    Copy-Item -Recurse -Force "$($pgsqlSrc.FullName)\*" "$OutputDir\pgsql\"
} else {
    Copy-Item -Recurse -Force "$pgsqlTemp\*" "$OutputDir\pgsql\"
}

Remove-Item -Recurse -Force $pgsqlTemp -ErrorAction SilentlyContinue
Write-Host "       PostgreSQL diekstrak."

# ============================================
# 7. EKSTRAK NGINX
# ============================================
Write-Host "[7/9] Mengekstrak Nginx..." -ForegroundColor Cyan

$nginxTemp = "$DownloadDir\nginx_temp"
if (Test-Path $nginxTemp) { Remove-Item -Recurse -Force $nginxTemp }

Expand-Archive -Path $NginxZip -DestinationPath $nginxTemp -Force

# Nginx zip biasanya mengandung folder nginx-x.x.x
$nginxSrc = Get-ChildItem -Path $nginxTemp -Directory | Select-Object -First 1
if ($nginxSrc) {
    Copy-Item -Recurse -Force "$($nginxSrc.FullName)\*" "$OutputDir\nginx\"
} else {
    Copy-Item -Recurse -Force "$nginxTemp\*" "$OutputDir\nginx\"
}

Remove-Item -Recurse -Force $nginxTemp -ErrorAction SilentlyContinue
Write-Host "       Nginx diekstrak."

# ============================================
# 8. COPY APLIKASI LARAVEL
# ============================================
Write-Host "[8/9] Menyalin aplikasi Laravel..." -ForegroundColor Cyan

$appDest = "$OutputDir\app"

$includeDirs  = @("app", "bootstrap", "config", "database", "public", "resources", "routes", "storage", "vendor")
$includeFiles = @("artisan", "composer.json", "composer.lock")

New-Item -ItemType Directory -Force -Path $appDest | Out-Null

foreach ($dir in $includeDirs) {
    $src = "$ProjectRoot\$dir"
    if (Test-Path $src) {
        Copy-Item -Recurse -Force $src "$appDest\$dir"
    }
}

foreach ($file in $includeFiles) {
    $src = "$ProjectRoot\$file"
    if (Test-Path $src) {
        Copy-Item -Force $src "$appDest\$file"
    }
}

# Pastikan storage directories ada
$storageDirs = @(
    "$appDest\storage\app\backups",
    "$appDest\storage\app\public",
    "$appDest\storage\framework\cache\data",
    "$appDest\storage\framework\sessions",
    "$appDest\storage\framework\testing",
    "$appDest\storage\framework\views",
    "$appDest\storage\logs"
)

foreach ($dir in $storageDirs) {
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
}

# Buat .env production-ready
$envContent = @"
APP_NAME="E-Rapor Darul Kholidin"
APP_ENV=production
APP_KEY=
APP_DEBUG=false
APP_URL=http://127.0.0.1:8000

APP_LOCALE=id
APP_FALLBACK_LOCALE=en

APP_MAINTENANCE_DRIVER=file
BCRYPT_ROUNDS=12

LOG_CHANNEL=single
LOG_LEVEL=error

DB_CONNECTION=pgsql
DB_HOST=127.0.0.1
DB_PORT=5433
DB_DATABASE=erapor_darulkholidin
DB_USERNAME=postgres
DB_PASSWORD=

SESSION_DRIVER=file
SESSION_LIFETIME=720

BROADCAST_CONNECTION=log
FILESYSTEM_DISK=local
QUEUE_CONNECTION=sync
CACHE_STORE=file
"@

Set-Content -Path "$appDest\.env" -Value $envContent

# Generate APP_KEY
Push-Location $appDest
& "$phpDest\php.exe" artisan key:generate --force --no-interaction 2>$null
Pop-Location

Write-Host "       Aplikasi Laravel disalin dan dikonfigurasi."

# ============================================
# 9. COPY LAUNCHER SCRIPTS
# ============================================
Write-Host "[9/9] Menyalin launcher scripts..." -ForegroundColor Cyan

Copy-Item -Force "$PSScriptRoot\start.bat" "$OutputDir\start.bat"
Copy-Item -Force "$PSScriptRoot\stop.bat"  "$OutputDir\stop.bat"

Write-Host "       Launcher scripts disalin."

# ============================================
# SELESAI
# ============================================
$totalSize = (Get-ChildItem -Recurse -File $OutputDir | Measure-Object -Property Length -Sum).Sum
$sizeMB = [math]::Round($totalSize / 1MB, 1)

Write-Host ""
Write-Host "  ==========================================" -ForegroundColor Green
Write-Host "  BUILD SELESAI! (Production-Ready)" -ForegroundColor Green
Write-Host "  ==========================================" -ForegroundColor Green
Write-Host ""
Write-Host "  Output   : $OutputDir" -ForegroundColor Yellow
Write-Host "  Ukuran   : $sizeMB MB" -ForegroundColor Yellow
Write-Host ""
Write-Host "  Komponen:" -ForegroundColor Cyan
Write-Host "    PHP $PhpVersion + OPcache + JIT"
Write-Host "    PostgreSQL $PgsqlVersion (tuned)"
Write-Host "    Nginx $NginxVersion (4 PHP-CGI workers)"
Write-Host ""
Write-Host "  Langkah selanjutnya:" -ForegroundColor Cyan
Write-Host "  1. Salin folder 'erapor-portable' ke PC server"
Write-Host "  2. Double-click 'start.bat' untuk menjalankan"
Write-Host "  3. Buka browser ke http://127.0.0.1:8000"
Write-Host "  4. Bagikan IP komputer + port ke guru via LAN"
Write-Host "  5. Untuk akses remote: jalankan cloudflared tunnel"
Write-Host ""
