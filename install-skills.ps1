# Run the M.ASLAN skills installer via Git Bash (same as install-skills.cmd).
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

$gitBash = Join-Path $env:ProgramFiles "Git\bin\bash.exe"
if (Test-Path -LiteralPath $gitBash) {
  & $gitBash "./install-skills.sh" @args
  exit $LASTEXITCODE
}

$bash = Get-Command bash -ErrorAction SilentlyContinue
if ($null -ne $bash) {
  & $bash.Source "./install-skills.sh" @args
  exit $LASTEXITCODE
}

Write-Host "[install-skills] Git Bash not found. Install Git for Windows: https://git-scm.com/download/win" -ForegroundColor Yellow
Write-Host 'Then run:  & "C:\Program Files\Git\bin\bash.exe" ./install-skills.sh' -ForegroundColor Gray
exit 1
