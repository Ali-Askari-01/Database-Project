<#
  Fails (exit 1) if any source file has more than 300 lines. Usage: powershell -File tools\check_size.ps1
#>
param([int]$Max = 300)
$root = Split-Path -Parent $PSScriptRoot
$bad = Get-ChildItem $root -Recurse -File -Include *.py,*.js,*.html,*.css,*.sql,*.ps1 |
  Where-Object { $_.FullName -notmatch '\\(\.venv|legacy|__pycache__|\.pytest_cache)\\' } |
  ForEach-Object { [pscustomobject]@{ Lines = (Get-Content $_.FullName | Measure-Object -Line).Lines; File = $_.FullName.Substring($root.Length + 1) } } |
  Sort-Object Lines -Descending
$bad | Select-Object -First 8 | Format-Table -AutoSize
$over = $bad | Where-Object Lines -gt $Max
if ($over) { Write-Host "FAIL: $(@($over).Count) file(s) over $Max lines" -ForegroundColor Red; exit 1 }
Write-Host "PASS: $(@($bad).Count) files, longest $($bad[0].Lines) lines (limit $Max)" -ForegroundColor Green
