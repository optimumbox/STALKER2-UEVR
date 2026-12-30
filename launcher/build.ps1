# Makes the release: one launcher with everything inside, and the same files as a zip for those who install by hand.
# build.ps1 -Backend <folder with UEVRBackend.dll, LuaVR.dll, openxr_loader.dll, openvr_api.dll, dxcompiler.dll> -Version 3.4-quadviews.2 -Out <folder>
param([Parameter(Mandatory)][string]$Backend,[Parameter(Mandatory)][string]$Version,[Parameter(Mandatory)][string]$Out)
$ErrorActionPreference='Stop'; $here=$PSScriptRoot; $repo=Split-Path $here
$Out=(New-Item -ItemType Directory -Force $Out).FullName; $stage=Join-Path $Out 'stage'
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force -Confirm:$false }
New-Item -ItemType Directory -Force "$stage\uevr","$stage\profile" | Out-Null
# The mod makes its two-view shaders with dxcompiler.dll (Windows SDK 10.0.26100, bin\...\x64). The one of the 2020 SDK crashes on this game's shaders.
$dxc=(Get-Item (Join-Path $Backend 'dxcompiler.dll')).VersionInfo
if ([version]('{0}.{1}.{2}' -f $dxc.FileMajorPart,$dxc.FileMinorPart,$dxc.FileBuildPart) -lt [version]'1.8.2502' -or $dxc.FileMajorPart -ge 10) { throw "dxcompiler.dll $($dxc.FileVersion) is too old" }
foreach ($f in 'UEVRBackend.dll','LuaVR.dll','openxr_loader.dll','openvr_api.dll','dxcompiler.dll') { Copy-Item (Join-Path $Backend $f) "$stage\uevr" }
# Only what git knows of: nothing a player or a test left in the folder gets out.
git -C $repo ls-files -- artifact | ForEach-Object { $to=Join-Path "$stage\profile" $_.Substring(9); New-Item -ItemType Directory -Force (Split-Path $to) | Out-Null; Copy-Item (Join-Path $repo $_) $to }
[IO.File]::WriteAllText("$stage\version.txt",$Version); Copy-Item "$here\README.txt" "$stage\README.txt"
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip="$Out\payload.zip"; Remove-Item $zip -ErrorAction Ignore
$pack="$Out\pack"; if (Test-Path $pack) { Remove-Item $pack -Recurse -Force -Confirm:$false }; New-Item -ItemType Directory $pack | Out-Null
Move-Item "$stage\uevr","$stage\profile" $pack; [IO.Compression.ZipFile]::CreateFromDirectory($pack,$zip)
$exe="$Out\Stalker2VR_QuadViews_Launcher.exe"
& "$env:windir\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /platform:x64 /optimize "/out:$exe" "/resource:$zip,payload.zip" "/resource:$stage\version.txt,version.txt" /r:System.IO.Compression.dll /r:System.IO.Compression.FileSystem.dll /r:System.Windows.Forms.dll /r:System.Drawing.dll "$here\Launcher.cs"
if ($LASTEXITCODE -ne 0) { throw 'the launcher could not be built' }
Copy-Item "$here\README.txt" $pack
$manual="$Out\Stalker2VR_QuadViews_Manual_Install.zip"; Remove-Item $manual -ErrorAction Ignore; [IO.Compression.ZipFile]::CreateFromDirectory($pack,$manual)
Remove-Item $stage,$pack,$zip -Recurse -Force -Confirm:$false
Get-Item $exe,$manual | ForEach-Object { '{0}  {1:N1} MB  {2}' -f $_.Name,($_.Length/1MB),(Get-FileHash $_).Hash }
