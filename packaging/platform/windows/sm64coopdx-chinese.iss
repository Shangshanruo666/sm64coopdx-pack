#ifndef MyAppVersion
  #define MyAppVersion "0.0.0"
#endif

#ifndef MySourceDir
  #error 必须用 /DMySourceDir=<成品目录> 指定要打包的 dist
#endif

#ifndef MyOutputDir
  #define MyOutputDir "."
#endif

#define MyAppName "超级马力欧64CoopDX"
#define MyAppShortName "SM64CoopDX-Chinese"
#define MyAppPublisher "Shangshanruo666"
#define MyAppExeName "sm64coopdx.exe"

[Setup]
AppId={{8F1C0A32-6B7D-4E22-9C55-3A64C2D1B9F0}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppShortName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\SM64CoopDX-Chinese
DisableProgramGroupPage=yes
PrivilegesRequiredOverridesAllowed=dialog commandline
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir={#MyOutputDir}
OutputBaseFilename=sm64iquedx-{#MyAppVersion}-windows-x86_64-setup
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
UninstallDisplayName={#MyAppName}
UninstallDisplayIcon={app}\{#MyAppExeName}
SetupIconFile=icon.ico
SetupLogging=yes
RestartIfNeededByRun=no

#ifdef MyCnLang
[Languages]
Name: "cn"; MessagesFile: "{#MyCnLang}"
Name: "en"; MessagesFile: "compiler:Default.isl"
#else
[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
#endif

[Tasks]
Name: "desktopicon"; Description: "创建桌面快捷方式"; GroupDescription: "附加任务："

[Files]
Source: "{#MySourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autostartmenu}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; WorkingDir: "{app}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; WorkingDir: "{app}"; Description: "运行 {#MyAppName}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
Type: filesandordirs; Name: "{app}\dynos"
Type: filesandordirs; Name: "{app}\mods"
