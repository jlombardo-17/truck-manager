<#
.SYNOPSIS
  Genera un dump completo (esquema + datos) de la base de Railway. No modifica nada en Railway.

.DESCRIPTION
  Credenciales en .env.railway (ver .env.railway.example). Requiere el TCP Proxy
  del MySQL de Railway activo; borrarlo al terminar.

.EXAMPLE
  .\scripts\db\dump-railway.ps1
  # -> backups\railway-20261216-153000.sql
#>
param([string]$OutFile)

. "$PSScriptRoot\common.ps1"

$db = Get-RailwayDbConfig
if (-not $OutFile) { $OutFile = Join-Path (Initialize-BackupDir) "railway-$(New-Timestamp).sql" }

Write-Host "Probando conexión a Railway ($($db.Host):$($db.Port)) ..." -ForegroundColor Cyan
$version = Invoke-MySql -Conn $db -Raw -Sql 'SELECT VERSION();'
Write-Host "  MySQL $version" -ForegroundColor DarkGray

Write-Host "Dump de $($db.Database) ..." -ForegroundColor Cyan
Invoke-MySqlDump -Conn $db -OutFile $OutFile

$sizeMb = [math]::Round((Get-Item $OutFile).Length / 1MB, 2)
Write-Host "OK -> $OutFile ($sizeMb MB)" -ForegroundColor Green
Write-Host "Acordate de borrar el TCP Proxy del MySQL en Railway si ya no lo necesitás." -ForegroundColor Yellow
return $OutFile
