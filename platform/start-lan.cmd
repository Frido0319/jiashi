@echo off
setlocal
cd /d "%~dp0"
set /p "DIST=KES Plus dist folder (absolute path without quotes): "
set /p "SERVER=This PC private IPv4: "
set /p "CLIENT=Other device private IPv4: "
if not exist ".venv\Scripts\python.exe" py -3.12 -m venv .venv
if not exist ".venv\Scripts\python.exe" (echo Install Python 3.12 first & pause & exit /b 1)
.venv\Scripts\python.exe -m pip install -r requirements.txt || (pause & exit /b 1)
.venv\Scripts\python.exe lan.py --dist "%DIST%" --bind "%SERVER%" --client "%CLIENT%"
pause
