@echo off
REM Richa for a PHONE, served from this PC (backup if the cloud copy is asleep): starts the reading room, then opens a
REM free secure Cloudflare link to it. Copy the https://....trycloudflare.com address it prints into the app
REM (doctor space > Richa's reading room > "Richa's address"). Keep both windows open; the link changes every time.
cd /d "%~dp0"
set CF=%LOCALAPPDATA%\richa\cloudflared.exe
if not exist "%CF%" (
  echo Downloading cloudflared (first time only^)...
  mkdir "%LOCALAPPDATA%\richa" 2>nul
  powershell -NoProfile -Command "Invoke-WebRequest https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-windows-amd64.exe -OutFile '%CF%'"
)
start "Richa reading room" cmd /k start_richa.bat %*
echo.
echo  Wait for the line with https://....trycloudflare.com below, and type it in the app.
echo.
"%CF%" tunnel --no-autoupdate --url http://127.0.0.1:8766
pause
