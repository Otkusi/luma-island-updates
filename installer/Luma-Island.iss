; Compile with Inno Setup 6 and the original Windows x64 release contents.
#ifndef PayloadDir
  #define PayloadDir "payload"
#endif
#ifndef BrandIcon
  #define BrandIcon "app.ico"
#endif
#ifndef BuildOutput
  #define BuildOutput "output"
#endif
#define Product "Luma Island"
#define Version "1.8.1"
#define Launcher "Luma Island.exe"

[Setup]
AppId={{4F636D6D-0D2C-47D9-86FC-3C2914CCB8AB}
AppName={#Product}
AppVersion={#Version}
AppPublisher={#Product}
AppPublisherURL=https://github.com/Otkusi/luma-island-updates
AppUpdatesURL=https://github.com/Otkusi/luma-island-updates/releases
DefaultDirName={localappdata}\Programs\Luma Island
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.19041
DisableDirPage=yes
DisableProgramGroupPage=yes
ShowLanguageDialog=no
WizardStyle=modern
SetupIconFile={#BrandIcon}
UninstallDisplayIcon={app}\{#Launcher}
OutputDir={#BuildOutput}
OutputBaseFilename=Luma-Island-Setup-{#Version}-x64
VersionInfoVersion={#Version}.0
VersionInfoProductName={#Product}
VersionInfoDescription=Установка Luma Island для Windows
Compression=lzma2/fast
SolidCompression=yes
CloseApplications=yes
CloseApplicationsFilter=*.exe,*.dll,*.asar
RestartApplications=no
SetupLogging=yes
SetupMutex=LumaIslandInstall-4F636D6D

[Languages]
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"

[Files]
Source: "{#PayloadDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{userdesktop}\{#Product}"; Filename: "{app}\{#Launcher}"; WorkingDir: "{app}"; AppUserModelID: "app.luma.island"
Name: "{userprograms}\{#Product}"; Filename: "{app}\{#Launcher}"; WorkingDir: "{app}"; AppUserModelID: "app.luma.island"

[Run]
Filename: "{app}\{#Launcher}"; WorkingDir: "{app}"; Description: "Запустить Luma Island"; Flags: nowait postinstall skipifsilent

[Code]
// Electron registers its executable when the user turns on launch at login.
// A portable copy can own the same entry. Only remove our exact launcher.
procedure CurUninstallStepChanged(Step: TUninstallStep);
var
  Command, Launcher: String;
begin
  if Step = usPostUninstall then begin
    Launcher := ExpandConstant('{app}\{#Launcher}');
    if RegQueryStringValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Run',
      'app.luma.island', Command) then begin
      if CompareText(RemoveQuotes(Trim(Command)), Launcher) = 0 then
        RegDeleteValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Run', 'app.luma.island');
    end;
  end;
end;
