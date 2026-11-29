param([ValidateSet('calificaciones','calificaciones_test')][string]$Database='calificaciones')
$ErrorActionPreference='Stop'
$project=Split-Path $PSScriptRoot -Parent
$base=Join-Path $project ".local\tomcat-$Database"
$pidFile=Join-Path $base 'server.pid'
if (!(Test-Path -LiteralPath $pidFile)) { Write-Host 'No hay servidor registrado.'; exit 0 }
$serverProcessId=[int](Get-Content -LiteralPath $pidFile)
$process=Get-CimInstance Win32_Process -Filter "ProcessId=$serverProcessId"
if($process) {
    if($process.Name -ne 'java.exe' -or !$process.CommandLine.Contains("-Dcatalina.base=$base")) { throw 'El PID pertenece a otro proceso. No se detuvo.' }
    Stop-Process -Id $serverProcessId -Force
}
Remove-Item -LiteralPath $pidFile
Write-Host 'Servidor local detenido.'
