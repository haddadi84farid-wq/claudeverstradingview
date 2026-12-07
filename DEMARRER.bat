@echo off
REM Double-clic : sauvegarde le journal, met a jour le projet, lance TradingView avec CDP,
REM verifie le lien Claude (reconnexion du compte si besoin) et ouvre Claude.

REM git pull peut modifier ce fichier pendant qu'il tourne : on execute une copie dans TEMP.
if /i "%~1"=="--copie" goto suite
copy /y "%~f0" "%TEMP%\demarrer_trading.bat" >nul
"%TEMP%\demarrer_trading.bat" --copie "%~dp0"
:suite
cd /d "%~2"
title DEMARRAGE TRADING

echo.
echo [1/5] Sauvegarde du journal et mise a jour du projet...
git add journal >nul 2>&1
git diff --cached --quiet
if errorlevel 1 git commit -q -m "journal : trades locaux (auto)"
git pull --no-edit
if errorlevel 1 (
    git merge --abort >nul 2>&1
    echo.
    echo  ATTENTION : mise a jour impossible ^(fichier modifie hors journal ou conflit^).
    echo  Rien n'est perdu. Demandez a Claude : "git status et regle la mise a jour".
)

echo.
echo [2/5] TradingView avec CDP (port 9222)...
call :cdp
if not errorlevel 1 (
    echo       Deja actif.
    goto compte
)
tasklist /fi "imagename eq TradingView.exe" | find /i "TradingView.exe" >nul
if not errorlevel 1 (
    echo.
    echo  TradingView est ouvert SANS CDP : Claude ne pourra pas le lire.
    echo  Fermez TradingView completement ^(croix + icone pres de l'horloge, clic droit, Quitter^),
    echo  puis appuyez sur une touche ici.
    pause >nul
)
start "TRADINGVIEW CDP - NE PAS FERMER" /min powershell -NoProfile -ExecutionPolicy Bypass -NoExit -File "%CD%\scripts\launch_tv_debug.ps1" -Port 9222
echo       Attente de TradingView (60 s max)...
powershell -NoProfile -Command "for($i=0;$i -lt 30;$i++){try{$r=[Net.HttpWebRequest]::Create('http://127.0.0.1:9222/json/version');$r.Proxy=$null;$r.Timeout=2000;$r.GetResponse().Close();exit 0}catch{Start-Sleep 2}};exit 1"
if errorlevel 1 (
    echo.
    echo  ECHEC : TradingView ne repond pas sur le port 9222.
    echo  Regardez la fenetre "TRADINGVIEW CDP" dans la barre des taches.
    pause
    exit
)
echo       OK.

:compte
echo.
echo [3/5] Compte Claude...
if defined ANTHROPIC_API_KEY (
    echo  ATTENTION : la variable ANTHROPIC_API_KEY est definie.
    echo  Claude sera facture a l'usage ^(API^) et le lien avec l'app peut refuser de demarrer.
) else (
    echo       OK.
)

echo.
echo [4/5] Lien avec l'app Claude...
call :lien
if not errorlevel 1 (
    echo       Deja actif.
    goto prompt
)
call :demarrer_lien
call :lien
if not errorlevel 1 (
    echo       OK.
    goto prompt
)
echo.
echo  Le lien s'est arrete : le compte Claude n'est plus connecte.
echo  Une page va s'ouvrir dans le navigateur : connectez-vous avec votre compte claude.ai
echo  ^(abonnement^), autorisez, puis revenez ici.
call claude auth login
call :demarrer_lien
call :lien
if errorlevel 1 (
    echo.
    echo  ECHEC du lien : regardez la fenetre "LIEN CLAUDE" et envoyez une capture a Claude.
) else (
    echo       OK.
)

:prompt
echo.
echo [5/5] Copie du prompt d'analyse dans le presse-papiers...
powershell -NoProfile -Command "Get-Content '1_TRADING\1_PROMPT_ANALYSE.txt' -Raw -Encoding UTF8 | Set-Clipboard"
echo       OK.

echo.
echo ================================================================
echo  PRET. TradingView : PEPPERSTONE:XAUUSD en 15 min.
echo.
echo   [P] Claude dans une fenetre a part, deja relie a TradingView,
echo       l'analyse demarre toute seule.  ^(par defaut dans 20 s^)
echo   [A] App Claude : Nouveau, environnement DESKTOP-H2QVCVL,
echo       mode Manuel, Ctrl+V, Entree.
echo.
echo  Ne fermez pas les fenetres "TRADINGVIEW CDP" et "LIEN CLAUDE".
echo ================================================================
choice /c PA /n /t 20 /d P /m "Votre choix (P ou A) : "
if errorlevel 2 exit
REM cmd et non PowerShell : PowerShell bloque claude.ps1 (strategie d'execution des scripts).
start "CLAUDE ANALYSE" /d "%CD%" cmd /k claude "Lis le fichier 1_TRADING/1_PROMPT_ANALYSE.txt et execute-le exactement."
exit

:cdp
powershell -NoProfile -Command "try{$r=[Net.HttpWebRequest]::Create('http://127.0.0.1:9222/json/version');$r.Proxy=$null;$r.Timeout=2000;$r.GetResponse().Close();exit 0}catch{exit 1}"
exit /b %errorlevel%

:lien
REM Le lien est actif seulement si le processus claude remote-control tourne
REM (une fenetre cmd restee ouverte apres une erreur ne compte pas).
powershell -NoProfile -Command "if(Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -like '*remote-control*' -and $_.Name -notin @('cmd.exe','powershell.exe','pwsh.exe','conhost.exe') }){exit 0}else{exit 1}"
exit /b %errorlevel%

:demarrer_lien
REM Ferme une ancienne fenetre LIEN CLAUDE restee sur une erreur, puis relance le lien.
taskkill /fi "WINDOWTITLE eq LIEN CLAUDE*" >nul 2>&1
start "LIEN CLAUDE - NE PAS FERMER" /min /d "%CD%" cmd /k claude remote-control
echo       Demarrage du lien (10 s)...
powershell -NoProfile -Command "Start-Sleep 10"
exit /b 0
