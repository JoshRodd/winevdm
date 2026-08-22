# Building and installing winevdm on Windows 11 Arm

winevdm can run on Windows 11 Arm on an environment such as in a VM on an Apple Silicon-based MacBook Air M1, etc.

winevdm itself is still a Win32/x86 application. It relies on Windows 11's emulation of the x86 platform. Windows performs this emulation even when Windows is running in a VM on an Apple Silicon Mac; Rosetta 2 is not involved in executing Windows applications inside the guest.

Direct execution of Win16 applications also requires the ARM64 version of [`ntvdm64.dll`](https://github.com/otya128/ntvdm64.dll). The ARM64 package combines an x86 winevdm build with ARM64EC and x86 builds of this dispatcher DLL.

The resulting binary runs like this:

```text
Win16 x86 application
        -> x86 winevdm
        -> Windows x86-on-ARM emulation
        -> ARM64 Windows
```

These build instructions will help you build a version of winevdm that will install cleanly on an Arm system.

## Requirements

Install Visual Studio 2022 Build Tools with **Desktop development with C++**.

The installation must include:

- MSVC x86/x64 build tools
- Arm64-hosted MSVC tools capable of targeting x86
- MSVC ARM64/ARM64EC build tools
- A Windows 11 SDK

The x86 compiler should be present under a path similar to:

```text
C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Tools\MSVC\<version>\bin\HostARM64\x86\cl.exe
```

Then, install MSYS2 at:

```text
C:\msys32
```

(Don't install it to `C:\msys64`.) Install the `binutils`, `bison`, and `flex` MSYS2 packages. The following tools must then exist:

```text
C:\msys32\usr\bin\as.exe
C:\msys32\usr\bin\objcopy.exe
C:\msys32\usr\bin\bison.exe
C:\msys32\usr\bin\flex.exe
```

For example, after installing MSYS2:

```powershell
C:\msys32\usr\bin\pacman.exe -S --needed binutils bison flex
```

Confirm that GNU assembler supports 32-bit x86 output:

```powershell
C:\msys32\usr\bin\as.exe --32 --version
```

## Visual Studio build

Clone the `ntvdm64.dll` project alongside the winevdm repository:

```powershell
cd ~\src
git clone https://github.com/otya128/ntvdm64.dll.git ntvdm64
```

Open `otvdm.sln` in Visual Studio 2022 and select:

```text
Configuration: Release
Platform: Win32
```

Do not change the platform to ARM64. The host is ARM64, but the desired winevdm binaries are x86.

Retarget the solution to the installed Visual Studio 2022 toolset and Windows SDK when prompted. `PropertySheet.props` already points to the required tools under `C:\msys32\usr\bin`.

The optional `whpxvm` project uses x64 Windows Hypervisor Platform interfaces and is not used for this Windows ARM64 build. Unload `whpxvm` in Solution Explorer before building. The normal `vm86.dll` CPU-emulation backend remains enabled.

Build the solution. The output is written to:

```text
Release\
```

The equivalent MSBuild properties for Visual Studio 2022 are:

```text
Configuration=Release
Platform=Win32
PlatformToolset=v143
WindowsTargetPlatformVersion=<installed SDK version>
```

Build the two `ntvdm64.dll` configurations needed by the ARM64 package from a Visual Studio Developer PowerShell:

```powershell
msbuild ..\ntvdm64\ntvdm64.dll.sln /m /t:Rebuild `
  /p:Configuration=Release /p:Platform=ARM64EC

msbuild ..\ntvdm64\ntvdm64.dll.sln /m /t:Rebuild `
  /p:Configuration=Release /p:Platform=x86
```

These builds produce the ARM64X DLL used by native ARM64 processes and the x86 DLL used by emulated x86 processes. The special CHPE project configuration is not required.

## Packaging

Run the ARM64 packaging wrapper. It first creates the normal winevdm package and then adds the two architecture-specific dispatcher DLLs:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\package-arm64.ps1 `
  -root .\ `
  -src .\Release `
  -dst .\otvdm-arm64-host `
  -objcopy C:\msys32\usr\bin\objcopy.exe `
  -as C:\msys32\usr\bin\as.exe `
  -ntvdm64 ..\ntvdm64
```

The package should contain `otvdm.exe`, `otvdmw.exe`, `dll\vm86.dll`, `ntvdm64-arm64.dll`, `ntvdm64-x86.dll`, `install.inf`, `installw.inf`, and the generated Win16 modules. `whpxvm.dll` is optional and is not expected in this package.

Use a PE inspection tool such as `dumpbin /headers` to confirm that `otvdm.exe`, `otvdmw.exe`, and `dll\vm86.dll` report:

```text
14C machine (x86)
PE32
```

## Running and installing

Before installation, launch `otvdmw.exe` directly to confirm that Windows x86-on-ARM emulation can start it.

Run `install-arm64.bat` and approve the administrator prompt. It installs the no-console launcher, `otvdmw.exe`, by default:

```powershell
.\install-arm64.bat
```

To install the console launcher, run:

```powershell
.\install-arm64.bat console
```

The installer copies `ntvdm64-arm64.dll` to `%SystemRoot%\System32\ntvdm64.dll` and `ntvdm64-x86.dll` to `%SystemRoot%\SysWOW64\ntvdm64.dll`. These DLLs allow native and emulated process-creation paths to consume the `NtVdm64` registry mapping.

Do not use the INF right-click installer for the ARM64 package. Current Windows subjects architecture-decorated `DefaultInstall` packages to primitive-driver validation, which this legacy registration INF is not designed to satisfy. The dedicated batch installer follows the installation model used by the upstream `ntvdm64.dll` project.

The installer writes the `NtVdm64\0OTVDM` configuration to both the native and 32-bit registry views. They can be inspected with:

```powershell
reg.exe query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\NtVdm64\0OTVDM" /s
reg.exe query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\NtVdm64\0OTVDM" /reg:32 /s
```

Test both of the following with a known Win16 application:

1. Pass the application to `otvdmw.exe` explicitly.
2. Launch the Win16 application directly after installing the INF.

## Uninstalling and reinstalling

Import `uninstall.reg` as an administrator to remove the registration. Verify that `NtVdm64\0OTVDM` is absent from both registry views, then run `install-arm64.bat` again. Repeating the install, uninstall, and reinstall sequence is a useful check that the registration is not dependent on stale state.

`uninstall.reg` leaves the shared `ntvdm64.dll` dispatcher files installed. They may be used by another winevdm installation, and loaded system DLLs cannot always be removed safely without a restart.

Windows Update can reset the `NtVdm64` registry configuration. If direct Win16 execution stops working after an update, install the desired INF again.

## Architecture summary

Keep these architectures distinct while diagnosing build or runtime issues:

```text
Build host:          ARM64
winevdm target:      Win32/x86
dispatcher targets:  ARM64EC and Win32/x86
Win16 guest target:  16-bit x86
```
