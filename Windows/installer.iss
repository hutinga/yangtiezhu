[Setup]
AppId=Yangtiezhu.DesktopCat
AppName=杨铁柱
AppVersion=0.2.0
AppPublisher=yangtiezhu contributors
DefaultDirName={localappdata}\Programs\Yangtiezhu
DefaultGroupName=杨铁柱
PrivilegesRequired=lowest
MinVersion=10.0
OutputDir=..\build
OutputBaseFilename=yangtiezhu-windows-setup
SetupIconFile=cat.ico
UninstallDisplayIcon={app}\yangtiezhu.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
DisableProgramGroupPage=yes
DisableDirPage=yes
AppMutex=Local\Yangtiezhu.DesktopCat
[Files]
Source: "..\build\yangtiezhu-windows\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
[Icons]
Name: "{userprograms}\杨铁柱"; Filename: "{app}\yangtiezhu.exe"
[Run]
Filename: "{app}\yangtiezhu.exe"; Description: "打开杨铁柱"; Flags: postinstall nowait skipifsilent
[Messages]
SetupWindowTitle=安装杨铁柱
ButtonNext=下一步(&N)
ButtonInstall=安装(&I)
ButtonCancel=取消
ButtonFinish=完成
ReadyLabel1=准备安装杨铁柱
FinishedHeadingLabel=杨铁柱已安装
[Code]
function InitializeSetup(): Boolean;
var
  ReleaseValue: Cardinal;
begin
  Result := RegQueryDWordValue(HKLM32, 'SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full', 'Release', ReleaseValue) and (ReleaseValue >= 528040);
  if not Result then
    MsgBox('需要 .NET Framework 4.8 或更新版本。请先通过 Windows 更新或 Microsoft 官方安装程序更新，随后重新运行安装包。', mbInformation, MB_OK);
end;
