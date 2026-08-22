@echo off
setlocal

if /i "%~1"=="elevated" goto install

set "InstallMode=%~1"
if not defined InstallMode set "InstallMode=windowed"
powershell.exe -NoProfile -Command "$ErrorActionPreference = 'Stop'; $process = Start-Process -FilePath '%~f0' -ArgumentList 'elevated','%InstallMode%' -Verb RunAs -Wait -PassThru; exit $process.ExitCode"
exit /b %errorlevel%

:install
set "MappedExeName=otvdmw.exe"
if /i "%~2"=="console" set "MappedExeName=otvdm.exe"

if not exist "%~dp0ntvdm64-arm64.dll" goto missing
if not exist "%~dp0ntvdm64-x86.dll" goto missing
if not exist "%~dp0%MappedExeName%" goto missing

if exist "%SystemRoot%\System32\ntvdm64.dll" (
  fc.exe /b "%~dp0ntvdm64-arm64.dll" "%SystemRoot%\System32\ntvdm64.dll" >nul 2>&1
  if not errorlevel 1 goto system32_done
)
copy /y "%~dp0ntvdm64-arm64.dll" "%SystemRoot%\System32\ntvdm64.dll" >nul || goto failed
:system32_done

if exist "%SystemRoot%\SysWOW64\ntvdm64.dll" (
  fc.exe /b "%~dp0ntvdm64-x86.dll" "%SystemRoot%\SysWOW64\ntvdm64.dll" >nul 2>&1
  if not errorlevel 1 goto syswow64_done
)
copy /y "%~dp0ntvdm64-x86.dll" "%SystemRoot%\SysWOW64\ntvdm64.dll" >nul || goto failed
:syswow64_done

reg.exe delete "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\NtVdm64\OTVDM" /f /reg:64 >nul 2>&1
reg.exe delete "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\NtVdm64\OTVDM" /f /reg:32 >nul 2>&1

for %%V in (64 32) do (
  reg.exe add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\NtVdm64\0OTVDM" /v CommandLine /t REG_SZ /f /d " --ntvdm64: \"%%m\" --ntvdm64-args: %%c" /reg:%%V >nul || goto failed
  reg.exe add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\NtVdm64\0OTVDM" /v InternalName /t REG_SZ /f /d "*" /reg:%%V >nul || goto failed
  reg.exe add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\NtVdm64\0OTVDM" /v ProductName /t REG_SZ /f /d "*" /reg:%%V >nul || goto failed
  reg.exe add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\NtVdm64\0OTVDM" /v ProductVersion /t REG_SZ /f /d "*" /reg:%%V >nul || goto failed
  reg.exe add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\NtVdm64\0OTVDM" /v MappedExeName /t REG_SZ /f /d "%~dp0%MappedExeName%" /reg:%%V >nul || goto failed
)

echo winevdm ARM64 installation completed successfully.
exit /b 0

:missing
echo A required package file is missing. 1>&2
exit /b 1

:failed
echo winevdm ARM64 installation failed. 1>&2
exit /b 1
