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

[Code]
var
  RemoveModuleConfigs: Boolean;
  RemoveUserData: Boolean;

function InitializeUninstall(): Boolean;
begin
  Result := True;
  RemoveModuleConfigs := False;
  RemoveUserData := False;

  // 静默卸载不弹窗（/SILENT、/VERYSILENT），两项清理均不执行
  if UninstallSilent then
    Exit;

  if MsgBox(
    '是否同时删除模块配置文件？' + #13#10 + #13#10 +
    '将在游戏安装目录中删除以下运行时生成的文件：' + #13#10 +
    '  · djui_modern.cfg：djui_modern 界面模块的显示、字体与布局选项。' + #13#10 +
    '  · sm64iquedx.cfg：sm64iquedx 中文文本与文本索引模块的选项。' + #13#10 + #13#10 +
    '选「是」：卸载时一并删除，之后重装或重新运行模块会恢复默认设置。' + #13#10 +
    '选「否」：保留这两个配置文件（只影响当前安装目录，卸载后目录中可能残留）。' + #13#10 + #13#10 +
    '是否删除这两个配置文件？',
    mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
    RemoveModuleConfigs := True;

  if MsgBox(
    '是否删除游戏数据文件夹？' + #13#10 + #13#10 +
    '将删除当前 Windows 用户的 %APPDATA%\sm64coopdx 整个文件夹。' + #13#10 +
    '该文件夹由游戏运行时生成，通常包含：' + #13#10 +
    '  · 游戏配置文件与全局选项（如 sm64coopdx.cfg 等）；' + #13#10 +
    '  · 数据与资源文件、模组/缓存相关数据；' + #13#10 +
    '  · 所有存档槽的存档数据；' + #13#10 +
    '  · 导入的 ROM 及相关数据。' + #13#10 + #13#10 +
    '注意：它是当前用户在本机的公共数据目录，电脑上所有 sm64coopdx 实例都会共用。' + #13#10 +
    '选「是」：上述配置、存档、ROM 与数据会被永久删除，且所有实例都受影响。' + #13#10 +
    '选「否」：保留该文件夹及其中的全部内容。' + #13#10 + #13#10 +
    '是否删除 %APPDATA%\sm64coopdx？',
    mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
    RemoveUserData := True;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then
  begin
    if RemoveModuleConfigs then
    begin
      DeleteFile(ExpandConstant('{app}\djui_modern.cfg'));
      DeleteFile(ExpandConstant('{app}\sm64iquedx.cfg'));
    end;
  end;

  if CurUninstallStep = usPostUninstall then
  begin
    if RemoveUserData then
      DelTree(ExpandConstant('{userappdata}\sm64coopdx'), True, True, True);
  end;
end;
