@echo off
chcp 65001 >nul
title Blockhold - testy
cd /d "%~dp0"
where git >nul 2>nul || (echo Brakuje programu Git. Zainstaluj go z https://git-scm.com/download/win i uruchom ten plik ponownie. & pause & exit /b 1)
if not exist "tools\testy.ps1" if not exist "blockhold\.git" git clone -c core.longpaths=true https://github.com/Kozik248/blockhold.git blockhold
if not exist "tools\testy.ps1" if exist "blockhold\tools\testy.ps1" cd blockhold
if not exist "tools\testy.ps1" (echo Nie udalo sie pobrac projektu. Sprawdz internet i sprobuj ponownie. & pause & exit /b 1)
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "tools\testy.ps1" %* & pause & exit /b
