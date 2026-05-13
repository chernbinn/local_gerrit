@echo off
setlocal enabledelayedexpansion
REM VERSION
set "VERSION=2.0.0"

REM ============================================
REM Script: sync_gerrit_review.bat
REM Purpose: Auto sync upstream main to gerrit-main with Change-Id
REM Commands:
REM   sync_gerrit_review <project>                - Normal sync for the specified project. If no configuration exists, automatically run the wizard.
REM   sync_gerrit_review <project> --show-config  - Show current configuration
REM   sync_gerrit_review <project> --set-config   - Interactively modify configuration
REM   sync_gerrit_review <project> --reset-config - Reset configuration to default values
REM   sync_gerrit_review <project> --show-state   - Show current tracked commit hash
REM   sync_gerrit_review --help                   - Show this help
REM ============================================

set "CONFIG_BASE=%USERPROFILE%\.gerrit_review"
if not exist "%CONFIG_BASE%" mkdir "%CONFIG_BASE%"

REM Help
if "%1"=="--help" goto help
if "%1"=="/?" goto help
if "%1"=="-h" goto help

set "PROJECT_NAME=%1"
if "%PROJECT_NAME%"=="" (
    echo Please specify a project name, e.g.: sync_gerrit_review hiclaw
    exit /b 1
)
set repo_path=%cd%
set "CONFIG_FILE=%CONFIG_BASE%\%PROJECT_NAME%.cfg"
REM ========== pre-check ==========
if not exist "%CONFIG_FILE%" (    
    if "%2%"=="" (
      echo Configuration for project "%PROJECT_NAME%" not found. Running wizard...
      goto wizard
    )
    echo Project "%PROJECT_NAME%" not configured.
    echo Please run "sync_gerrit_review %PROJECT_NAME%" first to configure.
    exit /b 1
)

REM Read configuration
for /f "usebackq tokens=1,* delims==" %%a in ("%CONFIG_FILE%") do (
    set "%%a=%%b"
)

REM Check required fields
if "%repo_path%"=="" goto error_config
if "%upstream_remote%"=="" set "upstream_remote=origin"
if "%remote_branch%"=="" set "remote_branch=main"
if "%track_branch%"=="" set "track_branch=%remote_branch%"
if "%target_branch%"=="" set "target_branch=gerrit-%track_branch%"
if "%gerrit_remote%"=="" set "gerrit_remote=gerrit"
if "%gerrit_branch%"=="" set "gerrit_branch=%target_branch%"

REM Change to repository directory
cd /d "%repo_path%" 2>nul
if errorlevel 1 (
    echo Error: Cannot access repository path: "%repo_path%"
    exit /b 1
)

REM Check if git is available
git --version >nul 2>&1
if errorlevel 1 (
    echo Error: git command not found. Please ensure Git is installed and in PATH.
    exit /b 1
)
REM ========== pre-check END ==========

REM ========== COMMAND parse ==========
REM Handle config commands
set "CMD=%2"
if "%CMD%"=="--show-config" goto show_config
if "%CMD%"=="--set-config" goto set_config
if "%CMD%"=="--reset-config" goto reset_config
if "%CMD%"=="--show-state" goto show_state
if not "%CMD%"=="" (
    echo Unknown option: %CMD%
    echo Use "sync_gerrit_review --help" for usage.
    exit /b 1
)
REM ========== COMMAND parse END ==========

REM ========== Normal sync ==========
REM Output project info
echo Project: %PROJECT_NAME%
echo Repository: %repo_path%
echo Upstream: %upstream_remote%/%remote_branch%
echo Local tracking branch: %track_branch%
echo Target branch: %target_branch%
echo Gerrit remote branch: %gerrit_remote%/%gerrit_branch%

set "last_commit="
call :get_last_commit %track_branch% %target_branch% last_commit
if "!last_commit!"=="" (
    echo No common commit found. Make sure branches have common history between %track_branch% and %target_branch%.
    exit /b 1
)
echo Last synced commit (from commit message): !last_commit!

ping -n 1 127.0.0.1 >nul
for /f %%i in ('powershell -Command "[System.Diagnostics.Process]::GetCurrentProcess().Id"') do set "MY_PID=%%i"
echo My PID is: %MY_PID%
echo.

REM Switch to target branch
for /f "tokens=*" %%i in ('git symbolic-ref --short HEAD') do set "current_branch=%%i"
if not "%current_branch%"=="%target_branch%" (
    echo Current branch is %current_branch%, switching to %target_branch% first.
    exit /b 1
)

REM Check if working directory is clean
git status --porcelain > "%TEMP%\git_status.txt"
findstr /r /c:"^." "%TEMP%\git_status.txt" >nul
if not errorlevel 1 (
    echo Error: Working directory has uncommitted changes. Please commit or stash them.
    del "%TEMP%\git_status.txt"
    exit /b 1
)
del "%TEMP%\git_status.txt"

REM Ask to pull local tracking branch
set /p "pull_choice=Update local %track_branch% branch (git pull) ? (Y/N, default Y): "
if /i not "%pull_choice%"=="N" (
    echo Updating local %track_branch% from %upstream_remote%/%remote_branch% ...
    git checkout %track_branch% || exit /b 1
    git pull %upstream_remote% %remote_branch% || echo Warning: git pull failed, local branch may be outdated.
    git checkout %target_branch% || exit /b 1
)

echo Last synced commit: !last_commit!
REM Remove possible spaces (the set /p already removes trailing newline, but extra spaces could be present)
set "last_commit=!last_commit: =!"
REM Verify that this commit exists in track_branch
git rev-parse --verify "!last_commit!" >nul 2>&1
if errorlevel 1 (
    echo Warning: Last synced commit !last_commit! does not exist in %track_branch%.
    exit /b 1
)

REM Get new commits list (oldest to newest) from last_commit..track_branch
echo Getting new commits list from !last_commit!..%track_branch%...
set "new_commits_file=%TEMP%\new_commits.txt"
echo git log !last_commit!..%track_branch% --oneline --reverse --first-parent
git log !last_commit!..%track_branch% --oneline --reverse --first-parent > "%new_commits_file%"

REM Check if there are new commits
for %%I in ("%new_commits_file%") do if %%~zI equ 0 (
    echo No new commits to sync.
    del "%new_commits_file%" 2>nul
    exit /b 0
)

echo Found new commits:
type "%new_commits_file%"
echo.

REM Process each commit
set "count=0"
for /f "tokens=1,*" %%a in ('type "%new_commits_file%"') do (
    set /a count+=1
    set "commit_id=%%a"
    set "commit_msg=%%b"
    echo.
    echo [!count!] Processing commit: !commit_id!
    echo Message: !commit_msg!

    REM Save full commit message
    set "full_msg_file=%TEMP%\full_msg_!count!.txt"
    git log -1 --format=%%B !commit_id! > "!full_msg_file!"
    echo cherry picked from commit !commit_id! >> "!full_msg_file!"

    REM Cherry-pick without commit
    git cherry-pick -n !commit_id! >nul 2>&1

    REM Check if there are unresolved conflicts (UU in status)
    git status --porcelain > "%TEMP%\status_after.txt"
    findstr /r /c:"^UU" "%TEMP%\status_after.txt" >nul
    if not errorlevel 1 (
        echo Error: Merge conflict detected. Please resolve manually, then run:
        echo   git add .
        echo   git cherry-pick --continue
        echo After that, re-run this script to continue.
        del "%new_commits_file%" 2>nul
        del "%TEMP%\status_after.txt" 2>nul
        exit /b 1
    )
    del "%TEMP%\status_after.txt" 2>nul

    REM Commit (Change-Id will be added by commit-msg hook)
    git commit -F "!full_msg_file!" >nul 2>&1
    if errorlevel 1 (
        echo Error: Commit failed. Possibly missing commit-msg hook.
        echo Please install hook: curl -o .git/hooks/commit-msg http://localhost:8080/tools/hooks/commit-msg
        del "%new_commits_file%"
        exit /b 1
    )
    del "!full_msg_file!" 2>nul
    echo Successfully committed with Change-Id.
)

del "%new_commits_file%" 2>nul
echo.
echo All new commits processed.
echo Hint: Now you can run 'git push %gerrit_remote% HEAD:refs/for/%gerrit_branch%' to push to Gerrit for review.
exit /b 0

REM ========== Wizard ==========
:wizard
echo.
echo Wizard: Create new project configuration
echo ----------------------------------------
echo The following configuration (press Enter to use default):
echo.
set /p "PROJECT_NAME=Project name (default %PROJECT_NAME%): "
if "%PROJECT_NAME%"=="" (
    echo Project name cannot be empty.
    goto wizard
)
set "CONFIG_FILE=%CONFIG_BASE%\%PROJECT_NAME%.cfg"
echo Enter repository path (absolute):
set /p "repo_path=Project root path (default %repo_path%): "
if "%repo_path%"=="" (
    echo Repository path cannot be empty.
    goto wizard
)
set /p "upstream_remote=Upstream remote (default origin): "
if "%upstream_remote%"=="" set "upstream_remote=origin"
set /p "remote_branch=Upstream branch (default main): "
if "%remote_branch%"=="" set "remote_branch=main"
set /p "track_branch=Local tracking branch (default %remote_branch%): "
if "%track_branch%"=="" set "track_branch=%remote_branch%"
set /p "target_branch=Target local branch (default gerrit-%track_branch%): "
if "%target_branch%"=="" set "target_branch=gerrit-%track_branch%"
set /p "gerrit_remote=Gerrit upstream remote (default gerrit): "
if "%gerrit_remote%"=="" set "gerrit_remote=gerrit"
set /p "gerrit_branch=Gerrit upstream branch (default %target_branch%): "
if "%gerrit_branch%"=="" set "gerrit_branch=%target_branch%"
REM Save configuration to %CONFIG_FILE%
(
    echo repo_path=%repo_path%
    echo upstream_remote=%upstream_remote%
    echo remote_branch=%remote_branch%
    echo track_branch=%track_branch%
    echo target_branch=%target_branch%
    echo gerrit_remote=%gerrit_remote%
    echo gerrit_branch=%gerrit_branch%
) > "%CONFIG_FILE%"
echo Configuration saved to %CONFIG_FILE%
exit /b 0

:error_config
echo Error: Configuration file %CONFIG_FILE% is missing required field 'repo_path'.
exit /b 1

REM ========== Config management ==========
:show_config
if not exist "%CONFIG_FILE%" (
    echo No configuration for project "%PROJECT_NAME%".
    echo Use "sync_gerrit_review --help" for usage.
    exit /b 1
)
echo Configuration for project "%PROJECT_NAME%":
type "%CONFIG_FILE%"
exit /b 0

:set_config
if not exist "%CONFIG_FILE%" (
    echo No configuration for project "%PROJECT_NAME%". Run without options to create.
    echo Use "sync_gerrit_review --help" for usage.
    exit /b 1
)
echo Current configuration:
type "%CONFIG_FILE%"
echo.
echo Enter new values (press Enter to keep current):
set /p "new_repo_path=Repository path: "
set /p "new_upstream_remote=Upstream remote: "
set /p "new_remote_branch=Remote branch: "
set /p "new_track_branch=Local tracking branch: "
set /p "new_target_branch=Target branch: "
set /p "new_gerrit_remote=Gerrit upstream remote: "
set /p "new_gerrit_branch=Gerrit upstream branch: "

REM Read existing values
for /f "usebackq tokens=1,* delims==" %%a in ("%CONFIG_FILE%") do (
    set "%%a=%%b"
)
if not "%new_repo_path%"=="" set "repo_path=%new_repo_path%"
if not "%new_upstream_remote%"=="" set "upstream_remote=%new_upstream_remote%"
if not "%new_remote_branch%"=="" set "remote_branch=%new_remote_branch%"
if not "%new_track_branch%"=="" set "track_branch=%new_track_branch%"
if not "%new_target_branch%"=="" set "target_branch=%new_target_branch%"
if not "%new_gerrit_remote%"=="" set "gerrit_remote=%new_gerrit_remote%"
if not "%new_gerrit_branch%"=="" set "gerrit_branch=%new_gerrit_branch%"
(
    echo repo_path=%repo_path%
    echo upstream_remote=%upstream_remote%
    echo remote_branch=%remote_branch%
    echo track_branch=%track_branch%
    echo target_branch=%target_branch%
    echo gerrit_remote=%gerrit_remote%
    echo gerrit_branch=%gerrit_branch%
) > "%CONFIG_FILE%"
echo Configuration updated.
exit /b 0

:reset_config
if not exist "%CONFIG_FILE%" (
    echo No configuration to reset.
    echo Use "sync_gerrit_review --help" for usage.
    exit /b 1
)
del "%CONFIG_FILE%"
echo Configuration for project "%PROJECT_NAME%" reset. Next run will start wizard.
exit /b 0

REM ---------- State management ----------
:show_state
REM set "last_commit="
call :get_last_commit %track_branch% %target_branch% last_commit
if "!last_commit!"=="" (
    echo No common commit found. Make sure branches have common history between %track_branch% and %target_branch%.
    exit /b 0
)
echo Last synced commit (from commit message): !last_commit!
exit /b 0

:help
echo.
echo Usage: sync_gerrit_review ^<command^> [options]
echo.
echo Commands:
echo   ^<project^>                 - Normal sync for the specified project. 
echo                              If no configuration exists, automatically run the wizard.
echo   ^<project^> --show-config  - Show current configuration
echo   ^<project^> --set-config   - Interactively modify configuration
echo   ^<project^> --reset-config - Delete configuration (run wizard on next sync)
echo   ^<project^> --show-state   - Show current tracked commit hash
echo   ^<project^> --set-state [commit-hash] - Set tracked commit hash (empty to clear)
echo   ^<project^> --clear-state  - Clear tracked commit hash (same as --set-state with no arg)
echo   --help                    - Show this help message
echo.
echo Example:
echo   sync_gerrit_review hiclaw
echo   sync_gerrit_review hiclaw --show-config
echo   sync_gerrit_review hiclaw --set-config
echo   sync_gerrit_review hiclaw --reset-config
echo   sync_gerrit_review hiclaw --show-state
echo   sync_gerrit_review hiclaw --set-state 90bfc05
echo   sync_gerrit_review hiclaw --clear-state
echo   sync_gerrit_review --help
exit /b 0

:get_last_commit
setlocal enabledelayedexpansion
set "track_branch=%~1"
set "target_branch=%~2"
set "result_var=%~3"
set "last_commit_val="
set "temp_file=%TEMP%\last_commit_msg_%RANDOM%.txt"
git log -1 --format=%%B "%target_branch%" > "%temp_file%" 2>nul
findstr /c:"cherry picked from commit " "%temp_file%" >nul
if not errorlevel 1 (
    for /f "tokens=5" %%i in ('findstr /c:"cherry picked from commit " "%temp_file%"') do set "last_commit_val=%%i"
    set "last_commit_val=!last_commit_val:~0,7!"
) else (
    REM First run: use merge-base between target branch and tracking branch
    for /f "tokens=*" %%i in ('git merge-base %target_branch% %track_branch% 2^>nul') do set "last_commit_base=%%i"
    if defined last_commit_base (
        echo No state history, using merge-base: !last_commit_base!
        set "last_commit_val=!last_commit_base: =!"
        set "last_commit_val=!last_commit_val:~0,7!"
    )
)
del "%temp_file%" 2>nul 
endlocal & set "%result_var%=%last_commit_val%"
goto :eof