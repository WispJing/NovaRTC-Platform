@echo off
setlocal enabledelayedexpansion

set "ROOT_DIR=%~dp0.."
set "REPOS=NovaRTC NovaRTCAdmin NovaRTCClient NovartcMcp"

echo Root repository: %ROOT_DIR%

for %%R in (%REPOS%) do (
  call :pull_repo %%R
  if errorlevel 1 exit /b 1
)

echo.
echo Nested repository pull complete.
endlocal
exit /b 0

:pull_repo
set "REPO_NAME=%~1"
set "REPO_DIR=%ROOT_DIR%\%REPO_NAME%"

echo.
echo ==^> Pulling !REPO_NAME!

if not exist "%REPO_DIR%\.git" (
  echo Skipped: %REPO_DIR% is not a Git repository.
  exit /b 0
)

git -C "%REPO_DIR%" diff --quiet
if errorlevel 1 (
  echo Skipped: !REPO_NAME! has unstaged changes.
  exit /b 0
)

git -C "%REPO_DIR%" diff --cached --quiet
if errorlevel 1 (
  echo Skipped: !REPO_NAME! has staged but uncommitted changes.
  exit /b 0
)

set "BRANCH="
for /f "delims=" %%B in ('git -C "%REPO_DIR%" branch --show-current') do set "BRANCH=%%B"
if defined BRANCH (
  echo Branch: !BRANCH!
) else (
  echo Branch: detached
)

git -C "%REPO_DIR%" pull --ff-only
if errorlevel 1 (
  echo Failed: git pull --ff-only did not complete for !REPO_NAME!.
  exit /b 1
)

exit /b 0
