<#
.SYNOPSIS
  Reemplaza por completo la base de Railway con la base local.

.DESCRIPTION
  1. Hace un dump fresco de la base local (o usa -DumpFile).
  2. Respalda la base actual de Railway en backups\railway-<fecha>.sql.
  3. Pide confirmación escribiendo el nombre de la base.
  4. DROP + CREATE de la base en Railway e importa el dump.
  5. Compara la cantidad de filas tabla por tabla entre local y Railway.

  Credenciales en .env.railway (ver .env.railway.example).

.EXAMPLE
  .\scripts\db\restore-railway.ps1
.EXAMPLE
  .\scripts\db\restore-railway.ps1 -DumpFile backups\local-20261211-153000.sql -SkipRailwayBackup
#>
param(
    [string]$DumpFile,
    [switch]$SkipRailwayBackup,
    [switch]$Force
)

. "$PSScriptRoot\common.ps1"

$local   = Get-LocalDbConfig
$railway = Get-RailwayDbConfig
$backups = Initialize-BackupDir
$ts      = New-Timestamp

# ── 0. Conexión a Railway ────────────────────────────────────────────────────
Write-Host "Probando conexión a Railway ($($railway.Host):$($railway.Port)) ..." -ForegroundColor Cyan
$version = Invoke-MySql -Conn $railway -Raw -Sql 'SELECT VERSION();'
Write-Host "  MySQL $version" -ForegroundColor DarkGray

# ── 1. Dump local ────────────────────────────────────────────────────────────
if ($DumpFile) {
    $DumpFile = (Resolve-Path $DumpFile).Path
    Write-Host "Usando dump existente: $DumpFile" -ForegroundColor Cyan
} else {
    $DumpFile = Join-Path $backups "local-$ts.sql"
    Write-Host "Dump de la base local $($local.Database) ..." -ForegroundColor Cyan
    Invoke-MySqlDump -Conn $local -OutFile $DumpFile
    Write-Host "  -> $DumpFile ($([math]::Round((Get-Item $DumpFile).Length / 1MB, 2)) MB)" -ForegroundColor DarkGray
}

# ── 2. Respaldo de Railway ───────────────────────────────────────────────────
$exists = Invoke-MySql -Conn $railway -Raw -Sql "SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name = '$($railway.Database)';"
if ([int]$exists -eq 0) {
    Write-Host "La base $($railway.Database) no existe en Railway todavía: no hay nada que respaldar." -ForegroundColor DarkGray
    $SkipRailwayBackup = $true
}
if (-not $SkipRailwayBackup) {
    $railwayBackup = Join-Path $backups "railway-$ts.sql"
    Write-Host "Respaldando Railway ($($railway.Database)) ..." -ForegroundColor Cyan
    Invoke-MySqlDump -Conn $railway -OutFile $railwayBackup
    Write-Host "  -> $railwayBackup ($([math]::Round((Get-Item $railwayBackup).Length / 1MB, 2)) MB)" -ForegroundColor DarkGray
}

# ── 3. Confirmación ──────────────────────────────────────────────────────────
if (-not $Force) {
    Write-Host ""
    Write-Host "Se va a BORRAR la base '$($railway.Database)' en $($railway.Host) y reemplazar con el dump local." -ForegroundColor Yellow
    $answer = Read-Host "Escribí el nombre de la base para confirmar"
    if ($answer -ne $railway.Database) { Write-Host "Cancelado." -ForegroundColor Red; exit 1 }
}

# ── 4. Recrear e importar ────────────────────────────────────────────────────
$dbName = $railway.Database
Write-Host "Recreando $dbName en Railway ..." -ForegroundColor Cyan
Invoke-MySql -Conn $railway -Sql "DROP DATABASE IF EXISTS ``$dbName``; CREATE DATABASE ``$dbName`` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;" | Out-Null

Write-Host "Importando dump (puede tardar unos minutos) ..." -ForegroundColor Cyan
$sourcePath = $DumpFile -replace '\\', '/'
Invoke-MySql -Conn $railway -Database $dbName -Sql "source $sourcePath" | Out-Null

# ── 5. Verificación ──────────────────────────────────────────────────────────
Write-Host "Comparando filas local vs Railway ..." -ForegroundColor Cyan
$localCounts   = Get-RowCounts $local
$railwayCounts = Get-RowCounts $railway

$diff = 0
$rows = foreach ($t in $localCounts.Keys) {
    $r = if ($railwayCounts.Contains($t)) { $railwayCounts[$t] } else { $null }
    $ok = $r -eq $localCounts[$t]
    if (-not $ok) { $diff++ }
    [pscustomobject]@{ Tabla = $t; Local = $localCounts[$t]; Railway = $r; OK = if ($ok) { 'si' } else { 'NO' } }
}
$rows | Format-Table -AutoSize

if ($diff -gt 0) {
    Write-Host "$diff tabla(s) no coinciden. (Si el backend local siguió escribiendo durante el dump, puede ser esperable.)" -ForegroundColor Yellow
    exit 2
}
Write-Host "Migración completa: $($localCounts.Count) tablas idénticas." -ForegroundColor Green
