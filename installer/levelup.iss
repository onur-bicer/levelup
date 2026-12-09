; LevelUp Windows kurulum sihirbazı (Inno Setup 6)
; Derlemek için önce:  cd levelup_app ; flutter build windows --release
; Sonra:               ISCC installer\levelup.iss
; Çıktı:               installer\Output\LevelUp-Setup-<sürüm>.exe
;
; Copyright 2026 Onur Biçer - Apache-2.0 - https://github.com/onur-bicer/levelup (bkz. NOTICE)

#define AppName "LevelUp"
#define AppVersion "1.0.0"
#define AppPublisher "Onur Biçer"
#define AppURL "https://github.com/onur-bicer/levelup"
#define AppExe "levelup.exe"
#define Src "..\levelup_app\build\windows\x64\runner\Release"

[Setup]
AppId={{6C1E4B9A-3F57-4D2E-9A1B-7E5D0C2F8A41}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher={#AppPublisher}
AppPublisherURL={#AppURL}
AppSupportURL={#AppURL}/issues
AppUpdatesURL={#AppURL}/releases
; Varsayılan olarak yönetici izni istemeden kullanıcının kendi klasörüne kurar;
; sihirbazda "tüm kullanıcılar için" seçilirse Program Files'a kurar.
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=no
DisableDirPage=no
DisableReadyPage=no
LicenseFile=..\LICENSE
InfoBeforeFile=install_info_tr.txt
OutputDir=Output
OutputBaseFilename=LevelUp-Setup-{#AppVersion}
SetupIconFile=..\levelup_app\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName}
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
ShowLanguageDialog=yes
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "tr"; MessagesFile: "compiler:Languages\Turkish.isl"; InfoBeforeFile: "install_info_tr.txt"
Name: "en"; MessagesFile: "compiler:Default.isl"; InfoBeforeFile: "install_info_en.txt"

[CustomMessages]
tr.StartWithWindows=Windows açılınca LevelUp'ı başlat
en.StartWithWindows=Start LevelUp when Windows starts
tr.OtherTasks=Diğer seçenekler:
en.OtherTasks=Other options:

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"
Name: "startup"; Description: "{cm:StartWithWindows}"; GroupDescription: "{cm:OtherTasks}"; Flags: unchecked

[Files]
Source: "{#Src}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\NOTICE"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{group}\{cm:UninstallProgram,{#AppName}}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Registry]
; Uygulamanın kendi "Windows ile başlat" ayarıyla aynı kayıt (launch_at_startup, ad: LevelUp).
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "LevelUp"; ValueData: """{app}\{#AppExe}"""; Tasks: startup; Flags: uninsdeletevalue

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
; Kişisel veriler (%APPDATA%\com.levelup) bilerek SİLİNMEZ: yeniden kurunca kayıtlar yerinde olur.
Type: filesandordirs; Name: "{app}"

[Code]
// Kaldırırken "Windows ile başlat" kaydı uygulama tarafından eklendiyse onu da temizle.
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usPostUninstall then
    RegDeleteValue(HKEY_CURRENT_USER, 'Software\Microsoft\Windows\CurrentVersion\Run', 'LevelUp');
end;
