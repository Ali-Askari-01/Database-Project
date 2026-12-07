<#
  Starts OEMS on this PC. Other devices on the same Wi-Fi/LAN can open  http://<this-PC-IP>:8000
  Usage: powershell -ExecutionPolicy Bypass -File tools\start_server.ps1 [-Port 8000] [-LocalOnly]
#>
param([int]$Port = 8000, [switch]$LocalOnly)
$root = Split-Path -Parent $PSScriptRoot
$hostAddr = if ($LocalOnly) { '127.0.0.1' } else { '0.0.0.0' }
$ips = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notmatch '^127|^169' }).IPAddress
Write-Host "This PC:   http://localhost:$Port" -ForegroundColor Green
if (-not $LocalOnly) { $ips | ForEach-Object { Write-Host "Other devices: http://${_}:$Port" -ForegroundColor Green } }
& "$root\backend\.venv\Scripts\python.exe" -m uvicorn app.main:app --app-dir "$root\backend" --host $hostAddr --port $Port --no-server-header
