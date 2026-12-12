# Funciones compartidas por los scripts de base de datos.
# Se importa con: . "$PSScriptRoot\common.ps1"

$ErrorActionPreference = 'Stop'

$script:RepoRoot   = (Resolve-Path "$PSScriptRoot\..\..").Path
$script:BackupDir  = Join-Path $script:RepoRoot 'backups'

function Find-MySqlTool {
    param([Parameter(Mandatory)][string]$Name)  # mysql | mysqldump

    $cmd = Get-Command "$Name.exe" -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }

    $candidates = Get-ChildItem 'C:\Program Files\MySQL' -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -like 'MySQL Server*' } |
        Sort-Object Name -Descending |
        ForEach-Object { Join-Path $_.FullName "bin\$Name.exe" } |
        Where-Object { Test-Path $_ }

    if ($candidates) { return @($candidates)[0] }
    throw "No se encontró $Name.exe. Agregá la carpeta bin de MySQL Server al PATH."
}

function Read-EnvFile {
    param([Parameter(Mandatory)][string]$Path)

    if (-not (Test-Path $Path)) { throw "No existe el archivo $Path" }
    $vars = @{}
    foreach ($line in Get-Content $Path) {
        if ($line -match '^\s*#' -or $line -notmatch '=') { continue }
        $key, $value = $line -split '=', 2
        $value = $value.Trim()
        if ($value.Length -ge 2 -and $value[0] -eq $value[-1] -and $value[0] -in '"', "'") {
            $value = $value.Substring(1, $value.Length - 2)
        }
        $vars[$key.Trim()] = $value
    }
    return $vars
}

function Get-LocalDbConfig {
    $cfg = Read-EnvFile (Join-Path $script:RepoRoot 'backend\.env')
    return @{
        Host     = if ($cfg.DB_HOST) { $cfg.DB_HOST } else { 'localhost' }
        Port     = if ($cfg.DB_PORT) { $cfg.DB_PORT } else { '3306' }
        User     = if ($cfg.DB_USERNAME) { $cfg.DB_USERNAME } else { 'root' }
        Password = $cfg.DB_PASSWORD
        Database = if ($cfg.DB_DATABASE) { $cfg.DB_DATABASE } else { 'truck_manager' }
    }
}

function Get-RailwayDbConfig {
    $path = Join-Path $script:RepoRoot '.env.railway'
    if (-not (Test-Path $path)) {
        throw "Falta .env.railway en la raíz del repo. Copiá .env.railway.example y completalo con las credenciales públicas del MySQL de Railway."
    }
    $cfg = Read-EnvFile $path
    foreach ($k in 'RAILWAY_DB_HOST', 'RAILWAY_DB_PORT', 'RAILWAY_DB_USER', 'RAILWAY_DB_PASSWORD', 'RAILWAY_DB_DATABASE') {
        if (-not $cfg[$k]) { throw "Falta $k en .env.railway" }
    }
    return @{
        Host     = $cfg.RAILWAY_DB_HOST
        Port     = $cfg.RAILWAY_DB_PORT
        User     = $cfg.RAILWAY_DB_USER
        Password = $cfg.RAILWAY_DB_PASSWORD
        Database = $cfg.RAILWAY_DB_DATABASE
    }
}

# Crea un archivo de opciones temporal para no pasar la contraseña por línea de comandos.
function New-MySqlOptionFile {
    param([Parameter(Mandatory)][hashtable]$Conn)

    $pw = ($Conn.Password -replace '\\', '\\\\') -replace '"', '\"'
    $content = "[client]`nhost=$($Conn.Host)`nport=$($Conn.Port)`nuser=$($Conn.User)`npassword=`"$pw`"`n"
    $file = Join-Path $env:TEMP ("tm-mysql-{0}.cnf" -f [guid]::NewGuid())
    # Sin BOM: mysql no reconoce el archivo si lo tiene.
    [IO.File]::WriteAllText($file, $content, (New-Object Text.UTF8Encoding($false)))
    return $file
}

function Invoke-MySqlDump {
    param(
        [Parameter(Mandatory)][hashtable]$Conn,
        [Parameter(Mandatory)][string]$OutFile
    )

    $mysqldump = Find-MySqlTool 'mysqldump'
    $cnf = New-MySqlOptionFile $Conn
    try {
        & $mysqldump "--defaults-extra-file=$cnf" `
            --single-transaction --quick `
            --routines --triggers `
            --no-tablespaces --set-gtid-purged=OFF --column-statistics=0 `
            --hex-blob --default-character-set=utf8mb4 `
            --max-allowed-packet=1G `
            "--result-file=$OutFile" `
            $Conn.Database
        if ($LASTEXITCODE -ne 0) { throw "mysqldump terminó con código $LASTEXITCODE" }
    } finally {
        Remove-Item $cnf -Force -ErrorAction SilentlyContinue
    }
}

function Invoke-MySql {
    param(
        [Parameter(Mandatory)][hashtable]$Conn,
        [Parameter(Mandatory)][string]$Sql,
        [string]$Database,
        [switch]$Raw
    )

    $mysql = Find-MySqlTool 'mysql'
    $cnf = New-MySqlOptionFile $Conn
    try {
        $mysqlArgs = @("--defaults-extra-file=$cnf", '--default-character-set=utf8mb4', '--max-allowed-packet=1G')
        if ($Raw) { $mysqlArgs += @('--batch', '--skip-column-names') }
        $mysqlArgs += @('-e', $Sql)
        if ($Database) { $mysqlArgs += $Database }
        $out = & $mysql @mysqlArgs
        if ($LASTEXITCODE -ne 0) { throw "mysql terminó con código $LASTEXITCODE" }
        return $out
    } finally {
        Remove-Item $cnf -Force -ErrorAction SilentlyContinue
    }
}

# Devuelve una tabla { nombre_tabla = cantidad_de_filas } con COUNT(*) exacto.
function Get-RowCounts {
    param([Parameter(Mandatory)][hashtable]$Conn)

    $tables = Invoke-MySql -Conn $Conn -Raw -Database $Conn.Database -Sql "SELECT table_name FROM information_schema.tables WHERE table_schema = DATABASE() AND table_type = 'BASE TABLE' ORDER BY table_name;"
    $counts = [ordered]@{}
    if (-not $tables) { return $counts }
    $union = (@($tables) | ForEach-Object { "SELECT '$_', COUNT(*) FROM ``$_``" }) -join ' UNION ALL '
    foreach ($row in Invoke-MySql -Conn $Conn -Raw -Database $Conn.Database -Sql "$union;") {
        $name, $n = $row -split "`t"
        $counts[$name] = [int64]$n
    }
    return $counts
}

function New-Timestamp { (Get-Date).ToString('yyyyMMdd-HHmmss') }

function Initialize-BackupDir {
    if (-not (Test-Path $script:BackupDir)) { New-Item -ItemType Directory -Path $script:BackupDir | Out-Null }
    return $script:BackupDir
}
