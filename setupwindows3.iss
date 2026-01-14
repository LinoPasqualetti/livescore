[Setup]
AppName=livescore
AppVersion=1.0
DefaultDirName={pf}\livescore
DefaultGroupName=livescore
OutputDir=userdocs:Inno Setup Output

[Files]
Source: "C:\livescore\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs

[Icons]
Name: "{group}\livescore"; Filename: "{app}\livescore.exe"