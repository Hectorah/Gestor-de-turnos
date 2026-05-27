@echo off
echo =========================================
echo Mostrando Logs del Servidor de Turnos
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
    pause
    exit /b 0
)

REM Mostrar logs
echo Mostrando logs del servidor...
echo Presiona Ctrl+C para salir.
echo.
pm2 logs carniceria-turnos