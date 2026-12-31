# Builds Hoshi for Windows in dist: an installer, and a folder to unpack that
# needs no installing. Needs Flutter, Visual Studio with "Desktop development
# with C++", and Inno Setup 6. ANILIST_CLIENT_ID and MAL_CLIENT_ID are optional,
# as in build_apk.sh.
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')
$found = Select-String -Path apps/hoshi/pubspec.yaml -Pattern '^version: (\d+\.\d+\.\d+)$'
if (-not $found) { throw 'The version in pubspec.yaml must look like 1.2.3' }
$version = $found.Matches[0].Groups[1].Value

Push-Location apps/hoshi
flutter build windows --release "--dart-define=ANILIST_CLIENT_ID=$env:ANILIST_CLIENT_ID" "--dart-define=MAL_CLIENT_ID=$env:MAL_CLIENT_ID"
if ($LASTEXITCODE) { throw 'Flutter could not build it' }
Pop-Location

$work = 'build/windows-package'
Remove-Item -Recurse -Force $work -ErrorAction Ignore
New-Item -ItemType Directory -Force $work, dist | Out-Null
Copy-Item -Recurse apps/hoshi/build/windows/x64/runner/Release "$work/Hoshi"

# The C++ runtime, which not every computer has.
$studio = & "${env:ProgramFiles(x86)}/Microsoft Visual Studio/Installer/vswhere.exe" -latest -products * -property installationPath
$runtime = Get-ChildItem "$studio/VC/Redist/MSVC/*/x64/Microsoft.VC*.CRT" -Directory | Sort-Object FullName | Select-Object -Last 1
if (-not $runtime) { throw 'The C++ runtime of Visual Studio was not found' }
foreach ($name in 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') { Copy-Item (Join-Path $runtime $name) "$work/Hoshi" }

Compress-Archive -Path "$work/Hoshi" -DestinationPath "dist/hoshi-$version-windows-portable.zip" -Force
$inno = "${env:ProgramFiles(x86)}/Inno Setup 6/ISCC.exe"
& $inno /Qp "/DVersion=$version" packaging/windows/hoshi.iss
if ($LASTEXITCODE) { throw 'The installer could not be made' }
Get-ChildItem dist | Format-Table Name, Length
