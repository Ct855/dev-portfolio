@echo off
chcp 65001 >nul
cd /d "%~dp0"

where python >nul 2>nul
if errorlevel 1 (
  echo [ERROR] Python not found in PATH.
  echo Install Python 3.9+ from https://www.python.org/downloads/
  pause
  exit /b 1
)

python -c "import PIL" >nul 2>nul
if errorlevel 1 (
  echo Installing Pillow...
  python -m pip install --quiet --disable-pip-version-check pillow
)

echo Starting Unity Copilot...
python app.py
if errorlevel 1 pause
