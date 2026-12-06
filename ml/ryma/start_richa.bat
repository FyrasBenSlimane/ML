@echo off
REM Richa's reading room, on any Windows PC: installs what is missing (first time only), then starts the server.
REM Keep this window open while you use the doctor's reading room in the app.
cd /d "%~dp0"
python -c "import torch, torchvision, cv2, pandas" 2>nul || python -m pip install -r requirements_richa.txt
python richa_server.py %*
pause
