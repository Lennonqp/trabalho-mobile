@echo off
chcp 65001 >nul
cd /d "%~dp0"
set FLUTTER=C:\Users\lennon\Downloads\flutter_windows_3.47.9-stable\flutter\bin\flutter.bat

echo ===== Monitora Campo =====
echo Fechando algum Flutter que tenha ficado travado...
taskkill /F /IM dart.exe >nul 2>&1
taskkill /F /IM dartaotruntime.exe >nul 2>&1

echo.
echo [1/2] Baixando os pacotes (inclusive os do Firebase)...
call "%FLUTTER%" pub get
if errorlevel 1 goto erro

echo.
echo [2/2] Ligando o app em http://localhost:5000
echo O navegador abre sozinho daqui a pouco. Se abrir antes de terminar,
echo espere aparecer "is being served" aqui e aperte F5 no navegador.
echo NAO feche esta janela enquanto estiver usando o app.
set OPERA=%LOCALAPPDATA%\Programs\Opera\opera.exe
if exist "%OPERA%" (
  start "" powershell -WindowStyle Hidden -Command "Start-Sleep 60; Start-Process -FilePath '%OPERA%' -ArgumentList 'http://localhost:5000'"
) else (
  start "" cmd /c "timeout /t 60 >nul & start http://localhost:5000"
)
call "%FLUTTER%" run -d web-server --web-port 5000
goto fim

:erro
echo.
echo Deu erro ao baixar os pacotes. Tire um print desta janela.

:fim
pause
