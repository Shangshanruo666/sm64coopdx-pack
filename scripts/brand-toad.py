#!/usr/bin/env python3
"""把 Toad114514/sm64iquedx 的 platform 打包脚本按本项目配置改名。

用法: python3 scripts/brand-toad.py <toad-module-dir> <build-config.json> [<源码树根>]

改动只发生在每次 CI 临时克隆的模块副本上，不会回写上游仓库。
配置读取 config/build-config.json 的 toad.branding：
  appName        应用显示名（AppName / Name / Bundle Display Name）
  shortName      简称（AppShortName / .app 名）
  alias          别名/包名（sm64coopdx-iquedx 的替代：包名、/opt 目录、desktop/icon 文件名）
  publisher      发布者（Windows 安装向导）
  bundleId       macOS CFBundleIdentifier
  innoAppId      Inno Setup AppId（纯 GUID，不带花括号）
  defaultDirName Inno Setup 默认安装目录
"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

if len(sys.argv) < 3:
    sys.exit("用法: brand-toad.py <toad-module-dir> <build-config.json> [<源码树根>]")

module = Path(sys.argv[1]).resolve()
cfg_path = Path(sys.argv[2])
tree_root = Path(sys.argv[3]).resolve() if len(sys.argv) >= 4 else None

cfg = json.loads(cfg_path.read_text(encoding="utf-8"))
velopack = cfg.get("velopack", {})
toad = cfg.get("toad", {})
brand = toad.get("branding", {})

app_name = brand.get("appName") or velopack.get("packTitle") or "SM64CoopDX"
short_name = brand.get("shortName") or velopack.get("packId") or "SM64CoopDX-Chinese"
alias = brand.get("alias") or "sm64coopdx-chinese"
publisher = brand.get("publisher") or velopack.get("packAuthors") or "Shangshanruo666"
bundle_id = brand.get("bundleId") or "com.example.sm64coopdx"
inno_app_id = (brand.get("innoAppId") or "8F1C0A32-6B7D-4E22-9C55-3A64C2D1B9F0").strip("{}")
default_dir_name = brand.get("defaultDirName") or "{autopf}\\" + short_name

# .app 目录名要能安全出现在未加引号的 shell 赋值里：去掉空格与路径分隔符
bundle_name = short_name.replace(" ", "").replace("/", "-").replace(":", "-")

platform_dir = module / "platform"
if not platform_dir.is_dir():
    sys.exit(f"不是 sm64iquedx 模块目录（缺 platform/）: {module}")

# 顺序很重要：长字符串在前，避免被短字符串先吃掉
replacements = [
    ("io.github.toad114514.sm64coopdx-iquedx", bundle_id),
    ("Super Mario 64 Coop Deluxe（神游汉化版）", app_name),
    ("Super Mario 64 Co-op Deluxe with iQue Chinese text support", app_name),
    ("Super Mario 64 Co-op Deluxe (iQue)", app_name),
    ("Super Mario 64 Co-op Deluxe", app_name),
    ("SM64 Coop Deluxe (iQue)", app_name),
    ("SM64 Coop Deluxe", short_name),
    ("SM64CoopDeluxe", bundle_name),
    ("超级马力欧64 联机豪华版（神游汉化）", app_name),
    ("带神游（iQue）简体中文文本包的 Super Mario 64 联机豪华版", app_name),
    ("带神游（iQue）简体中文文本包的 Super Mario 64 Co-op Deluxe", app_name),
    ("带神游（iQue）简体中文文本包的超级马力欧 64 联机豪华版", app_name),
    ("sm64coopdx-iquedx", alias),
]

for path in platform_dir.rglob("*"):
    if not path.is_file():
        continue
    if path.suffix.lower() in {".png", ".ico", ".icns", ".isl"}:
        continue
    try:
        text = path.read_text(encoding="utf-8")
    except UnicodeDecodeError:
        continue
    new = text
    for old, repl in replacements:
        new = new.replace(old, repl)
    if new != text:
        path.write_text(new, encoding="utf-8", newline="")

# 文件名里带 sm64coopdx-iquedx 的也一起改名（内容已引用新名字）
for path in sorted(platform_dir.rglob("*sm64coopdx-iquedx*"), key=lambda p: len(p.parts), reverse=True):
    new_path = path.with_name(path.name.replace("sm64coopdx-iquedx", alias))
    path.rename(new_path)

# Windows 安装向导：用本项目风格的 iss 覆盖模块里的模板（保留 mkexe.sh 的 /D 参数接口）
windows_dir = platform_dir / "windows"
iss_path = windows_dir / f"{alias}.iss"
if not iss_path.exists():
    candidates = list(windows_dir.glob("*.iss"))
    if candidates:
        iss_path = candidates[0]

icon_define = ""
if tree_root is not None:
    icon_src = tree_root / "res" / "icon.ico"
    if icon_src.is_file():
        shutil.copy2(icon_src, windows_dir / "icon.ico")
        icon_define = "SetupIconFile=icon.ico\n"

iss_template = '''#ifndef MyAppVersion
  #define MyAppVersion "0.0.0"
#endif

#ifndef MySourceDir
  #error 必须用 /DMySourceDir=<成品目录> 指定要打包的 dist
#endif

#ifndef MyOutputDir
  #define MyOutputDir "."
#endif

#define MyAppName "@@APP_NAME@@"
#define MyAppShortName "@@SHORT_NAME@@"
#define MyAppPublisher "@@PUBLISHER@@"
#define MyAppExeName "sm64coopdx.exe"

[Setup]
AppId={{@@INNO_APP_ID@@}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppShortName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName=@@DEFAULT_DIR_NAME@@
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
UninstallDisplayIcon={app}\\{#MyAppExeName}
@@ICON_DEFINE@@SetupLogging=yes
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
Source: "{#MySourceDir}\\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autostartmenu}\\{#MyAppName}"; Filename: "{app}\\{#MyAppExeName}"; WorkingDir: "{app}"
Name: "{autodesktop}\\{#MyAppName}"; Filename: "{app}\\{#MyAppExeName}"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\\{#MyAppExeName}"; WorkingDir: "{app}"; Description: "运行 {#MyAppName}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
Type: filesandordirs; Name: "{app}\\dynos"
Type: filesandordirs; Name: "{app}\\mods"
'''

iss_text = (
    iss_template.replace("@@APP_NAME@@", app_name)
    .replace("@@SHORT_NAME@@", short_name)
    .replace("@@PUBLISHER@@", publisher)
    .replace("@@INNO_APP_ID@@", inno_app_id)
    .replace("@@DEFAULT_DIR_NAME@@", default_dir_name)
    .replace("@@ICON_DEFINE@@", icon_define)
)
# 中文定义里若出现引号会破坏 iss 字符串，这里简单拒绝
if '"' in app_name or '"' in short_name or '"' in publisher:
    sys.exit("branding 名称里不能包含双引号")

# UTF-8 BOM：兼容 Inno Setup 6.3 之前的解析规则（mkexe.sh 也会检查）
iss_path.write_text("\ufeff" + iss_text, encoding="utf-8", newline="\r\n")

print(
    f"brand-toad: appName={app_name!r} shortName={short_name!r} alias={alias!r} "
    f"bundleId={bundle_id!r} iss={iss_path.name}"
)
