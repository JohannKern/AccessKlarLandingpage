@echo off
chcp 65001 >nul
setlocal EnableExtensions EnableDelayedExpansion
title Cloudflare Pages Deployment - Landingpage

rem ===========================================================================
rem  cloudflare-deploy.bat
rem  Deployt die statische Landingpage nach Cloudflare Pages (Windows-Batch).
rem
rem  Aufruf:
rem    cloudflare-deploy.bat                      mit den Standardwerten
rem    cloudflare-deploy.bat --push               vorher github-push.bat ausfuehren
rem                                               (Commit-Nachricht automatisch: yyyyMMdd HH:mm)
rem    cloudflare-deploy.bat --no-push            ohne GitHub-Push (Standard)
rem    cloudflare-deploy.bat PROJEKT BRANCH       Standardwerte ueberschreiben
rem    cloudflare-deploy.bat --pause              am Ende auf Taste warten
rem    cloudflare-deploy.bat --help               diese Hilfe
rem
rem  Anmeldung (eine Variante genuegt):
rem    1. OAuth-Login:  npx wrangler login
rem    2. API-Token:    CLOUDFLARE_API_TOKEN und CLOUDFLARE_ACCOUNT_ID als
rem                     Umgebungsvariablen setzen; niemals in Dateien ablegen.
rem
rem  Einklang mit deploy.ps1 und wrangler.toml:
rem    - PROJECT_NAME muss dem "name" in wrangler.toml und dem ProjectName in
rem      deploy.ps1 entsprechen, BRANCH dem ProductionBranch in deploy.ps1.
rem      Aenderung immer an allen drei Stellen nachziehen. Das Skript warnt,
rem      wenn wrangler.toml den Projektnamen nicht enthaelt.
rem    - Die robocopy-Ausschlussliste entspricht deploy.ps1/deploy.sh: nur
rem      oeffentliche Dateien werden hochgeladen; Git-, Wrangler-, Node- und
rem      Skript-Dateien bleiben draussen. Neue Ausschluesse dort auch hier
rem      ergaenzen (und umgekehrt).
rem ===========================================================================

rem --- Konfiguration (per CLI-Argument ueberschreibbar) ---------------------
set "PROJECT_NAME=accessklar-landingpage"
set "BRANCH=main"
set "DO_PUSH=0"
set "PAUSE_AT_END=0"

set "EXIT_CODE=0"
set "WORK_DIR="
set "STAGE_DIR="
set "AUTH_LOG="
set "ERR_CODE="
set "ERR_TEXT="
set "AUTH_OK=0"

rem --- Arbeitsverzeichnis auf das Skriptverzeichnis setzen -------------------
cd /d "%~dp0"
if errorlevel 1 (
    echo FEHLER: Wechsel in das Skriptverzeichnis fehlgeschlagen: %~dp0
    endlocal & exit /b 1
)
set "SCRIPT_DIR=%CD%"

rem --- Argumente auswerten ---------------------------------------------------
set "POS_PROJECT="
set "POS_BRANCH="

:parse_args
if "%~1"=="" goto :args_done
set "ARG=%~1"
if /i "%ARG%"=="--help" goto :show_usage
if /i "%ARG%"=="-h" goto :show_usage
if /i "%ARG%"=="/?" goto :show_usage
if /i "%ARG%"=="--push" goto :parse_push
if /i "%ARG%"=="--no-push" goto :parse_nopush
if /i "%ARG%"=="--pause" goto :parse_pause
if "%ARG:~0,1%"=="-" goto :parse_unknown
if not defined POS_PROJECT goto :parse_project
if not defined POS_BRANCH goto :parse_branch
set "ERR_CODE=2"
set "ERR_TEXT=Unerwartetes Argument: %ARG%. Hilfe: %~nx0 --help"
goto :fail

:parse_push
set "DO_PUSH=1"
shift
goto :parse_args

:parse_nopush
set "DO_PUSH=0"
shift
goto :parse_args

:parse_pause
set "PAUSE_AT_END=1"
shift
goto :parse_args

:parse_project
set "POS_PROJECT=%~1"
shift
goto :parse_args

:parse_branch
set "POS_BRANCH=%~1"
shift
goto :parse_args

:parse_unknown
set "ERR_CODE=2"
set "ERR_TEXT=Unbekannte Option: %ARG%. Hilfe: %~nx0 --help"
goto :fail

:args_done
if defined POS_PROJECT set "PROJECT_NAME=%POS_PROJECT%"
if defined POS_BRANCH set "BRANCH=%POS_BRANCH%"
if not defined PROJECT_NAME set "ERR_TEXT=PROJECT_NAME darf nicht leer sein."
if not defined PROJECT_NAME set "ERR_CODE=2"
if not defined PROJECT_NAME goto :fail
if not defined BRANCH set "ERR_TEXT=BRANCH darf nicht leer sein."
if not defined BRANCH set "ERR_CODE=2"
if not defined BRANCH goto :fail

echo ============================================================
echo  Cloudflare-Pages-Deployment
echo  Projekt:     %PROJECT_NAME%
echo  Branch:      %BRANCH%
echo  Quellordner: %SCRIPT_DIR%
echo  GitHub-Push: %DO_PUSH% (1 = github-push.bat vorher, 0 = ohne)
echo ============================================================
echo.

rem --- [1/5] Voraussetzungen -----------------------------------------------
echo [1/5] Voraussetzungen pruefen ...
where node >nul 2>&1
if errorlevel 1 (
    set "ERR_TEXT=Node.js wurde nicht gefunden. Bitte Node.js installieren und ein neues Terminal oeffnen."
    goto :fail
)
where npx >nul 2>&1
if errorlevel 1 (
    set "ERR_TEXT=npx wurde nicht gefunden. npx wird mit Node.js installiert; bitte Node.js pruefen."
    goto :fail
)
if not exist "%SCRIPT_DIR%\index.html" (
    set "ERR_TEXT=index.html fehlt in %SCRIPT_DIR%. Das Skript muss im Ordner der Landingpage liegen."
    goto :fail
)
echo   OK: node, npx und index.html gefunden.

if not exist "%SCRIPT_DIR%\wrangler.toml" goto :toml_checked
findstr /I /C:"%PROJECT_NAME%" "%SCRIPT_DIR%\wrangler.toml" >nul 2>&1
if not errorlevel 1 goto :toml_checked
echo   WARNUNG: wrangler.toml enthaelt nicht den Projektnamen "%PROJECT_NAME%".
echo            Bitte PROJECT_NAME im Skript und "name" in wrangler.toml angleichen.
:toml_checked

if not defined TEMP set "TEMP=%SystemRoot%\Temp"
:pick_work_dir
set "WORK_DIR=%TEMP%\accessklar-deploy-%RANDOM%%RANDOM%"
if exist "%WORK_DIR%" goto :pick_work_dir
mkdir "%WORK_DIR%" >nul 2>&1
if errorlevel 1 (
    set "ERR_TEXT=Temporaerer Arbeitsordner konnte nicht erstellt werden."
    echo   Betroffener Ordner: !WORK_DIR!
    goto :fail
)
set "STAGE_DIR=%WORK_DIR%\site"
set "AUTH_LOG=%WORK_DIR%\wrangler-whoami.log"
echo   OK: temporaerer Arbeitsordner: %WORK_DIR%

rem --- [2/5] Optionale GitHub-Sicherung ------------------------------------
echo.
if "%DO_PUSH%"=="0" goto :push_skipped
echo [2/5] GitHub-Sicherung mit github-push.bat pushen ...
if not exist "%SCRIPT_DIR%\github-push.bat" (
    set "ERR_CODE=3"
    set "ERR_TEXT=github-push.bat wurde nicht gefunden. Push ueberspringen mit --no-push."
    goto :fail
)
set "PUSH_MSG="
if defined GIT_PUSH_MESSAGE set "PUSH_MSG=%GIT_PUSH_MESSAGE%"
if defined PUSH_MSG goto :push_msg_ready
powershell -NoProfile -Command "Get-Date -Format 'yyyyMMdd HH:mm'" >"%WORK_DIR%\pushmsg.txt" 2>nul
if exist "%WORK_DIR%\pushmsg.txt" set /p PUSH_MSG=<"%WORK_DIR%\pushmsg.txt"
if not defined PUSH_MSG set "PUSH_MSG=Update landingpage"
:push_msg_ready
echo   Commit-Nachricht: %PUSH_MSG%
call "%SCRIPT_DIR%\github-push.bat" "%PUSH_MSG%"
set "PUSH_RC=%ERRORLEVEL%"
if not "%PUSH_RC%"=="0" (
    set "ERR_CODE=%PUSH_RC%"
    set "ERR_TEXT=GitHub-Push abgebrochen oder fehlgeschlagen (Exit-Code %PUSH_RC%). Deployment wurde NICHT gestartet. Ohne --push nur deployen."
    goto :fail
)
echo   OK: GitHub-Push abgeschlossen.
goto :push_done

:push_skipped
echo [2/5] GitHub-Sicherung uebersprungen (--push aktiviert sie).

:push_done

rem --- [3/5] Cloudflare-Anmeldung ------------------------------------------
echo.
echo [3/5] Cloudflare-Anmeldung pruefen ...
if defined CLOUDFLARE_API_TOKEN if not defined CLOUDFLARE_ACCOUNT_ID (
    set "ERR_TEXT=CLOUDFLARE_API_TOKEN ist gesetzt, aber CLOUDFLARE_ACCOUNT_ID fehlt. Bitte beide Umgebungsvariablen setzen."
    goto :fail
)
call :check_auth
if "%AUTH_OK%"=="1" goto :auth_ok
echo   Hinweis: wrangler whoami meldet keine gueltige Anmeldung.
type "%AUTH_LOG%"
echo.
echo   Starte "npx wrangler login" (Browser-Anmeldung) ...
call npx --yes wrangler login
set "LOGIN_RC=%ERRORLEVEL%"
if not "%LOGIN_RC%"=="0" (
    set "ERR_CODE=%LOGIN_RC%"
    set "ERR_TEXT=Cloudflare-Login fehlgeschlagen oder abgebrochen (Exit-Code %LOGIN_RC%)."
    goto :fail
)
call :check_auth
if "%AUTH_OK%"=="0" goto :auth_missing

:auth_ok
echo   OK: Cloudflare-Anmeldung ist gueltig.
goto :auth_done

:auth_missing
type "%AUTH_LOG%"
set "ERR_TEXT=Keine gueltige Cloudflare-Anmeldung. Bitte npx wrangler login ausfuehren oder CLOUDFLARE_API_TOKEN und CLOUDFLARE_ACCOUNT_ID setzen."
goto :fail

:auth_done

rem --- [4/5] Staging-Ordner befuellen ---------------------------------------
echo.
echo [4/5] Oeffentliche Dateien in den Staging-Ordner kopieren ...
mkdir "%STAGE_DIR%" >nul 2>&1
if errorlevel 1 (
    set "ERR_TEXT=Staging-Ordner konnte nicht erstellt werden."
    echo   Betroffener Ordner: !STAGE_DIR!
    goto :fail
)

robocopy "%SCRIPT_DIR%" "%STAGE_DIR%" /E /XD ".git" ".wrangler" "node_modules" ".deploy" /XF ".git" "*.bat" "*.ps1" "*.sh" "README.md" "wrangler.toml" ".gitignore" /R:2 /W:1 /NFL /NDL /NP /NJH /NJS
set "ROBO_RC=%ERRORLEVEL%"
if %ROBO_RC% GEQ 8 (
    set "ERR_TEXT=robocopy fehlgeschlagen (Exit-Code %ROBO_RC%). Abbruch vor dem Deployment."
    goto :fail
)
if not exist "%STAGE_DIR%\index.html" (
    set "ERR_TEXT=index.html fehlt im Staging-Ordner. Abbruch vor dem Deployment."
    goto :fail
)
echo   OK: Staging-Ordner befuellt (Robocopy-Exit-Code %ROBO_RC%).

rem --- [5/5] Deployment ------------------------------------------------------
echo.
echo [5/5] Deployment auf Cloudflare Pages ...
echo   npx wrangler pages deploy "%STAGE_DIR%" --project-name=%PROJECT_NAME% --branch=%BRANCH% --commit-dirty=true
call npx --yes wrangler pages deploy "%STAGE_DIR%" --project-name=%PROJECT_NAME% --branch=%BRANCH% --commit-dirty=true
set "DEPLOY_RC=%ERRORLEVEL%"
if not "%DEPLOY_RC%"=="0" (
    set "ERR_CODE=%DEPLOY_RC%"
    set "ERR_TEXT=Deployment fehlgeschlagen (Exit-Code %DEPLOY_RC%)."
    goto :fail
)
echo.
echo Fertig. Produktions-URL: https://%PROJECT_NAME%.pages.dev
echo Fuer spaetere Updates einfach erneut ausfuehren.
set "EXIT_CODE=0"
goto :cleanup

rem --- Hilfsroutinen ---------------------------------------------------------
:check_auth
set "AUTH_OK=0"
call npx --yes wrangler whoami >"%AUTH_LOG%" 2>&1
if errorlevel 1 goto :eof
findstr /I /C:"logged in" "%AUTH_LOG%" >nul 2>&1
if errorlevel 1 goto :eof
set "AUTH_OK=1"
goto :eof

:fail
set "EXIT_CODE=1"
if defined ERR_CODE set "EXIT_CODE=%ERR_CODE%"
echo.
echo FEHLER: %ERR_TEXT%
echo.
goto :cleanup

:cleanup
set "FINAL_RC=%EXIT_CODE%"
if not defined WORK_DIR goto :cleanup_done
if not exist "%WORK_DIR%" goto :cleanup_done
rd /s /q "%WORK_DIR%" >nul 2>&1
if not exist "%WORK_DIR%" goto :cleanup_done
ping -n 2 127.0.0.1 >nul
rd /s /q "%WORK_DIR%" >nul 2>&1
if exist "%WORK_DIR%" echo WARNUNG: Temporaerer Ordner konnte nicht entfernt werden: %WORK_DIR%
:cleanup_done
if "%PAUSE_AT_END%"=="1" pause
endlocal & exit /b %FINAL_RC%

:show_usage
echo Cloudflare-Pages-Deployment fuer die AccessAnalyzer-Landingpage
echo.
echo Aufruf:
echo   cloudflare-deploy.bat                      mit den Standardwerten
echo   cloudflare-deploy.bat --push               vorher github-push.bat ausfuehren
echo                                              (Commit-Nachricht automatisch: yyyyMMdd HH:mm)
echo   cloudflare-deploy.bat --no-push            ohne GitHub-Push (Standard)
echo   cloudflare-deploy.bat PROJEKT BRANCH       Standardwerte ueberschreiben
echo   cloudflare-deploy.bat --pause              am Ende auf Taste warten
echo   cloudflare-deploy.bat --help               diese Hilfe
echo.
echo Standardwerte:
echo   PROJECT_NAME = accessklar-landingpage  (muss zu wrangler.toml und deploy.ps1 passen)
echo   BRANCH       = main                    (ProductionBranch in deploy.ps1)
echo.
echo Ablauf:
echo   1. node, npx und index.html pruefen
echo   2. optional github-push.bat ausfuehren (nur mit --push; Abbruch stoppt das Deployment)
echo      Commit-Nachricht automatisch als yyyyMMdd HH:mm; ueberschreibbar per GIT_PUSH_MESSAGE
echo   3. Cloudflare-Anmeldung via npx wrangler whoami pruefen, bei Bedarf npx wrangler login
echo   4. oeffentliche Dateien per robocopy nach %%TEMP%%\...\site kopieren (ohne .git, .wrangler,
echo      node_modules, *.bat, *.ps1, *.sh, README.md, wrangler.toml, .gitignore)
echo   5. npx wrangler pages deploy ... --commit-dirty=true; Staging-Ordner wird danach geloescht
echo.
echo Anmeldung (eine Variante genuegt):
echo   OAuth-Login:  npx wrangler login
echo   API-Token:    CLOUDFLARE_API_TOKEN und CLOUDFLARE_ACCOUNT_ID als Umgebungsvariablen
echo                 setzen; Tokens niemals in Dateien ablegen.
echo.
echo Einklang: PROJECT_NAME/BRANCH muessen in wrangler.toml und deploy.ps1 gleich lauten.
endlocal & exit /b 0
