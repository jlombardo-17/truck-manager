<#
.SYNOPSIS
  Reemplaza la base local (backend/.env) con un dump (de dump-local.ps1 o dump-railway.ps1).

.DESCRIPTION
  1. Elige el dump: -DumpFile, o el .sql más reciente de backups\.
  2. Si la base local ya existe y tiene tablas, la respalda en backups\local-<fecha>.sql.
  3. Pide confirmación escribiendo el nombre de la base.
  4. DROP + CREATE de la base local e importa el dump.
  5. Muestra la cantidad de filas por tabla.

  Pensado para levantar el proyecto en otra computadora: clonar el repo, crear
  backend/.env, copiar el dump a backups\ y correr este script.

.EXAMPLE
  .\scripts\db\restore-local.ps1
.EXAMPLE
  .\scripts\db\restore-local.ps1 -DumpFile backups\railway-20261216-153000.sql
.EXAMPLE
  .\scripts\db\restore-local.ps1 -DumpFile dump.sql -Database truck_manager_copia -Force
#>
param(
    [string]$DumpFile,
    [string]$Database,          # por defecto DB_DATABASE de backend/.env
    [switch]$SkipLocalBackup,
    [switch]$Force
)

. "$PSScriptRoot\common.ps1"

$local = Get-LocalDbConfig
if ($Database) { $local.Database = $Database }
$dbName = $local.Database

# ── 0. Conexión local ────────────────────────────────────────────────────────
Write-Host "Probando conexión local ($($local.Host):$($local.Port)) ..." -ForegroundColor Cyan
$version = Invoke-MySql -Conn $local -Raw -Sql 'SELECT VERSION();'
Write-Host "  MySQL $version" -ForegroundColor DarkGray

# ── 1. Dump a importar ───────────────────────────────────────────────────────
if ($DumpFile) {
    $DumpFile = (Resolve-Path $DumpFile).Path
} else {
    $latest = Get-ChildItem $script:BackupDir -Filter '*.sql' -File -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $latest) { throw "No hay dumps en $script:BackupDir. Pasá uno con -DumpFile." }
    $DumpFile = $latest.FullName
}
$dumpInfo = Get-Item $DumpFile
Write-Host "Dump: $DumpFile ($([math]::Round($dumpInfo.Length / 1MB, 2)) MB, $($dumpInfo.LastWriteTime.ToString('yyyy-MM-dd HH:mm')))" -ForegroundColor Cyan

# ── 2. Respaldo de la base local actual ──────────────────────────────────────
$tableCount = [int](Invoke-MySql -Conn $local -Raw -Sql "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = '$dbName';")
if ($tableCount -eq 0) {
    Write-Host "La base $dbName no existe o está vacía: no hay nada que respaldar." -ForegroundColor DarkGray
} elseif (-not $SkipLocalBackup) {
    $backup = Join-Path (Initialize-BackupDir) "local-$(New-Timestamp).sql"
    Write-Host "Respaldando la base local actual ($tableCount tablas) ..." -ForegroundColor Cyan
    Invoke-MySqlDump -Conn $local -OutFile $backup
    Write-Host "  -> $backup" -ForegroundColor DarkGray
}

# ── 3. Confirmación ──────────────────────────────────────────────────────────
if (-not $Force) {
    Write-Host ""
    Write-Host "Se va a BORRAR la base local '$dbName' en $($local.Host) y reemplazar con el dump." -ForegroundColor Yellow
    $answer = Read-Host "Escribí el nombre de la base para confirmar"
    if ($answer -ne $dbName) { Write-Host "Cancelado." -ForegroundColor Red; exit 1 }
}

# ── 4. Recrear e importar ────────────────────────────────────────────────────
Write-Host "Recreando $dbName ..." -ForegroundColor Cyan
Invoke-MySql -Conn $local -Sql "DROP DATABASE IF EXISTS ``$dbName``; CREATE DATABASE ``$dbName`` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;" | Out-Null

Write-Host "Importando dump ..." -ForegroundColor Cyan
$sourcePath = $DumpFile -replace '\\', '/'
Invoke-MySql -Conn $local -Database $dbName -Sql "source $sourcePath" | Out-Null

# ── 5. Resumen ───────────────────────────────────────────────────────────────
$counts = Get-RowCounts $local
$counts.GetEnumerator() | ForEach-Object { [pscustomobject]@{ Tabla = $_.Key; Filas = $_.Value } } | Format-Table -AutoSize
Write-Host "Restauración completa: $($counts.Count) tablas en $dbName." -ForegroundColor Green
