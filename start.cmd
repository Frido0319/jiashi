@echo off
setlocal
cd /d "%~dp0"
where npm.cmd >nul 2>nul || (echo Install Node.js 24 from nodejs.org first & pause & exit /b 1)
call npm.cmd ci || (pause & exit /b 1)
call npm.cmd start
if errorlevel 1 pause
