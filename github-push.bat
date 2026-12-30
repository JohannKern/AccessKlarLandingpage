@echo off
setlocal
cd /d "%~dp0"

git status --short
set /p MSG="Commit-Nachricht (Standard: Update landingpage): "
if "%MSG%"=="" set "MSG=Update landingpage"

git add -A
git commit -m "%MSG%" || echo Keine neuen Aenderungen zum Committen.
git push
endlocal
