@echo off
setlocal enabledelayedexpansion

set "ROOT_DIR=%~dp0.."
set "CONFIG_FILE=%ROOT_DIR%\scripts\nested-repos.conf"

echo Root repository: %ROOT_DIR%

if not exist "%CONFIG_FILE%" (
  echo Missing config file: %CONFIG_FILE%
  exit /b 1
)

for /f "usebackq eol=# tokens=1,2,3 delims=|" %%A in ("%CONFIG_FILE%") do (
  call :pull_repo "%%A" "%%B" "%%C"
  if errorlevel 1 exit /b 1
)

echo.
echo Nested repository pull complete.
endlocal
exit /b 0

:pull_repo
set "REPO_NAME=%~1"
set "REPO_URL=%~2"
set "REPO_BRANCH=%~3"
set "REPO_DIR=%ROOT_DIR%\%REPO_NAME%"

echo.
echo ==^> Pulling !REPO_NAME!

if not exist "%REPO_DIR%" (
  echo Missing: %REPO_DIR%
  echo ^+ git clone --branch !REPO_BRANCH! !REPO_URL! "%REPO_DIR%"
  git clone --branch "!REPO_BRANCH!" "!REPO_URL!" "%REPO_DIR%"
  if errorlevel 1 exit /b 1
  exit /b 0
)

if not exist "%REPO_DIR%\.git" (
  echo Skipped: %REPO_DIR% is not a Git repository.
  exit /b 0
)

git -C "%REPO_DIR%" remote get-url origin >nul 2>nul
if errorlevel 1 (
  echo ^+ git -C "%REPO_DIR%" remote add origin !REPO_URL!
  git -C "%REPO_DIR%" remote add origin "!REPO_URL!"
  if errorlevel 1 exit /b 1
) else (
  for /f "delims=" %%U in ('git -C "%REPO_DIR%" remote get-url origin') do set "CURRENT_URL=%%U"
  if /i not "!CURRENT_URL!"=="!REPO_URL!" (
    echo ^+ git -C "%REPO_DIR%" remote set-url origin !REPO_URL!
    git -C "%REPO_DIR%" remote set-url origin "!REPO_URL!"
    if errorlevel 1 exit /b 1
  )
)

echo ^+ git -C "%REPO_DIR%" diff --quiet
git -C "%REPO_DIR%" diff --quiet
if errorlevel 1 (
  echo Skipped: !REPO_NAME! has unstaged changes.
  exit /b 0
)

echo ^+ git -C "%REPO_DIR%" diff --cached --quiet
git -C "%REPO_DIR%" diff --cached --quiet
if errorlevel 1 (
  echo Skipped: !REPO_NAME! has staged but uncommitted changes.
  exit /b 0
)

set "BRANCH="
echo ^+ git -C "%REPO_DIR%" branch --show-current
for /f "delims=" %%B in ('git -C "%REPO_DIR%" branch --show-current') do set "BRANCH=%%B"
if defined BRANCH (
  echo Branch: !BRANCH!
) else (
  echo Branch: detached
)

echo ^+ git -C "%REPO_DIR%" pull --ff-only origin !REPO_BRANCH!
git -C "%REPO_DIR%" pull --ff-only origin "!REPO_BRANCH!"
if errorlevel 1 (
  echo Failed: git pull --ff-only did not complete for !REPO_NAME!.
  exit /b 1
)

exit /b 0
