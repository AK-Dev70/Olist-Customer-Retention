@echo off
setlocal
cd /d "%~dp0"
where py >nul 2>nul
if errorlevel 1 (
  set "runner=python"
) else (
  set "runner=py -3"
)
if not exist data\olist.zip goto rebuild
%runner% pipeline.py --mysql
goto result
:rebuild
%runner% pipeline.py --mysql --input data\rebuilt.zip
:result
if errorlevel 1 goto failure
echo Review build\workbench.sql in MySQL Workbench when ready.
start "" "build\Dashboard.html"
pause
exit /b 0
:failure
echo Build failed. Check Python 3.11 or later, input file and the instructions in START_HERE.txt.
pause
exit /b 1
