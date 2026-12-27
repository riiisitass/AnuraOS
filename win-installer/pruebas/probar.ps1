# Pruebas del asistente de Windows. Sin -Disco no pide permisos ni toca discos.
# -Disco (administrador): achica, crea, limpia y falla a propósito en un disco virtual .vhdx que se crea y se borra aquí.
param([switch]$Disco)
$ErrorActionPreference = 'Stop'
$raiz = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$dir = Join-Path $raiz 'out\win-installer\pruebas'
New-Item -ItemType Directory -Force $dir | Out-Null
$net = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319'
$exe = Join-Path $dir 'Pruebas.exe'
$fuentes = @(Get-ChildItem (Join-Path $PSScriptRoot '..\src\*.cs') | ForEach-Object { $_.FullName }) + (Join-Path $PSScriptRoot 'Pruebas.cs')
& "$net\csc.exe" /nologo /target:exe /platform:x64 "/out:$exe" /main:AnuraInstaller.Pruebas "/resource:$(Join-Path $PSScriptRoot '..\assets\installer-logo.png'),anura-logo.png" /reference:System.dll /reference:System.Core.dll /reference:System.Xaml.dll "/reference:$net\WPF\WindowsBase.dll" "/reference:$net\WPF\PresentationCore.dll" "/reference:$net\WPF\PresentationFramework.dll" @fuentes
if ($LASTEXITCODE) { throw 'No compila' }
if ($Disco) { & $exe disco (Join-Path $dir 'vhd') *> (Join-Path $dir 'disco.txt'); Get-Content -Encoding UTF8 (Join-Path $dir 'disco.txt'); exit $LASTEXITCODE }
& $exe calculos; $a = $LASTEXITCODE
& $exe capturas $dir
exit ($a + $LASTEXITCODE)
