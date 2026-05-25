#define AppName "Duck Player"
#ifndef AppVersion
#define AppVersion "0.1.0"
#endif
#define AppPublisher "Duck Player contributors"
#define AppExeName "duck-player.exe"
#define SourceDir "..\dist\duck-player"
#define InstallerOutputDir "..\dist\installer"

[Setup]
AppId={{C337FADA-D792-461C-AD75-5DF2A8849B25}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher={#AppPublisher}
DefaultDirName={localappdata}\Programs\Duck Player
DefaultGroupName={#AppName}
AllowNoIcons=yes
LicenseFile={#SourceDir}\LICENSE.md
OutputDir={#InstallerOutputDir}
OutputBaseFilename=DuckPlayer-{#AppVersion}-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
UninstallDisplayIcon={app}\{#AppExeName}
CloseApplications=yes
ChangesAssociations=yes
SetupLogging=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Additional shortcuts:"; Flags: unchecked
Name: "fileassoc"; Description: "Register Duck Player as an Open With target for media files"; GroupDescription: "Windows integration:"; Flags: unchecked

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Duck Player"; Filename: "{app}\{#AppExeName}"
Name: "{autodesktop}\Duck Player"; Filename: "{app}\{#AppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExeName}"; Description: "Launch Duck Player"; Flags: nowait postinstall skipifsilent

[Registry]
Root: HKCU; Subkey: "Software\Classes\DuckPlayer.Media"; ValueType: string; ValueName: ""; ValueData: "Duck Player media"; Flags: uninsdeletekey; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\DuckPlayer.Media\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\{#AppExeName},0"; Flags: uninsdeletekey; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\DuckPlayer.Media\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExeName}"" ""%1"""; Flags: uninsdeletekey; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\Applications\{#AppExeName}"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "Duck Player"; Flags: uninsdeletekey; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\Applications\{#AppExeName}\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExeName}"" ""%1"""; Flags: uninsdeletekey; Tasks: fileassoc

Root: HKCU; Subkey: "Software\Classes\.mp4\OpenWithProgids"; ValueType: binary; ValueName: "DuckPlayer.Media"; Flags: uninsdeletevalue; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\.mkv\OpenWithProgids"; ValueType: binary; ValueName: "DuckPlayer.Media"; Flags: uninsdeletevalue; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\.mov\OpenWithProgids"; ValueType: binary; ValueName: "DuckPlayer.Media"; Flags: uninsdeletevalue; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\.avi\OpenWithProgids"; ValueType: binary; ValueName: "DuckPlayer.Media"; Flags: uninsdeletevalue; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\.webm\OpenWithProgids"; ValueType: binary; ValueName: "DuckPlayer.Media"; Flags: uninsdeletevalue; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\.mp3\OpenWithProgids"; ValueType: binary; ValueName: "DuckPlayer.Media"; Flags: uninsdeletevalue; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\.flac\OpenWithProgids"; ValueType: binary; ValueName: "DuckPlayer.Media"; Flags: uninsdeletevalue; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\.wav\OpenWithProgids"; ValueType: binary; ValueName: "DuckPlayer.Media"; Flags: uninsdeletevalue; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\.aac\OpenWithProgids"; ValueType: binary; ValueName: "DuckPlayer.Media"; Flags: uninsdeletevalue; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\.ogg\OpenWithProgids"; ValueType: binary; ValueName: "DuckPlayer.Media"; Flags: uninsdeletevalue; Tasks: fileassoc

Root: HKCU; Subkey: "Software\Classes\.mp4\OpenWithList\{#AppExeName}"; Flags: uninsdeletekeyifempty; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\.mkv\OpenWithList\{#AppExeName}"; Flags: uninsdeletekeyifempty; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\.mov\OpenWithList\{#AppExeName}"; Flags: uninsdeletekeyifempty; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\.avi\OpenWithList\{#AppExeName}"; Flags: uninsdeletekeyifempty; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\.webm\OpenWithList\{#AppExeName}"; Flags: uninsdeletekeyifempty; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\.mp3\OpenWithList\{#AppExeName}"; Flags: uninsdeletekeyifempty; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\.flac\OpenWithList\{#AppExeName}"; Flags: uninsdeletekeyifempty; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\.wav\OpenWithList\{#AppExeName}"; Flags: uninsdeletekeyifempty; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\.aac\OpenWithList\{#AppExeName}"; Flags: uninsdeletekeyifempty; Tasks: fileassoc
Root: HKCU; Subkey: "Software\Classes\.ogg\OpenWithList\{#AppExeName}"; Flags: uninsdeletekeyifempty; Tasks: fileassoc
