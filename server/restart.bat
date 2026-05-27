@echo off
echo =========================================
echo Reiniciando Servidor de Turnos Carnicería
echo =========================================
echo.

REM Verificar si Node.js está instalado
where node >nul 2>nul
if %errorlevel% neq 0 (
    echo ERROR: Node.js no está instalado o no está en el PATH.
    echo Por favor instala Node.js desde: https://nodejs.org/
    pause
    exit /b 1
)

REM Verificar si PM2 está instalado
where pm2 >nul 2>nul
if %errorlevel% neq 0 (
    echo PM2 no está instalado.
    echo Ejecuta primero start.bat para instalar PM2.
    pause
    exit /b 1
)

REM Verificar si el proceso está ejecutándose
pm2 describe carniceria-turnos >nul 2>nul
if %errorlevel% neq 0 (
    echo El servidor no está ejecutándose con PM2.
    echo Iniciando servidor...
    call start.bat
    exit /b 0
)

REM Reiniciar el servidor
echo Reiniciando servidor...
pm2 restart carniceria-turnos

if %errorlevel% neq 0 (
    echo ERROR: No se pudo reiniciar el servidor.
    pause
    exit /b 1
)

echo.
echo =========================================
echo Servidor reiniciado correctamente!
echo =========================================
echo.
echo Para ver los logs del servidor:
echo   pm2 logs carniceria-turnos
echo.
echo Para ver el estado de todos los procesos:
echo   pm2 status
echo.
pause