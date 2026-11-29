param(
    [ValidateSet('calificaciones','calificaciones_test')][string]$Database = 'calificaciones',
    [Security.SecureString]$AdminPassword,
    [string]$MysqlExe = 'C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe'
)
$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent
$privateDir = Join-Path $project '.local'
New-Item -ItemType Directory -Force $privateDir | Out-Null
$config = Join-Path $privateDir "$Database.properties"
if (Test-Path -LiteralPath $config) { throw "Ya existe $config. No se reemplazarán claves ni datos." }
if (!$AdminPassword) { $AdminPassword = Read-Host 'Contraseña root de tu MySQL local' -AsSecureString }
$ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($AdminPassword)
try { $env:MYSQL_PWD = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) }
finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
function Run-Sql([string]$Sql) {
    $result = $Sql | & $MysqlExe --host=127.0.0.1 --user=root --batch --skip-column-names --default-character-set=utf8mb4
    if ($LASTEXITCODE -ne 0) { throw 'MySQL rechazó la operación.' }
    return $result
}
function New-Secret {
    $bytes = New-Object byte[] 24
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
    return [Convert]::ToBase64String($bytes).Replace('+','A').Replace('/','B')
}
try {
    $existing = Run-Sql "SELECT SCHEMA_NAME FROM information_schema.SCHEMATA WHERE SCHEMA_NAME='$Database';"
    if ($existing) { throw "La base $Database ya existe. No se modificó. Configura su conexión manualmente." }
    $dbPassword = New-Secret
    $admin = New-Secret
    $teacher = New-Secret
    $dbUser = if ($Database -eq 'calificaciones') { 'calificaciones_app' } else { 'calificaciones_test_app' }
    $sql = @"
CREATE DATABASE $Database CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
CREATE USER '$dbUser'@'localhost' IDENTIFIED BY '$dbPassword';
GRANT SELECT,INSERT,UPDATE,DELETE,CREATE,REFERENCES,INDEX,ALTER ON $Database.* TO '$dbUser'@'localhost';
"@
    Run-Sql $sql | Out-Null
    $settings = @"
MYSQLHOST=127.0.0.1
MYSQLPORT=3306
MYSQLDATABASE=$Database
MYSQLUSER=$dbUser
MYSQLPASSWORD=$dbPassword
MYSQL_SSL_MODE=PREFERRED
MYSQL_ALLOW_PUBLIC_KEY_RETRIEVAL=false
BOOTSTRAP_EMAIL=coordinador@demo.escuela
BOOTSTRAP_PASSWORD=$admin
BOOTSTRAP_NAME=Coordinacion de secundaria
DEMO_PASSWORD=$teacher
DB_AUTO_INIT=true
SEED_DEMO=true
"@
    [IO.File]::WriteAllText($config,$settings,[Text.UTF8Encoding]::new($false))
    $credentials = @"
SOLO DEMOSTRACION LOCAL - DATOS FICTICIOS
Coordinador: coordinador@demo.escuela
Contrasena: $admin
Profesor de matematicas: mate@demo.escuela
Profesora de espanol: espanol@demo.escuela
Contrasena de ambos profesores: $teacher

No subir esta carpeta a GitHub ni incluirla en entregas publicas.
"@
    [IO.File]::WriteAllText((Join-Path $privateDir "$Database-accesos.txt"),$credentials,[Text.UTF8Encoding]::new($false))
} finally { Remove-Item Env:MYSQL_PWD -ErrorAction SilentlyContinue }
& java "-Dapp.config=$config" -cp "$project\build\web\WEB-INF\classes;$project\lib\*" org.lasalle.calificaciones.Bootstrap
if ($LASTEXITCODE -ne 0) { throw 'No se pudo inicializar. La configuración se conservó para corregir y reintentar con Bootstrap.' }
Write-Host "Base MySQL creada. Accesos guardados en .local\$Database-accesos.txt"
