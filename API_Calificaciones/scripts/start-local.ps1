param(
    [ValidateSet('calificaciones','calificaciones_test')][string]$Database = 'calificaciones',
    [int]$Port = 8081,
    [string]$TomcatHome = 'C:\apache-tomcat-11.0.27'
)
$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent
$config = Join-Path $project ".local\$Database.properties"
$base = Join-Path $project ".local\tomcat-$Database"
if (!(Test-Path -LiteralPath $config)) { throw 'Primero ejecuta scripts/init-local.ps1.' }
if (!(Test-Path -LiteralPath (Join-Path $project 'dist\API_Calificaciones.war'))) { throw 'Primero ejecuta scripts/build.ps1.' }
if ($Port -lt 1024 -or $Port -gt 65535) { throw 'Puerto inválido.' }
if (Test-Path -LiteralPath (Join-Path $base 'server.pid')) {
    $oldProcess = Get-Process -Id ([int](Get-Content (Join-Path $base 'server.pid'))) -ErrorAction SilentlyContinue
    if ($oldProcess) { throw 'El servidor ya está encendido. Deténlo con stop-local.ps1 antes de recompilar/desplegar.' }
}
foreach ($dir in 'conf','logs','temp','work','webapps','bin') { New-Item -ItemType Directory -Force (Join-Path $base $dir) | Out-Null }
Copy-Item -Path "$TomcatHome\conf\*" -Destination (Join-Path $base 'conf') -Force
$server = @"
<?xml version="1.0" encoding="UTF-8"?>
<Server port="-1">
 <Listener className="org.apache.catalina.core.JreMemoryLeakPreventionListener"/>
 <Service name="Catalina">
  <Connector address="127.0.0.1" port="$Port" protocol="HTTP/1.1" connectionTimeout="20000" maxPostSize="65536" maxThreads="60"/>
  <Engine name="Catalina" defaultHost="localhost">
   <Host name="localhost" appBase="webapps" unpackWARs="true" autoDeploy="false"/>
  </Engine>
 </Service>
</Server>
"@
[IO.File]::WriteAllText((Join-Path $base 'conf\server.xml'),$server,[Text.UTF8Encoding]::new($false))
Copy-Item -LiteralPath (Join-Path $project 'dist\API_Calificaciones.war') -Destination (Join-Path $base 'webapps\API_Calificaciones.war') -Force
$java = (Get-Command java).Source
$arguments = @(
    "`"-Dcatalina.home=$TomcatHome`"", "`"-Dcatalina.base=$base`"", "`"-Dapp.config=$config`"",
    "`"-Djava.io.tmpdir=$base\temp`"", '-Dfile.encoding=UTF-8', '-Duser.timezone=UTC',
    '-Xms64m', '-Xmx384m', '-cp', "`"$TomcatHome\bin\bootstrap.jar;$TomcatHome\bin\tomcat-juli.jar`"",
    'org.apache.catalina.startup.Bootstrap', 'start'
)
$proc = Start-Process -FilePath $java -ArgumentList $arguments -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $base 'logs\stdout.log') -RedirectStandardError (Join-Path $base 'logs\stderr.log')
Set-Content -LiteralPath (Join-Path $base 'server.pid') -Value $proc.Id
for ($attempt=0; $attempt -lt 30; $attempt++) {
    Start-Sleep -Seconds 1
    try {
        $health=Invoke-RestMethod "http://127.0.0.1:$Port/API_Calificaciones/api/salud"
        if($health.estado -eq 'ok') { Write-Host "API lista: http://localhost:$Port/API_Calificaciones/api"; exit 0 }
    } catch { if($proc.HasExited) { break } }
}
throw "No respondió la API. Revisa $base\logs\stderr.log"
