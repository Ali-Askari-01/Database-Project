<#
  Rebuilds OEMS_DB from scratch on SQL Server and loads demo data.
  Usage:  powershell -ExecutionPolicy Bypass -File database\run_all.ps1
          (optional) -Server "localhost\SQLEXPRESS"  -SkipDemo
  WARNING: drops the existing OEMS_DB database.
#>
param(
    [string]$Server = $(if ($env:OEMS_SQL_SERVER) { $env:OEMS_SQL_SERVER } else { "localhost\SQLEXPRESS" }),
    [switch]$SkipDemo
)
$ErrorActionPreference = "Stop"
$here  = Split-Path -Parent $MyInvocation.MyCommand.Path
$files = "01_schema.sql","02_constraints_triggers.sql","03_views.sql","04_proc_attempts.sql","04_proc_questions.sql","04_proc_exams.sql","05_security.sql","07_live_sync.sql","08_seed.sql"
if (-not $SkipDemo) { $files += "99_queries_demo.sql" }

foreach ($f in $files) {
    Write-Host ">>> $f" -ForegroundColor Cyan
    # -E Windows authentication, -C trust server certificate, -b stop with error code on failure
    # -I = QUOTED_IDENTIFIER ON (required for filtered indexes)
    & sqlcmd -S $Server -E -C -b -I -f 65001 -i (Join-Path $here $f)
    if ($LASTEXITCODE -ne 0) { throw "sqlcmd failed on $f (exit $LASTEXITCODE)" }
}
Write-Host "OEMS_DB is ready on $Server" -ForegroundColor Green


