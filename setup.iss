; ============================================================
; CCX Proxy Gateway + Codex Mode Switcher - Inno Setup Script
; ============================================================

[Setup]
AppId={{CCX_PROXY_GATEWAY_2026}}
AppName=CCX Proxy Gateway
AppVersion=2.7.27
AppPublisher=CCX
AppPublisherURL=http://localhost:3000
DefaultDirName=C:\ccx
DefaultGroupName=CCX Proxy Gateway
AllowNoIcons=yes
OutputDir=.
OutputBaseFilename=CCX-Setup
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
WizardSizePercent=120,120
MinVersion=10.0
PrivilegesRequired=admin
ArchitecturesInstallIn64BitMode=x64compatible
UninstallDisplayName=CCX Proxy Gateway

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Types]
Name: "full"; Description: "完整安装 (推荐)"
Name: "compact"; Description: "仅 CCX 代理"
Name: "custom"; Description: "自定义安装"; Flags: iscustom

[Components]
Name: "ccx"; Description: "CCX 代理服务器 (核心)"; Types: full compact custom; Flags: fixed
Name: "codex"; Description: "Codex 模式切换配置"; Types: full custom
Name: "git"; Description: "Git for Windows (如未安装则自动下载)"; Types: full custom
Name: "nodejs"; Description: "Node.js LTS (如未安装则自动下载)"; Types: full custom
Name: "tasks"; Description: "计划任务 (开机自启 + 健康检查)"; Types: full custom
Name: "bashalias"; Description: "Git Bash toggle-codex 别名"; Types: full custom
Name: "shortcuts"; Description: "桌面快捷方式"; Types: full custom

[Files]
; CCX binary (30MB, core component)
Source: "payload\ccx\ccx-windows-amd64.exe"; DestDir: "{app}"; Components: ccx; Flags: ignoreversion
Source: "payload\ccx\cc-switch.exe"; DestDir: "{app}"; Components: ccx; Flags: ignoreversion

; CCX config templates (will be processed in [Code] to replace placeholders)
Source: "payload\ccx\.env"; DestDir: "{app}"; Components: ccx; Flags: ignoreversion
Source: "payload\ccx\.config\config.json"; DestDir: "{app}\.config"; Components: ccx; Flags: ignoreversion

; CCX startup scripts
Source: "payload\ccx\start-ccx-daemon.bat"; DestDir: "{app}"; Components: ccx; Flags: ignoreversion
Source: "payload\ccx\start-ccx-silent.vbs"; DestDir: "{app}"; Components: ccx; Flags: ignoreversion
Source: "payload\ccx\start-ccx-hidden.vbs"; DestDir: "{app}"; Components: ccx; Flags: ignoreversion
Source: "payload\ccx\start-ccx.bat"; DestDir: "{app}"; Components: ccx; Flags: ignoreversion
Source: "payload\ccx\启动CCX.bat"; DestDir: "{app}"; Components: ccx; Flags: ignoreversion

; Codex config templates
Source: "payload\codex\config.gpt.toml"; DestDir: "{code:GetCodexConfigDir}"; Components: codex; Flags: ignoreversion
Source: "payload\codex\config.ccx.toml"; DestDir: "{code:GetCodexConfigDir}"; Components: codex; Flags: ignoreversion

; Toggle script
Source: "payload\scripts\toggle-codex.ps1"; DestDir: "{code:GetScriptsDir}"; Components: codex; Flags: ignoreversion

[Icons]
Name: "{group}\启动 CCX"; Filename: "{app}\启动CCX.bat"; WorkingDir: "{app}"; Comment: "启动 CCX 代理网关"
Name: "{group}\CCX 管理界面"; Filename: "http://localhost:3000/"; Comment: "打开 CCX Web 管理界面"
Name: "{group}\卸载 CCX"; Filename: "{uninstallexe}"
Name: "{commondesktop}\CCX 代理网关"; Filename: "{app}\启动CCX.bat"; WorkingDir: "{app}"; Components: shortcuts

[Registry]
; Set CCX_API_KEY user environment variable
Root: HKCU; Subkey: "Environment"; ValueType: string; ValueName: "CCX_API_KEY"; \
    ValueData: "{code:GetProxyAccessKey}"; Flags: preservestringtype; Check: not IsVerySilent

[Run]
; Create scheduled tasks (requires admin)
Filename: "schtasks.exe"; Parameters: "/Create /TN ""CCX-AutoStart"" /XML ""{tmp}\CCX-AutoStart.xml"" /F"; \
    Components: tasks; Flags: runhidden
Filename: "schtasks.exe"; Parameters: "/Create /TN ""CCX-HealthCheck"" /XML ""{tmp}\CCX-HealthCheck.xml"" /F"; \
    Components: tasks; Flags: runhidden
; Refresh environment variables
Filename: "powershell.exe"; Parameters: "-Command ""$env:CCX_API_KEY='{code:GetProxyAccessKey}'"""; \
    Flags: runhidden; Components: ccx
; Optionally start CCX after install
Filename: "{app}\启动CCX.bat"; Description: "立即启动 CCX 代理"; \
    Flags: postinstall nowait skipifsilent unchecked

[UninstallRun]
; Remove scheduled tasks
Filename: "schtasks.exe"; Parameters: "/Delete /TN ""CCX-AutoStart"" /F"; \
    Flags: runhidden; RunOnceId: "DelAutoStart"
Filename: "schtasks.exe"; Parameters: "/Delete /TN ""CCX-HealthCheck"" /F"; \
    Flags: runhidden; RunOnceId: "DelHealthCheck"
; Kill running CCX processes
Filename: "taskkill.exe"; Parameters: "/f /im ccx-windows-amd64.exe"; \
    Flags: runhidden; RunOnceId: "KillCCX"
Filename: "taskkill.exe"; Parameters: "/f /im cc-switch.exe"; \
    Flags: runhidden; RunOnceId: "KillCCSwitch"

[UninstallDelete]
Type: filesandordirs; Name: "{app}\logs"
Type: filesandordirs; Name: "{app}\.config"

[Code]
var
  // Custom wizard pages
  ApiKeyPage: TInputQueryWizardPage;
  // User inputs
  ProxyAccessKey: string;
  DeepseekApiKey: string;
  AnthropicAuthToken: string;
  AnthropicModel: string;

// Forward declarations
function IsGitInstalled: Boolean; forward;
function IsNodeInstalled: Boolean; forward;
function DownloadViaPowerShell(const URL, DestPath: string): Boolean; forward;
procedure InstallGit; forward;
procedure InstallNodeJS; forward;

// ============================================================
// Custom Wizard Page - API Key Configuration
// ============================================================
procedure InitializeWizard;
begin
  // Create API key input page
  ApiKeyPage := CreateInputQueryPage(wpSelectComponents,
    'API 密钥配置',
    '配置 CCX 代理所需的 API 密钥 (可跳过，稍后手动修改配置文件)',
    '如果暂时没有密钥，可以留空直接继续安装，之后编辑 C:\ccx\.env 和 config.json 即可。');

  ApiKeyPage.Add('CCX 代理访问密钥 (PROXY_ACCESS_KEY):', False);
  ApiKeyPage.Add('DeepSeek API Key (sk-...):', False);
  ApiKeyPage.Add('Anthropic Auth Token (sk-...):', False);

  // Set defaults
  ApiKeyPage.Values[0] := '123456';
  ApiKeyPage.Values[1] := '';
  ApiKeyPage.Values[2] := '';
end;

// ============================================================
// Helper: Get user input values
// ============================================================
function GetProxyAccessKey(Param: string): string;
begin
  if ProxyAccessKey <> '' then
    Result := ProxyAccessKey
  else
    Result := '123456';
end;

function GetDeepseekApiKey(Param: string): string;
begin
  Result := DeepseekApiKey;
end;

function GetAnthropicAuthToken(Param: string): string;
begin
  Result := AnthropicAuthToken;
end;

function GetAnthropicModel(Param: string): string;
begin
  Result := 'deepseek-v4-pro[1m]';
end;

function GetCodexConfigDir(Param: string): string;
begin
  Result := ExpandConstant('{%USERPROFILE}\.codex');
end;

function GetScriptsDir(Param: string): string;
begin
  Result := ExpandConstant('{%USERPROFILE}\codex-scripts');
end;

// ============================================================
// Auto-detect Codex installation paths
// ============================================================
function DetectCodexNodeExe: string;
var
  LocalAppData: string;
  CodexBinDir: string;
  FindRec: TFindRec;
begin
  Result := '';
  LocalAppData := GetEnv('LOCALAPPDATA');
  CodexBinDir := LocalAppData + '\OpenAI\Codex\bin\';

  if DirExists(CodexBinDir) then
  begin
    if FindFirst(CodexBinDir + '*', FindRec) then
    begin
      repeat
        if (FindRec.Name <> '.') and (FindRec.Name <> '..') and (FindRec.Attributes and FILE_ATTRIBUTE_DIRECTORY <> 0) then
        begin
          if FileExists(CodexBinDir + FindRec.Name + '\node_repl.exe') then
          begin
            Result := CodexBinDir + FindRec.Name + '\node_repl.exe';
            FindNext(FindRec);
            Exit;
          end;
        end;
      until not FindNext(FindRec);
    end;
  end;

  // Fallback: use placeholder
  if Result = '' then
    Result := ExpandConstant('{%USERPROFILE}\.codex\bin\node_repl.exe');
end;

function DetectCodexNodePath: string;
var
  LocalAppData: string;
  CodexBinDir: string;
  FindRec: TFindRec;
begin
  Result := '';
  LocalAppData := GetEnv('LOCALAPPDATA');
  CodexBinDir := LocalAppData + '\OpenAI\Codex\bin\';

  if DirExists(CodexBinDir) then
  begin
    if FindFirst(CodexBinDir + '*', FindRec) then
    begin
      repeat
        if (FindRec.Name <> '.') and (FindRec.Name <> '..') and (FindRec.Attributes and FILE_ATTRIBUTE_DIRECTORY <> 0) then
        begin
          if FileExists(CodexBinDir + FindRec.Name + '\node.exe') then
          begin
            Result := CodexBinDir + FindRec.Name;
            FindNext(FindRec);
            Exit;
          end;
        end;
      until not FindNext(FindRec);
    end;
  end;

  if Result = '' then
    Result := ExpandConstant('{%USERPROFILE}\.codex\bin');
end;

function DetectCodexCliPath: string;
var
  LocalAppData: string;
  CodexBinDir: string;
  FindRec: TFindRec;
begin
  Result := '';
  LocalAppData := GetEnv('LOCALAPPDATA');
  CodexBinDir := LocalAppData + '\OpenAI\Codex\bin\';

  if DirExists(CodexBinDir) then
  begin
    if FindFirst(CodexBinDir + '*', FindRec) then
    begin
      repeat
        if (FindRec.Name <> '.') and (FindRec.Name <> '..') and (FindRec.Attributes and FILE_ATTRIBUTE_DIRECTORY <> 0) then
        begin
          if FileExists(CodexBinDir + FindRec.Name + '\codex.exe') then
          begin
            Result := CodexBinDir + FindRec.Name + '\codex.exe';
            FindNext(FindRec);
            Exit;
          end;
        end;
      until not FindNext(FindRec);
    end;
  end;

  if Result = '' then
    Result := ExpandConstant('{%USERPROFILE}\.codex\bin\codex.exe');
end;

// ============================================================
// Placeholder replacement in a file
// ============================================================
procedure ReplaceInFile(const FilePath: string; const OldStr, NewStr: string);
var
  AContent: AnsiString;
  UContent: string;
begin
  if not FileExists(FilePath) then Exit;

  if LoadStringFromFile(FilePath, AContent) then
  begin
    UContent := String(AContent);
    StringChangeEx(UContent, OldStr, NewStr, True);
    AContent := AnsiString(UContent);
    SaveStringToFile(FilePath, AContent, False);
  end;
end;

procedure ProcessTemplateFile(const FilePath: string);
var
  UserProfile: string;
  UserProfileLower: string;
  CcxDir: string;
  CodexNodeExe: string;
  CodexNodePath: string;
  CodexCliPath: string;
begin
  if not FileExists(FilePath) then Exit;

  UserProfile := ExpandConstant('{%USERPROFILE}');
  UserProfileLower := LowerCase(UserProfile);
  CcxDir := ExpandConstant('{app}');

  CodexNodeExe := DetectCodexNodeExe;
  CodexNodePath := DetectCodexNodePath;
  CodexCliPath := DetectCodexCliPath;

  // Replace standard path tokens
  ReplaceInFile(FilePath, '{{CCX_DIR}}', CcxDir);
  ReplaceInFile(FilePath, '{{USERPROFILE}}', UserProfile);
  ReplaceInFile(FilePath, '{{USERPROFILE_LOWER}}', UserProfileLower);

  // Replace API key tokens
  ReplaceInFile(FilePath, '{{PROXY_ACCESS_KEY}}', GetProxyAccessKey(''));
  ReplaceInFile(FilePath, '{{DEEPSEEK_API_KEY}}', GetDeepseekApiKey(''));
  ReplaceInFile(FilePath, '{{ANTHROPIC_AUTH_TOKEN}}', GetAnthropicAuthToken(''));
  ReplaceInFile(FilePath, '{{ANTHROPIC_MODEL}}', GetAnthropicModel(''));

  // Replace Codex binary paths
  ReplaceInFile(FilePath, '{{CODEX_BIN_DIR}}', ExtractFileDir(CodexNodeExe));
  ReplaceInFile(FilePath, '{{CODEX_NODE_PATH}}', CodexNodePath);
  ReplaceInFile(FilePath, '{{CODEX_CLI_PATH}}', CodexCliPath);
end;

// ============================================================
// Post-install: process all template files
// ============================================================
procedure ProcessAllTemplates;
begin
  ProcessTemplateFile(ExpandConstant('{app}\.env'));
  ProcessTemplateFile(ExpandConstant('{app}\.config\config.json'));
  ProcessTemplateFile(ExpandConstant('{app}\start-ccx-daemon.bat'));
  ProcessTemplateFile(ExpandConstant('{app}\start-ccx-silent.vbs'));
  ProcessTemplateFile(ExpandConstant('{app}\start-ccx-hidden.vbs'));
  ProcessTemplateFile(ExpandConstant('{app}\启动CCX.bat'));
  ProcessTemplateFile(ExpandConstant('{code:GetCodexConfigDir}\config.gpt.toml'));
  ProcessTemplateFile(ExpandConstant('{code:GetCodexConfigDir}\config.ccx.toml'));
  ProcessTemplateFile(ExpandConstant('{code:GetScriptsDir}\toggle-codex.ps1'));
end;

// ============================================================
// Generate scheduled task XML files
// ============================================================
procedure CreateScheduledTaskXMLs;
var
  AutoStartXML: string;
  HealthCheckXML: string;
  UserName: string;
  CcxDir: string;
begin
  CcxDir := ExpandConstant('{app}');
  UserName := GetUserNameString;

  AutoStartXML := '<?xml version="1.0" encoding="UTF-16"?>' + #13#10 +
    '<Task version="1.4" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">' + #13#10 +
    '  <RegistrationInfo>' + #13#10 +
    '    <Description>Auto-start CCX proxy gateway on system boot</Description>' + #13#10 +
    '  </RegistrationInfo>' + #13#10 +
    '  <Triggers>' + #13#10 +
    '    <BootTrigger />' + #13#10 +
    '  </Triggers>' + #13#10 +
    '  <Principals>' + #13#10 +
    '    <Principal id="Author">' + #13#10 +
    '      <UserId>' + UserName + '</UserId>' + #13#10 +
    '      <LogonType>InteractiveToken</LogonType>' + #13#10 +
    '      <RunLevel>HighestAvailable</RunLevel>' + #13#10 +
    '    </Principal>' + #13#10 +
    '  </Principals>' + #13#10 +
    '  <Settings>' + #13#10 +
    '    <StartWhenAvailable>true</StartWhenAvailable>' + #13#10 +
    '    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>' + #13#10 +
    '    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>' + #13#10 +
    '    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>' + #13#10 +
    '  </Settings>' + #13#10 +
    '  <Actions Context="Author">' + #13#10 +
    '    <Exec>' + #13#10 +
    '      <Command>wscript.exe</Command>' + #13#10 +
    '      <Arguments>' + CcxDir + '\start-ccx-silent.vbs</Arguments>' + #13#10 +
    '    </Exec>' + #13#10 +
    '  </Actions>' + #13#10 +
    '</Task>';

  HealthCheckXML := '<?xml version="1.0" encoding="UTF-16"?>' + #13#10 +
    '<Task version="1.4" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">' + #13#10 +
    '  <RegistrationInfo>' + #13#10 +
    '    <Description>CCX proxy health check - restarts if crashed</Description>' + #13#10 +
    '  </RegistrationInfo>' + #13#10 +
    '  <Triggers>' + #13#10 +
    '    <CalendarTrigger>' + #13#10 +
    '      <Repetition>' + #13#10 +
    '        <Interval>PT5M</Interval>' + #13#10 +
    '        <Duration>P3650D</Duration>' + #13#10 +
    '      </Repetition>' + #13#10 +
    '      <StartBoundary>2026-01-01T00:00:00</StartBoundary>' + #13#10 +
    '    </CalendarTrigger>' + #13#10 +
    '  </Triggers>' + #13#10 +
    '  <Principals>' + #13#10 +
    '    <Principal id="Author">' + #13#10 +
    '      <UserId>' + UserName + '</UserId>' + #13#10 +
    '      <LogonType>InteractiveToken</LogonType>' + #13#10 +
    '      <RunLevel>HighestAvailable</RunLevel>' + #13#10 +
    '    </Principal>' + #13#10 +
    '  </Principals>' + #13#10 +
    '  <Settings>' + #13#10 +
    '    <StartWhenAvailable>true</StartWhenAvailable>' + #13#10 +
    '    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>' + #13#10 +
    '    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>' + #13#10 +
    '    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>' + #13#10 +
    '    <Hidden>true</Hidden>' + #13#10 +
    '  </Settings>' + #13#10 +
    '  <Actions Context="Author">' + #13#10 +
    '    <Exec>' + #13#10 +
    '      <Command>wscript.exe</Command>' + #13#10 +
    '      <Arguments>' + CcxDir + '\start-ccx-silent.vbs</Arguments>' + #13#10 +
    '    </Exec>' + #13#10 +
    '  </Actions>' + #13#10 +
    '</Task>';

  SaveStringToFile(ExpandConstant('{tmp}\CCX-AutoStart.xml'), AnsiString(AutoStartXML), False);
  SaveStringToFile(ExpandConstant('{tmp}\CCX-HealthCheck.xml'), AnsiString(HealthCheckXML), False);
end;

// ============================================================
// Install bash alias
// ============================================================
procedure InstallBashAlias;
var
  BashrcPath: string;
  AliasLine: string;
  UContent: string;
  AContent: AnsiString;
begin
  if not WizardIsComponentSelected('bashalias') then Exit;

  BashrcPath := ExpandConstant('{%USERPROFILE}\.bashrc');
  AliasLine := 'alias toggle-codex="powershell -ExecutionPolicy Bypass -File ' +
               ExpandConstant('{%USERPROFILE}') + '/codex-scripts/toggle-codex.ps1"';

  if FileExists(BashrcPath) then
  begin
    LoadStringFromFile(BashrcPath, AContent);
    UContent := String(AContent);
    // Only add if not already present
    if Pos('toggle-codex', UContent) = 0 then
    begin
      UContent := UContent + #13#10 + AliasLine + #13#10;
      AContent := AnsiString(UContent);
      SaveStringToFile(BashrcPath, AContent, False);
    end;
  end
  else
  begin
    // Create new .bashrc
    AContent := AnsiString(AliasLine + #13#10);
    SaveStringToFile(BashrcPath, AContent, False);
  end;
end;

procedure RemoveBashAlias;
var
  BashrcPath: string;
  AContent: AnsiString;
  UContent: string;
  i: Integer;
  NewUContent: string;
begin
  BashrcPath := ExpandConstant('{%USERPROFILE}\.bashrc');

  if not FileExists(BashrcPath) then Exit;

  LoadStringFromFile(BashrcPath, AContent);
  UContent := String(AContent);
  NewUContent := '';

  // Split and filter out toggle-codex lines
  while Length(UContent) > 0 do
  begin
    i := Pos(#13#10, UContent);
    if i = 0 then i := Pos(#10, UContent);
    if i = 0 then
    begin
      if Pos('toggle-codex', UContent) = 0 then
        NewUContent := NewUContent + UContent;
      Break;
    end;

    if Pos('toggle-codex', Copy(UContent, 1, i - 1)) = 0 then
      NewUContent := NewUContent + Copy(UContent, 1, i + 1);

    Delete(UContent, 1, i + 1);
  end;

  AContent := AnsiString(NewUContent);
  SaveStringToFile(BashrcPath, AContent, False);

  // Delete if empty
  if Length(NewUContent) = 0 then
    DeleteFile(BashrcPath);
end;

// ============================================================
// Install event handlers
// ============================================================
procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssInstall then
  begin
    // Generate scheduled task XML before file copy
    if WizardIsComponentSelected('tasks') then
      CreateScheduledTaskXMLs;
  end;

  if CurStep = ssPostInstall then
  begin
    // Store user input values
    if Assigned(ApiKeyPage) then
    begin
      ProxyAccessKey := ApiKeyPage.Values[0];
      DeepseekApiKey := ApiKeyPage.Values[1];
      AnthropicAuthToken := ApiKeyPage.Values[2];
    end;

    // Replace all template placeholders in installed files
    ProcessAllTemplates;

    // Install bash alias
    InstallBashAlias;

    // Set Codex to GPT direct mode by default (safe starting point)
    if WizardIsComponentSelected('codex') and FileExists(ExpandConstant('{code:GetCodexConfigDir}\config.gpt.toml')) then
    begin
      if not FileExists(ExpandConstant('{code:GetCodexConfigDir}\config.toml')) then
        CopyFile(ExpandConstant('{code:GetCodexConfigDir}\config.gpt.toml'),
                 ExpandConstant('{code:GetCodexConfigDir}\config.toml'), False);
    end;

    // Auto-install Git and Node.js if selected
    InstallGit;
    InstallNodeJS;
  end;
end;

// ============================================================
// Uninstall: remove env var and bash alias
// ============================================================
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usPostUninstall then
  begin
    // Remove CCX_API_KEY env var
    RegDeleteValue(HKCU, 'Environment', 'CCX_API_KEY');

    // Remove bash alias
    RemoveBashAlias;
  end;
end;

// ============================================================
// Git and Node.js auto-installation
// ============================================================
function IsGitInstalled: Boolean;
var
  ResultCode: Integer;
begin
  Result := Exec('cmd.exe', '/c git --version >nul 2>&1', '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and (ResultCode = 0);
end;

function IsNodeInstalled: Boolean;
var
  ResultCode: Integer;
begin
  Result := Exec('cmd.exe', '/c node --version >nul 2>&1', '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and (ResultCode = 0);
end;

function DownloadViaPowerShell(const URL, DestPath: string): Boolean;
var
  ResultCode: Integer;
  Cmd: string;
begin
  Cmd := '-NoProfile -ExecutionPolicy Bypass -Command ' +
         '"Write-Host ''Downloading...''; ' +
         '[System.Net.ServicePointManager]::SecurityProtocol = [System.Net.SecurityProtocolType]::Tls12; ' +
         'try { Invoke-WebRequest -UseBasicParsing -Uri ''' + URL + ''' -OutFile ''' + DestPath + ''' -TimeoutSec 600; exit 0 } ' +
         'catch { Write-Host $_; exit 1 }"';
  Result := Exec('powershell.exe', Cmd, '', SW_SHOW, ewWaitUntilTerminated, ResultCode) and (ResultCode = 0);
end;

procedure InstallGit;
var
  InstallerPath: string;
  GitURL: string;
  ResultCode: Integer;
begin
  if not WizardIsComponentSelected('git') then Exit;
  if IsGitInstalled then
  begin
    Log('Git is already installed, skipping.');
    Exit;
  end;

  InstallerPath := ExpandConstant('{tmp}\Git-Installer.exe');
  GitURL := 'https://github.com/git-for-windows/git/releases/download/v2.47.1.windows.2/Git-2.47.1-64-bit.exe';

  Log('Downloading Git for Windows...');
  if not DownloadViaPowerShell(GitURL, InstallerPath) then
  begin
    Log('WARNING: Failed to download Git installer. Please install Git manually from https://git-scm.com');
    Exit;
  end;

  Log('Installing Git silently...');
  Exec(InstallerPath, '/VERYSILENT /NORESTART', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  DeleteFile(InstallerPath);
  Log('Git installation completed.');
end;

procedure InstallNodeJS;
var
  InstallerPath: string;
  NodeURL: string;
  ResultCode: Integer;
begin
  if not WizardIsComponentSelected('nodejs') then Exit;
  if IsNodeInstalled then
  begin
    Log('Node.js is already installed, skipping.');
    Exit;
  end;

  InstallerPath := ExpandConstant('{tmp}\Node-Installer.msi');
  NodeURL := 'https://nodejs.org/dist/v22.14.0/node-v22.14.0-x64.msi';

  Log('Downloading Node.js LTS...');
  if not DownloadViaPowerShell(NodeURL, InstallerPath) then
  begin
    Log('WARNING: Failed to download Node.js. Please install Node.js manually from https://nodejs.org');
    Exit;
  end;

  Log('Installing Node.js silently...');
  Exec('msiexec.exe', '/i "' + InstallerPath + '" /qn /norestart', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  DeleteFile(InstallerPath);
  Log('Node.js installation completed.');
end;

// ============================================================
// Check if component is selected
// ============================================================
function IsVerySilent: Boolean;
begin
  Result := (Pos('/verysilent', LowerCase(GetCmdTail)) > 0);
end;

// ============================================================
// Update ready memo with summary
// ============================================================
function UpdateReadyMemo(Space, NewLine, MemoUserInfoInfo, MemoDirInfo, MemoTypeInfo,
  MemoComponentsInfo, MemoGroupInfo, MemoTasksInfo: String): String;
var
  S: String;
begin
  S := '';
  S := S + '安装目录:' + NewLine;
  S := S + Space + ExpandConstant('{app}') + NewLine;
  S := S + NewLine;
  S := S + 'Codex 配置目录:' + NewLine;
  S := S + Space + ExpandConstant('{%USERPROFILE}\.codex') + NewLine;
  S := S + NewLine;
  S := S + MemoComponentsInfo;

  if Assigned(ApiKeyPage) and (ApiKeyPage.Values[0] <> '') then
    S := S + NewLine + 'CCX 代理密钥: ' + StringOfChar('*', Length(ApiKeyPage.Values[0]));

  Result := S;
end;
