
@echo off
setlocal enabledelayedexpansion

set CONTAINER_NAME=gerrit

wsl --list --quiet >nul 2>&1
if errorlevel 1 (
    echo [ERROR] WSL not detected. Please install WSL and Podman.
    exit /b 1
)

if "%~1"=="" goto help
if /i "%~1"=="--help" goto help
if /i "%~1"=="-h" goto help

if /i "%~1"=="start" goto cmd_start
if /i "%~1"=="stop" goto cmd_stop
if /i "%~1"=="restart" goto cmd_restart
if /i "%~1"=="status" goto cmd_status
if /i "%~1"=="remove" goto cmd_remove
if /i "%~1"=="logs" goto cmd_logs

echo [ERROR] Unknown command: %~1
echo Use "%0 --help" to see available commands.
exit /b 1

:help
echo Gerrit Container Management Script (Podman / WSL)
echo.
echo Usage: %~nx0 [command] [options]
echo.
echo Commands:
echo   start      Start Gerrit container (create if not exists)
echo   stop       Stop Gerrit container
echo   restart    Restart Gerrit container
echo   status     Show container status
echo   logs       Show container logs
echo   remove     Remove container (data volumes kept)
echo.
echo Options:
echo   --help, -h Show this help message
echo.
echo Examples:
echo   %~nx0 start
echo   %~nx0 status
exit /b 0

:cmd_start
echo [START] Starting Gerrit container...
wsl docker start %CONTAINER_NAME% 2>nul
if errorlevel 1 (
    echo Container not found, creating and starting a new one...
    wsl docker run -d ^
      --name %CONTAINER_NAME% ^
      -p 8080:8080 ^
      -p 29418:29418 ^
      -v ~/gerrit/gerrit_data:/var/gerrit/git ^
      -v ~/gerrit/gerrit_db:/var/gerrit/db ^
      -v ~/gerrit/gerrit_index:/var/gerrit/index ^
      -v ~/gerrit/gerrit_cache:/var/gerrit/cache ^
      -e CANONICAL_WEB_URL=http://localhost:8080 ^
      docker.io/gerritcodereview/gerrit:latest
    if errorlevel 1 (
        echo [FAILED] Container creation failed.
        exit /b 1
    ) else (
        echo [SUCCESS] Gerrit container created and started.
    )
) else (
    echo [SUCCESS] Gerrit container started.
)
echo Access URL: http://localhost:8080
exit /b 0

:cmd_stop
echo [STOP] Stopping Gerrit container...
wsl docker stop %CONTAINER_NAME%
if errorlevel 1 (
    echo [FAILED] Container stop failed. It may not be running.
    exit /b 1
) else (
    echo [SUCCESS] Gerrit container stopped.
)
exit /b 0

:cmd_restart
echo [RESTART] Restarting Gerrit container...
wsl docker restart %CONTAINER_NAME%
if errorlevel 1 (
    echo [FAILED] Container restart failed.
    exit /b 1
) else (
    echo [SUCCESS] Gerrit container restarted.
)
exit /b 0

:cmd_status
echo [STATUS] Container %CONTAINER_NAME% status:
wsl docker ps -a --filter "name=%CONTAINER_NAME%"
exit /b 0

:cmd_logs
echo [LOGS] Showing recent logs (Ctrl+C to exit)...
wsl docker logs --tail 50 -f %CONTAINER_NAME%
exit /b 0

:cmd_remove
echo [WARNING] This will permanently delete container %CONTAINER_NAME%!
echo Data volumes (~/gerrit_*) will be kept.
set /p confirm="Confirm removal? (Type YES to proceed): "
if not "%confirm%"=="YES" (
    echo Operation cancelled.
    exit /b 0
)
echo Stopping and removing container...
wsl docker stop %CONTAINER_NAME% >nul 2>&1
wsl docker rm %CONTAINER_NAME%
if errorlevel 1 (
    echo [FAILED] Container removal failed.
    exit /b 1
) else (
    echo [SUCCESS] Gerrit container removed.
)
exit /b 0