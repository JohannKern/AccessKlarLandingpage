@echo off
setlocal EnableExtensions
cd /d "%~dp0"

rem github-push.bat - sichert die Landingpage im GitHub-Repo (commit + push).
rem
rem Der Commit-Name wird automatisch vergeben (kein interaktiver Prompt):
rem   github-push.bat "Nachricht"          nutzt die angegebene Nachricht
rem   set GIT_PUSH_MESSAGE=Nachricht       wird genutzt, wenn kein Argument kommt
rem   sonst                                automatisch yyyyMMdd HH:mm (z. B. 20261230 17:50)
rem
rem cloudflare-deploy.bat --push uebergibt die Nachricht ebenfalls automatisch.

set "MSG=%~1"
if not defined MSG if defined GIT_PUSH_MESSAGE set "MSG=%GIT_PUSH_MESSAGE%"
if defined MSG goto :have_msg

set "MSG_TMP=%TEMP%\github-push-msg-%RANDOM%%RANDOM%.txt"
powershell -NoProfile -Command "Get-Date -Format 'yyyyMMdd HH:mm'" >"%MSG_TMP%" 2>nul
if exist "%MSG_TMP%" set /p MSG=<"%MSG_TMP%"
if exist "%MSG_TMP%" del "%MSG_TMP%" >nul 2>&1
if not defined MSG set "MSG=Update landingpage"

:have_msg
git status --short
echo Commit-Name: %MSG%
git add -A
git commit -m "%MSG%" || echo Keine neuen Aenderungen zum Committen.
git push
set "PUSH_RC=%ERRORLEVEL%"
endlocal & exit /b %PUSH_RC%
