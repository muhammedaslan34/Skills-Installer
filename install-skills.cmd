@echo off
REM Runs install-skills.sh with Git Bash. Requires Git for Windows.
cd /d "%~dp0"

set "GITBASH=%ProgramFiles%\Git\bin\bash.exe"
if exist "%GITBASH%" goto run
where bash >nul 2>&1
if errorlevel 1 (
  echo [install-skills] Git Bash not found. Install: https://git-scm.com/download/win
  exit /b 1
)
set "GITBASH=bash"

:run
"%GITBASH%" "./install-skills.sh" %*
exit /b %ERRORLEVEL%
