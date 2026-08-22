Param(
  [parameter(mandatory)] [string]$root,
  [parameter(mandatory)] [string]$src,
  [parameter(mandatory)] [string]$dst,
  [parameter(mandatory)] [string]$objcopy,
  [parameter(mandatory)] [string]$as,
  [parameter(mandatory)] [string]$ntvdm64,
  [string]$dll
)

$ErrorActionPreference = "Stop"

$ntvdm64Arm64 = Join-Path $ntvdm64 "ntvdm64.dll\bin\Release\System32\ntvdm64.dll"
$ntvdm64X86 = Join-Path $ntvdm64 "ntvdm64.dll\bin\Release\SysWOW64\ntvdm64.dll"

if (!(Test-Path $ntvdm64Arm64))
{
  throw "ARM64EC ntvdm64.dll not found: $ntvdm64Arm64"
}
if (!(Test-Path $ntvdm64X86))
{
  throw "x86 ntvdm64.dll not found: $ntvdm64X86"
}

$packageArgs = @{
  root = $root
  src = $src
  dst = $dst
  objcopy = $objcopy
  as = $as
}
if ($dll)
{
  $packageArgs.dll = $dll
}

& (Join-Path $PSScriptRoot "package.ps1") @packageArgs

Remove-Item (Join-Path $dst "install.lnk")
Remove-Item (Join-Path $dst "install (no console).lnk")
Copy-Item $ntvdm64Arm64 (Join-Path $dst "ntvdm64-arm64.dll")
Copy-Item $ntvdm64X86 (Join-Path $dst "ntvdm64-x86.dll")
Copy-Item (Join-Path $root "install-arm64.bat") $dst
Copy-Item (Join-Path $root "README-ARM64.md") (Join-Path $dst "README-ARM64.txt")
