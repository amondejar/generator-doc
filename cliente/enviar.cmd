@echo off
rem Arrastra una carpeta encima de este fichero, o ejecutalo dentro de la carpeta.
rem La primera vez te pedira la URL del servicio y la clave de acceso.
set "CARPETA=%~1"
if "%CARPETA%"=="" set "CARPETA=%CD%"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0enviar.ps1" "%CARPETA%"
echo.
pause
