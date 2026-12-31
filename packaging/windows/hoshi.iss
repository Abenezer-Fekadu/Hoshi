; The installer for Windows, made with Inno Setup from tools/build_windows.ps1.
; It installs for one person, so Windows asks for no administrator.
#ifndef Version
  #error Pass the version with /DVersion=1.2.3
#endif
#define Root "..\.."

[Setup]
AppId={{6C0E1B0A-6E3B-4B57-9E0B-6A6B3C6F5D21}
AppName=Hoshi
AppVersion={#Version}
AppVerName=Hoshi {#Version}
AppPublisher=Abenezer Fekadu
AppPublisherURL=https://github.com/Abenezer-Fekadu/Hoshi
VersionInfoVersion={#Version}
DefaultDirName={autopf}\Hoshi
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
OutputDir={#Root}\dist
OutputBaseFilename=hoshi-{#Version}-windows-setup
SetupIconFile={#Root}\apps\hoshi\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\hoshi.exe
UninstallDisplayName=Hoshi
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes

[Tasks]
Name: desktopicon; Description: "{cm:CreateDesktopIcon}"; Flags: unchecked

[InstallDelete]
; What an earlier version left would otherwise stay.
Type: filesandordirs; Name: "{app}\data"

[Files]
Source: "{#Root}\build\windows-package\Hoshi\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs

[Icons]
Name: "{autoprograms}\Hoshi"; Filename: "{app}\hoshi.exe"
Name: "{autodesktop}\Hoshi"; Filename: "{app}\hoshi.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\hoshi.exe"; Description: "{cm:LaunchProgram,Hoshi}"; Flags: nowait postinstall skipifsilent
