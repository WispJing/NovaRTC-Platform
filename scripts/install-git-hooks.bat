@echo off
setlocal

set "ROOT_DIR=%~dp0.."

if not exist "%ROOT_DIR%\.git" (
  echo Current directory is not the top-level Git repository: %ROOT_DIR%
  exit /b 1
)

echo + git config -C "%ROOT_DIR%" core.hooksPath .githooks
git -C "%ROOT_DIR%" config core.hooksPath .githooks
if errorlevel 1 exit /b 1

echo Installed repository hooks.
echo After future 'git pull' or merge operations in the outer repository, nested repositories will sync automatically.
endlocal
exit /b 0
