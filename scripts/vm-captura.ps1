# Captura la pantalla de la VM de VirtualBox para revisarla.
# Uso: .\scripts\vm-captura.ps1 [-Vm RanitaxOS-test] [-Salida out\vm-captura.png]
param(
    [string]$Vm = 'RanitaxOS-test',
    [string]$Salida = (Join-Path $PSScriptRoot '..\out\vm-captura.png')
)
$vbox = 'C:\Program Files\Oracle\VirtualBox\VBoxManage.exe'
$Salida = [IO.Path]::GetFullPath($Salida)
New-Item -ItemType Directory -Force (Split-Path $Salida) | Out-Null
& $vbox controlvm $Vm screenshotpng $Salida
if ($LASTEXITCODE -ne 0) { Write-Error "No se pudo capturar '$Vm' (¿está encendida?)"; exit 1 }
$Salida
