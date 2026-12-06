@echo off
REM Puts Richa's reading room in the cloud (free Hugging Face Space). Double-click; the first time it asks for a token.
cd /d "%~dp0"
python -c "import huggingface_hub" 2>nul || python -m pip install -q huggingface_hub
python deploy_richa_cloud.py %*
pause
