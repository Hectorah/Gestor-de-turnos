@echo off
echo =========================================
echo Servidor de Turnos Carnicería (Modo Debug)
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

echo Node.js encontrado en:
where node
echo.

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
) else (
    echo PM2 encontrado en:
    where pm2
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
    echo Dependencias instaladas correctamente.
    echo.
) else (
    echo Dependencias ya instaladas.
    echo.
)

REM Verificar si el proceso ya está ejecutándose con PM2
echo Verificando si el servidor ya está ejecutándose...
pm2 describe carniceria-turnos
if %errorlevel% equ 0 (
    echo.
    echo El servidor ya está ejecutándose con PM2.
    echo.
    echo Estado actual:
    pm2 status carniceria-turnos
    echo.
    pause
    exit /b 0
)

REM Iniciar servidor con PM2
echo Iniciando nuevo proceso con PM2...
echo Comando: pm2 start server.js --name "carniceria-turnos" --watch
echo.
pm2 start server.js --name "carniceria-turnos" --watch

if %errorlevel% neq 0 (
    echo ERROR: No se pudo iniciar el servidor con PM2.
    echo.
    echo Intentando iniciar sin el flag --watch...
    pm2 start server.js --name "carniceria-turnos"
    if %errorlevel% neq 0 (
        echo ERROR: No se pudo iniciar el servidor con PM2.
        pause
        exit /b 1
    )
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

echo Para verificar que la API está funcionando:
echo 1. Abre un navegador web
echo 2. Ve a: http://localhost:3000 (o el puerto configurado en server.js)
echo.
echo Comandos útiles de PM2:
echo   pm2 status                 - Ver estado de todos los procesos
echo   pm2 logs carniceria-turnos - Ver logs del servidor
echo   pm2 stop carniceria-turnos - Detener el servidor
echo   pm2 restart carniceria-turnos - Reiniciar el servidor
echo   pm2 delete carniceria-turnos - Eliminar el proceso de PM2
echo.
echo Presiona cualquier tecla para cerrar esta ventana...
pause >nul