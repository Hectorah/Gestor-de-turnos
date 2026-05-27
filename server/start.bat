@echo off
echo =========================================
echo Servidor de Turnos Carnicería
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
    echo PM2 no está instalado. Instalando PM2 globalmente...
    call npm install -g pm2
    if %errorlevel% neq 0 (
        echo ERROR: No se pudo instalar PM2.
        pause
        exit /b 1
    )
    echo PM2 instalado correctamente.
    echo.
)

REM Verificar si hay dependencias instaladas
if not exist "node_modules" (
    echo Instalando dependencias del proyecto...
    call npm install
    if %errorlevel% neq 0 (
        echo ERROR: No se pudieron instalar las dependencias.
        pause
        exit /b 1
    )
)

REM Iniciar servidor con PM2
echo Iniciando servidor con PM2...
echo.

REM Verificar si el proceso ya está ejecutándose con PM2
pm2 describe carniceria-turnos >nul 2>nul
if %errorlevel% equ 0 (
    echo El servidor ya está ejecutándose con PM2.
    echo.
    echo Comandos útiles de PM2:
    echo   pm2 status                 - Ver estado de todos los procesos
    echo   pm2 logs carniceria-turnos - Ver logs del servidor
    echo   pm2 stop carniceria-turnos - Detener el servidor
    echo   pm2 restart carniceria-turnos - Reiniciar el servidor
    echo   pm2 delete carniceria-turnos - Eliminar el proceso de PM2
    echo.
    pause
    exit /b 0
)

REM Iniciar el servidor con PM2
echo Iniciando nuevo proceso con PM2...
pm2 start server.js --name "carniceria-turnos" --watch

if %errorlevel% neq 0 (
    echo ERROR: No se pudo iniciar el servidor con PM2.
    pause
    exit /b 1
)

echo.
echo =========================================
echo Servidor iniciado correctamente con PM2!
echo =========================================
echo.
echo El servidor ahora se ejecutará en segundo plano y se mantendrá
echo activo incluso si se cierra esta ventana de comandos.
echo.

REM Mostrar estado actual de PM2
echo Estado actual del servidor:
echo.
pm2 status carniceria-turnos
echo.

echo Comandos útiles de PM2:
echo   pm2 status                 - Ver estado de todos los procesos
echo   pm2 logs carniceria-turnos - Ver logs del servidor
echo   pm2 stop carniceria-turnos - Detener el servidor
echo   pm2 restart carniceria-turnos - Reiniciar el servidor
echo   pm2 delete carniceria-turnos - Eliminar el proceso de PM2
echo.
echo Para configurar PM2 para que se inicie automáticamente al arrancar el sistema:
echo   pm2 startup
echo   pm2 save
echo.
echo Esta ventana se cerrará automáticamente en 10 segundos...
timeout /t 10