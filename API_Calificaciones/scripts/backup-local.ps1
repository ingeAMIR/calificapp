param([string]$MysqlDump='C:\Program Files\MySQL\MySQL Server 8.0\bin\mysqldump.exe')
$ErrorActionPreference='Stop'
$project=Split-Path $PSScriptRoot -Parent
$config=@{}
Get-Content -LiteralPath (Join-Path $project '.local\calificaciones.properties') | ForEach-Object {
    if($_ -match '^([^#=]+)=(.*)$') { $config[$Matches[1]]=$Matches[2] }
}
$backupDir=Join-Path $project '.local\backups'
New-Item -ItemType Directory -Force $backupDir | Out-Null
$destination=Join-Path $backupDir ('calificaciones-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.sql')
$env:MYSQL_PWD=$config.MYSQLPASSWORD
try {
    & $MysqlDump "--host=$($config.MYSQLHOST)" "--port=$($config.MYSQLPORT)" "--user=$($config.MYSQLUSER)" --single-transaction --no-tablespaces --set-gtid-purged=OFF --default-character-set=utf8mb4 "--result-file=$destination" $config.MYSQLDATABASE
    if($LASTEXITCODE -ne 0) { throw 'El respaldo no terminó correctamente.' }
} finally { Remove-Item Env:MYSQL_PWD -ErrorAction SilentlyContinue }
Write-Host "Respaldo creado: $destination"
