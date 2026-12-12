<#
.SYNOPSIS
  Genera un dump completo (esquema + datos) de la base local definida en backend/.env.

.EXAMPLE
  .\scripts\db\dump-local.ps1
  # -> backups\local-20261211-153000.sql
#>
param([string]$OutFile)

. "$PSScriptRoot\common.ps1"

$db = Get-LocalDbConfig
if (-not $OutFile) { $OutFile = Join-Path (Initialize-BackupDir) "local-$(New-Timestamp).sql" }

Write-Host "Dump de $($db.Database) en $($db.Host):$($db.Port) ..." -ForegroundColor Cyan
Invoke-MySqlDump -Conn $db -OutFile $OutFile

$sizeMb = [math]::Round((Get-Item $OutFile).Length / 1MB, 2)
Write-Host "OK -> $OutFile ($sizeMb MB)" -ForegroundColor Green
return $OutFile
