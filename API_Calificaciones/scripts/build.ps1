param([string]$TomcatHome = 'C:\apache-tomcat-11.0.27')
$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent
$ant = 'C:\Program Files\NetBeans-25\netbeans\extide\ant\bin\ant.bat'
if (!(Test-Path -LiteralPath $ant)) { $ant = (Get-Command ant -ErrorAction Stop).Source }
& $ant -f (Join-Path $project 'build.xml') "-Dtomcat.home=$TomcatHome" package-local
if ($LASTEXITCODE -ne 0) { throw 'La compilación falló.' }
