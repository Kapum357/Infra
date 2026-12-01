#Requires -Version 5.1
<#
  SRVDEVAD001: AD DS langustino.local + 9 GPO (REQ-SEC-01) + bloqueo de acceso remoto (REQ-ADM-02)
  + repositorio SMB 3.0 cifrado / FTPS solo soporte. Idempotente: UserData lo ejecuta en cada arranque.
  Etapas: Rename -> Promote -> Configure (tarea programada como LANGUSTINO\Administrator).
#>
param([ValidateSet('Auto', 'Configure')][string]$Stage = 'Auto')

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = 'Tls12'
$Root = 'C:\langustino'
$Domain = 'langustino.local'
$NetBios = 'LANGUSTINO'
$DN = 'DC=langustino,DC=local'
$HostName = 'SRVDEVAD001'
$Support = 'GG_Soporte_TI'
$RepoPath = 'C:\approved-software'

function Read-Secrets {
    $map = @{}
    foreach ($line in Get-Content "$Root\secrets.env") {
        if ($line -match '^([A-Z_]+)=(.+)$') { $map[$Matches[1]] = $Matches[2].Trim() }
    }
    return $map
}
function Get-ScriptHash { (Get-FileHash "$Root\gpo-hardening.ps1").Hash }
function Write-Step([string]$Text) { "$(Get-Date -Format s) $Text" | Tee-Object -FilePath "$Root\stages.log" -Append }
function ConvertTo-Secure([string]$Text) { ConvertTo-SecureString $Text -AsPlainText -Force }

# ------------------------------------------------------------------ etapas previas
function Invoke-Auto {
    $secrets = Read-Secrets
    $role = (Get-CimInstance Win32_ComputerSystem).DomainRole
    if ($role -lt 4) {
        # La clave local de Administrator pasa a ser la del administrador del dominio.
        Set-LocalUser -Name Administrator -Password (ConvertTo-Secure $secrets.AD_ADMIN_PASSWORD) -PasswordNeverExpires $true
        if ($env:COMPUTERNAME -ne $HostName) {
            Write-Step 'Rename'
            Rename-Computer -NewName $HostName -Force
            Restart-Computer -Force
            return
        }
        Write-Step 'Promote'
        Install-WindowsFeature AD-Domain-Services, DNS, GPMC, FS-FileServer, Web-Ftp-Server, Web-Mgmt-Console -IncludeManagementTools | Out-Null
        Install-ADDSForest -DomainName $Domain -DomainNetbiosName $NetBios -InstallDns -Force `
            -SafeModeAdministratorPassword (ConvertTo-Secure $secrets.AD_DSRM_PASSWORD)
        return
    }
    # Se reconfigura solo si cambio el script.
    $done = Get-Content "$Root\configured.ok" -ErrorAction SilentlyContinue
    if ($done -eq (Get-ScriptHash)) { return }
    Write-Step 'Programar Configure'
    $action = New-ScheduledTaskAction -Execute 'powershell.exe' `
        -Argument "-NoProfile -ExecutionPolicy Bypass -File $Root\gpo-hardening.ps1 -Stage Configure"
    for ($i = 0; $i -lt 30; $i++) {
        try {
            Register-ScheduledTask -TaskName LangustinoConfigure -Action $action -RunLevel Highest -Force `
                -User "$NetBios\Administrator" -Password $secrets.AD_ADMIN_PASSWORD | Out-Null
            Start-ScheduledTask -TaskName LangustinoConfigure
            return
        } catch { Start-Sleep 20 }
    }
    throw 'No se pudo programar la etapa Configure'
}

# ------------------------------------------------------------------ directorio
function Initialize-Directory($secrets) {
    for ($i = 0; $i -lt 60; $i++) { try { Get-ADDomain | Out-Null; break } catch { Start-Sleep 10 } }
    $forwarders = (Get-DnsServerForwarder).IPAddress.IPAddressToString
    if ($forwarders -notcontains '10.0.0.2') { Set-DnsServerForwarder -IPAddress 10.0.0.2 }
    foreach ($ou in 'Usuarios', 'Equipos', 'Grupos') { New-OuIfMissing $ou $DN }
    foreach ($ou in 'Normales', 'Soporte') { New-OuIfMissing $ou "OU=Usuarios,$DN" }
    if (-not (Get-ADGroup -Filter "Name -eq '$Support'")) {
        New-ADGroup -Name $Support -GroupScope Global -GroupCategory Security -Path "OU=Grupos,$DN"
    }
    # Directiva efectiva del dominio (mismos valores que las GPO de cuenta), antes de crear usuarios.
    Set-ADDefaultDomainPasswordPolicy -Identity $Domain -MinPasswordLength 10 -ComplexityEnabled $true
    # lockoutDuration = Int64.MinValue significa bloqueo hasta que alguien autorizado desbloquee.
    Set-ADObject $DN -Replace @{ lockoutThreshold = 3; lockOutObservationWindow = [long]-18000000000; lockoutDuration = [long]::MinValue }
    New-UserIfMissing 'operario01' "OU=Normales,OU=Usuarios,$DN" $secrets.AD_USER_PASSWORD
    New-UserIfMissing 'soporte01' "OU=Soporte,OU=Usuarios,$DN" $secrets.AD_SUPPORT_PASSWORD
    Add-ADGroupMember -Identity $Support -Members soporte01
    # Usuarios autorizados para la VPN: el Edge valida su clave por LDAPS.
    if (-not (Get-ADGroup -Filter "Name -eq 'GG_VPN'")) {
        New-ADGroup -Name GG_VPN -GroupScope Global -GroupCategory Security -Path "OU=Grupos,$DN"
    }
    New-UserIfMissing 'vendedor' "OU=Normales,OU=Usuarios,$DN" $secrets.VPN_USER_PASSWORD
    Add-ADGroupMember -Identity GG_VPN -Members vendedor
    Disable-ADAccount -Identity Guest
    # Solo soporte (y administradores) puede desbloquear: escritura delegada de lockoutTime.
    & dsacls.exe "OU=Usuarios,$DN" /I:S /G "$NetBios\${Support}:RPWP;lockoutTime;user" | Out-Null
}
function New-OuIfMissing([string]$Name, [string]$Path) {
    if (-not (Get-ADOrganizationalUnit -Filter "Name -eq '$Name'" -SearchBase $Path -SearchScope OneLevel)) {
        New-ADOrganizationalUnit -Name $Name -Path $Path
    }
}
function New-UserIfMissing([string]$Sam, [string]$Path, [string]$Password) {
    if (Get-ADUser -Filter "SamAccountName -eq '$Sam'") { return }
    New-ADUser -Name $Sam -SamAccountName $Sam -UserPrincipalName "$Sam@$Domain" -Path $Path -Enabled $true `
        -AccountPassword (ConvertTo-Secure $Password)
}

# Certificado de servidor emitido por la CA interna: habilita LDAPS (636).
function Enable-Ldaps($secrets) {
    $ca = "-----BEGIN CERTIFICATE-----`n$($secrets.AD_CA)`n-----END CERTIFICATE-----"
    [IO.File]::WriteAllText("$Root\ca.crt", $ca)
    Import-Certificate -FilePath "$Root\ca.crt" -CertStoreLocation Cert:\LocalMachine\Root | Out-Null
    Import-PfxCertificate -FilePath "$Root\ldaps.pfx" -CertStoreLocation Cert:\LocalMachine\My `
        -Password (ConvertTo-Secure $secrets.AD_PFX_PASSWORD) | Out-Null
    $rootDse = [ADSI]'LDAP://localhost/rootDSE'
    $rootDse.Put('renewServerCertificate', 1)
    $rootDse.SetInfo()
}

# ------------------------------------------------------------------ GPO
function Get-OrNewGpo([string]$Name, [string]$Target, [int]$Order = 0) {
    $gpo = Get-GPO -Name $Name -ErrorAction SilentlyContinue
    if (-not $gpo) { $gpo = New-GPO -Name $Name -Comment 'REQ-SEC-01 / REQ-ADM-02' }
    $linked = (Get-GPInheritance -Target $Target).GpoLinks | Where-Object { $_.DisplayName -eq $Name }
    if (-not $linked) { New-GPLink -Name $Name -Target $Target -LinkEnabled Yes | Out-Null }
    if ($Order -gt 0) { Set-GPLink -Name $Name -Target $Target -Order $Order | Out-Null }
    return $gpo
}
function Set-RegPolicy([string]$Gpo, [string]$Key, [string]$Name, [string]$Type, $Value) {
    Set-GPRegistryValue -Name $Gpo -Key $Key -ValueName $Name -Type $Type -Value $Value | Out-Null
}
# Registra la extension CSE y sube la version para que los clientes procesen el cambio.
function Update-GpoExtension($Gpo, [string]$Attribute, [string]$Guids, [int]$Increment) {
    $dn = "CN={$($Gpo.Id)},CN=Policies,CN=System,$DN"
    $object = Get-ADObject $dn -Properties $Attribute, versionNumber
    $version = [int]$object.versionNumber + $Increment
    Set-ADObject $dn -Replace @{ $Attribute = $Guids; versionNumber = $version }
    Set-Content "$(Get-GpoFolder $Gpo)\GPT.INI" "[General]`r`nVersion=$version" -Encoding Ascii
}
function Get-GpoFolder($Gpo) { "C:\Windows\SYSVOL\sysvol\$Domain\Policies\{$($Gpo.Id)}" }
function Set-SystemAccess($Gpo, [string[]]$Lines) {
    $folder = "$(Get-GpoFolder $Gpo)\Machine\Microsoft\Windows NT\SecEdit"
    New-Item -ItemType Directory -Force $folder | Out-Null
    $body = @('[Unicode]', 'Unicode=yes', '[Version]', 'signature="$CHICAGO$"', 'Revision=1', '[System Access]') + $Lines
    Set-Content "$folder\GptTmpl.inf" ($body -join "`r`n") -Encoding Unicode
    Update-GpoExtension $Gpo 'gPCMachineExtensionNames' '[{827D319E-6EAC-11D2-A4EA-00C04F79F83A}{803E14A0-B4FB-11D0-A0D0-00A0C90F574B}]' 1
}

function Set-UserPolicies {
    $normales = "OU=Normales,OU=Usuarios,$DN"
    Get-OrNewGpo 'GPO_NoPanelControl' $normales | Out-Null
    Set-RegPolicy 'GPO_NoPanelControl' 'HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer' 'NoControlPanel' DWord 1
    Get-OrNewGpo 'GPO_NoCMD' $normales | Out-Null
    Set-RegPolicy 'GPO_NoCMD' 'HKCU\Software\Policies\Microsoft\Windows\System' 'DisableCMD' DWord 2
    # REQ-SEC-02: el proxy corporativo se distribuye por GPO.
    Get-OrNewGpo 'GPO_ProxyWeb' "OU=Usuarios,$DN" | Out-Null
    $inet = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
    Set-RegPolicy 'GPO_ProxyWeb' $inet 'ProxyEnable' DWord 1
    Set-RegPolicy 'GPO_ProxyWeb' $inet 'ProxyServer' String '10.0.10.10:3128'
    Set-RegPolicy 'GPO_ProxyWeb' $inet 'ProxyOverride' String '*.langustino.local;<local>'
    New-Wallpaper
    Get-OrNewGpo 'GPO_Wallpaper' "OU=Usuarios,$DN" | Out-Null
    $key = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\System'
    Set-RegPolicy 'GPO_Wallpaper' $key 'Wallpaper' String "\\$Domain\NETLOGON\wallpaper\corp_bg.jpg"
    Set-RegPolicy 'GPO_Wallpaper' $key 'WallpaperStyle' String '4'
}
function New-Wallpaper {
    $folder = "C:\Windows\SYSVOL\sysvol\$Domain\scripts\wallpaper"
    New-Item -ItemType Directory -Force $folder | Out-Null
    if (Test-Path "$folder\corp_bg.jpg") { return }
    Add-Type -AssemblyName System.Drawing
    $bitmap = New-Object Drawing.Bitmap 1920, 1080
    $canvas = [Drawing.Graphics]::FromImage($bitmap)
    $canvas.Clear([Drawing.Color]::FromArgb(16, 78, 139))
    $font = New-Object Drawing.Font 'Segoe UI', 72
    $canvas.DrawString('LANgustino', $font, [Drawing.Brushes]::White, 640, 460)
    $bitmap.Save("$folder\corp_bg.jpg", [Drawing.Imaging.ImageFormat]::Jpeg)
    $canvas.Dispose(); $bitmap.Dispose()
}

function Set-AccountPolicies {
    $guest = Get-OrNewGpo 'GPO_DisableGuest' $DN 1
    Set-SystemAccess $guest @('EnableGuestAccount = 0')
    $password = Get-OrNewGpo 'GPO_PasswordPolicy_10Char_Complex' $DN 1
    Set-SystemAccess $password @('MinimumPasswordLength = 10', 'PasswordComplexity = 1')
    $lockout = Get-OrNewGpo 'GPO_Lockout_3Attempts_SupportUnlock' $DN 1
    Set-SystemAccess $lockout @('LockoutBadCount = 3', 'ResetLockoutCount = 30', 'LockoutDuration = -1')
}

# ------------------------------------------------------------------ AppLocker (REQ-ADM-02)
$RemoteTools = @(
    '*\TeamViewer*.exe', '*\TeamViewer\*', '*\AnyDesk*.exe', '*\AnyDesk\*', '*\LogMeIn*.exe', '*\LMIGuardian*.exe',
    '*\remoting_host.exe', '*\Chrome Remote Desktop\*', '*\remoting_desktop.exe'
)
function New-RuleXml([string]$Name, [string]$Sid, [string]$Action, [string]$Path) {
    "<FilePathRule Id=`"$([guid]::NewGuid())`" Name=`"$Name`" Description=`"`" UserOrGroupSid=`"$Sid`" Action=`"$Action`">" +
    "<Conditions><FilePathCondition Path=`"$Path`"/></Conditions></FilePathRule>"
}
function Get-AppLockerXml {
    $sid = (Get-ADGroup $Support).SID.Value
    $everyone = 'S-1-1-0'; $admins = 'S-1-5-32-544'
    $exe = (New-RuleXml 'Program Files' $everyone 'Allow' '%PROGRAMFILES%\*') + (New-RuleXml 'Windows' $everyone 'Allow' '%WINDIR%\*') +
        (New-RuleXml 'Administradores' $admins 'Allow' '*') + (New-RuleXml 'Soporte TI' $sid 'Allow' '*')
    foreach ($path in $RemoteTools) { $exe += New-RuleXml "Deny $($path.Replace('*','').Trim('\'))" $everyone 'Deny' $path }
    $msi = (New-RuleXml 'MSI Administradores' $admins 'Allow' '*') + (New-RuleXml 'MSI Soporte TI' $sid 'Allow' '*')
    foreach ($path in '*\TeamViewer*.msi', '*\AnyDesk*.msi', '*\LogMeIn*.msi', '*\chromeremotedesktophost*.msi') {
        $msi += New-RuleXml "Deny $($path.Replace('*','').Trim('\'))" $everyone 'Deny' $path
    }
    '<AppLockerPolicy Version="1">' +
    "<RuleCollection Type=`"Exe`" EnforcementMode=`"Enabled`">$exe</RuleCollection>" +
    "<RuleCollection Type=`"Msi`" EnforcementMode=`"Enabled`">$msi</RuleCollection></AppLockerPolicy>"
}
function Set-SoftwarePolicies {
    # Solo OU=Equipos: nunca se enlaza a Domain Controllers.
    $gpo = Get-OrNewGpo 'GPO_AppLocker_NoRemoteTools' "OU=Equipos,$DN"
    Get-AppLockerXml | Set-Content "$Root\applocker.xml" -Encoding UTF8
    Set-AppLockerPolicy -XmlPolicy "$Root\applocker.xml" -Ldap "LDAP://CN={$($gpo.Id)},CN=Policies,CN=System,$DN"
    Set-RegPolicy 'GPO_AppLocker_NoRemoteTools' 'HKLM\SYSTEM\CurrentControlSet\Services\AppIDSvc' 'Start' DWord 2
    Set-RegPolicy 'GPO_AppLocker_NoRemoteTools' 'HKLM\Software\Policies\Microsoft\Windows\Installer' 'DisableMSI' DWord 1
    $repo = Get-OrNewGpo 'GPO_SoftwareRepo_SupportOnly' "OU=Usuarios,$DN"
    Set-GPPermission -Name $repo.DisplayName -TargetName $Support -TargetType Group -PermissionLevel GpoApply | Out-Null
    Set-GPPermission -Name $repo.DisplayName -TargetName 'Authenticated Users' -TargetType Group -PermissionLevel GpoRead -Replace | Out-Null
    $folder = "$(Get-GpoFolder $repo)\User\Preferences\Drives"
    New-Item -ItemType Directory -Force $folder | Out-Null
    $uid = '{6B0B1F5C-2E0B-4B43-9B7C-6C3A0F2D9A11}'
    $xml = '<?xml version="1.0" encoding="utf-8"?><Drives clsid="{8FDDCC1A-0C3C-43cd-A6B4-71A6DF20DA8C}">' +
        "<Drive clsid=`"{935D1B74-9CB8-4e3c-9914-7DD559B7A417}`" name=`"S:`" status=`"S:`" image=`"2`" uid=`"$uid`">" +
        "<Properties action=`"U`" thisDrive=`"NOCHANGE`" allDrives=`"NOCHANGE`" userName=`"`" path=`"\\$HostName.$Domain\approved-software`" label=`"Software autorizado`" persistent=`"1`" useLetter=`"1`" letter=`"S`"/></Drive></Drives>"
    Set-Content "$folder\Drives.xml" $xml -Encoding UTF8
    Update-GpoExtension $repo 'gPCUserExtensionNames' '[{00000000-0000-0000-0000-000000000000}{2EA1A81B-48E5-45E9-8BB7-A6E3AC170006}][{5794DAFD-BE60-433F-88A2-1A31939AC01F}{2EA1A81B-48E5-45E9-8BB7-A6E3AC170006}]' 65536
}

# ------------------------------------------------------------------ repositorio SMB 3.0 / FTPS
function Set-Repository {
    New-Item -ItemType Directory -Force $RepoPath | Out-Null
    & icacls.exe $RepoPath /inheritance:r /grant "$NetBios\${Support}:(OI)(CI)M" 'Administrators:(OI)(CI)F' 'SYSTEM:(OI)(CI)F' | Out-Null
    'Repositorio de software autorizado. Uso exclusivo de soporte tecnico.' | Set-Content "$RepoPath\LEEME.txt"
    Set-SmbServerConfiguration -EnableSMB1Protocol $false -EncryptData $true -RejectUnencryptedAccess $true `
        -RequireSecuritySignature $true -Force
    if (-not (Get-SmbShare approved-software -ErrorAction SilentlyContinue)) {
        New-SmbShare -Name approved-software -Path $RepoPath -EncryptData $true -ChangeAccess "$NetBios\$Support" | Out-Null
    }
    Set-SmbShare -Name approved-software -EncryptData $true -Force
    Import-Module WebAdministration
    if (-not (Test-Path 'IIS:\Sites\RepoFTPS')) {
        New-WebFtpSite -Name RepoFTPS -Port 21 -PhysicalPath $RepoPath -Force | Out-Null
    }
    $cert = Get-ChildItem Cert:\LocalMachine\My | Where-Object { $_.FriendlyName -eq 'RepoFTPS' } | Select-Object -First 1
    if (-not $cert) {
        $cert = New-SelfSignedCertificate -DnsName "$HostName.$Domain" -FriendlyName RepoFTPS -CertStoreLocation Cert:\LocalMachine\My
    }
    $site = 'IIS:\Sites\RepoFTPS'
    # New-WebFtpSite no persiste la ruta fisica en Server 2022.
    Set-ItemProperty $site -Name physicalPath -Value $RepoPath
    Set-ItemProperty $site -Name ftpServer.security.ssl.serverCertHash -Value $cert.Thumbprint
    Set-ItemProperty $site -Name ftpServer.security.ssl.controlChannelPolicy -Value 1
    Set-ItemProperty $site -Name ftpServer.security.ssl.dataChannelPolicy -Value 1
    Set-ItemProperty $site -Name ftpServer.security.authentication.basicAuthentication.enabled -Value $true
    Set-ItemProperty $site -Name ftpServer.security.authentication.anonymousAuthentication.enabled -Value $false
    $filter = '/system.ftpServer/security/authorization'
    Clear-WebConfiguration -Filter $filter -PSPath 'IIS:\' -Location RepoFTPS -ErrorAction SilentlyContinue
    Add-WebConfiguration -Filter $filter -PSPath 'IIS:\' -Location RepoFTPS `
        -Value @{ accessType = 'Allow'; roles = "$NetBios\$Support"; permissions = 'Read,Write' }
    Set-WebConfigurationProperty -PSPath 'IIS:\' -Filter 'system.ftpServer/firewallSupport' -Name lowDataChannelPort -Value 50000
    Set-WebConfigurationProperty -PSPath 'IIS:\' -Filter 'system.ftpServer/firewallSupport' -Name highDataChannelPort -Value 50050
    Restart-Service ftpsvc
}

# ------------------------------------------------------------------ host y observabilidad
function Protect-Server {
    $rdp = 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp'
    Set-ItemProperty $rdp -Name UserAuthentication -Value 1
    Set-ItemProperty $rdp -Name SecurityLayer -Value 2
    Stop-Service WinRM -Force; Set-Service WinRM -StartupType Disabled
    Set-NetFirewallProfile -All -Enabled True -DefaultInboundAction Block
    $rules = @{ 'LGS-Exporter' = @(9182, '10.0.20.30'); 'LGS-FTPS' = @('21', '10.8.0.0/24'); 'LGS-FTPS-Pasivo' = @('50000-50050', '10.8.0.0/24') }
    foreach ($name in $rules.Keys) {
        if (-not (Get-NetFirewallRule -DisplayName $name -ErrorAction SilentlyContinue)) {
            New-NetFirewallRule -DisplayName $name -Direction Inbound -Action Allow -Protocol TCP `
                -LocalPort $rules[$name][0] -RemoteAddress $rules[$name][1] | Out-Null
        }
    }
    foreach ($category in 'Logon/Logoff', 'Account Logon', 'Account Management') {
        & auditpol.exe /set "/category:$category" /success:enable /failure:enable | Out-Null
    }
}
function Get-Download([string]$Url, [string]$Path) {
    for ($i = 0; $i -lt 10; $i++) {
        try { Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $Path; return } catch { Start-Sleep 15 }
    }
    throw "Descarga fallida: $Url"
}
function Install-Observability {
    if (-not (Get-Service windows_exporter -ErrorAction SilentlyContinue)) {
        Get-Download 'https://github.com/prometheus-community/windows_exporter/releases/download/v0.32.1/windows_exporter-0.32.1-amd64.msi' "$Root\we.msi"
        Start-Process msiexec.exe -Wait -ArgumentList "/i $Root\we.msi ENABLED_COLLECTORS=cpu,memory,logical_disk,net,os,service,system /qn"
    }
    if (-not (Get-Service Alloy -ErrorAction SilentlyContinue)) {
        Get-Download 'https://github.com/grafana/alloy/releases/download/v1.22.0/alloy-installer-windows-amd64.exe.zip' "$Root\alloy.zip"
        Expand-Archive "$Root\alloy.zip" "$Root\alloy" -Force
        Start-Process (Get-ChildItem "$Root\alloy\*.exe")[0].FullName -ArgumentList '/S' -Wait
    }
    $blocks = @('loki.write "central" {', '  endpoint { url = "http://10.0.20.30:3100/loki/api/v1/push" }',
        "  external_labels = { host = `"$HostName`" }", '}')
    $logs = @{ security = 'Security'; system = 'System'; application = 'Application'; applocker = 'Microsoft-Windows-AppLocker/EXE and DLL' }
    foreach ($id in $logs.Keys) {
        $blocks += "loki.source.windowsevent `"$id`" {", "  eventlog_name = `"$($logs[$id])`"", "  labels = { job = `"winevent`", log = `"$id`" }",
            '  forward_to = [loki.write.central.receiver]', '}'
    }
    [IO.File]::WriteAllText('C:\Program Files\GrafanaLabs\Alloy\config.alloy', ($blocks -join "`n"))
    Restart-Service Alloy
}

# ------------------------------------------------------------------ autochequeo publicado en SYSVOL y Event Log
function Publish-SelfCheck {
    $policy = Get-ADDefaultDomainPasswordPolicy
    $names = 'GPO_Wallpaper', 'GPO_NoPanelControl', 'GPO_NoCMD', 'GPO_DisableGuest', 'GPO_PasswordPolicy_10Char_Complex',
        'GPO_Lockout_3Attempts_SupportUnlock', 'GPO_AppLocker_NoRemoteTools', 'GPO_SoftwareRepo_SupportOnly', 'GPO_ProxyWeb'
    $tools = 'C:\Users\x\TeamViewer.exe', 'C:\Users\x\AnyDesk.exe', 'C:\Users\x\LogMeIn.exe', 'C:\Users\x\remoting_host.exe'
    $applocker = [xml](Get-AppLockerPolicy -Ldap "LDAP://CN={$((Get-GPO 'GPO_AppLocker_NoRemoteTools').Id)},CN=Policies,CN=System,$DN" -Domain -Xml)
    $deny = @($applocker.AppLockerPolicy.RuleCollection.FilePathRule | Where-Object { $_.Action -eq 'Deny' } |
        ForEach-Object { $_.Conditions.FilePathCondition.Path })
    $result = [ordered]@{
        gpos            = @($names | Where-Object { Get-GPO -Name $_ -ErrorAction SilentlyContinue })
        minLength       = $policy.MinPasswordLength
        complexity      = $policy.ComplexityEnabled
        lockout         = $policy.LockoutThreshold
        lockoutDuration = [int]((Get-ADObject $DN -Properties lockoutDuration).lockoutDuration -ne [long]::MinValue)
        guestEnabled    = (Get-ADUser Guest).Enabled
        remoteDenied    = @($tools | Where-Object { $tool = $_; @($deny | Where-Object { $tool -like $_ }).Count -gt 0 }).Count
        smbEncrypted    = (Get-SmbShare approved-software).EncryptData
        smb1            = (Get-SmbServerConfiguration).EnableSMB1Protocol
        nla             = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp').UserAuthentication
        winrm           = (Get-Service WinRM).Status.ToString()
        os              = (Get-CimInstance Win32_OperatingSystem).Caption
        proxy           = (Get-GPRegistryValue -Name GPO_ProxyWeb -ValueName ProxyServer `
            -Key 'HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings').Value.TrimEnd([char]0)
    }
    $json = $result | ConvertTo-Json -Compress
    [IO.File]::WriteAllText("C:\Windows\SYSVOL\sysvol\$Domain\scripts\selfcheck.json", $json)
    if (-not [Diagnostics.EventLog]::SourceExists('LANgustino')) { New-EventLog -LogName Application -Source LANgustino }
    Write-EventLog -LogName Application -Source LANgustino -EventId 1000 -EntryType Information -Message $json
}
function Send-Signal {
    $url = (Get-Content "$Root\signal.url" -Raw).Trim()
    $body = '{"Status":"SUCCESS","Reason":"ok","UniqueId":"ad","Data":"SRVDEVAD001"}'
    $request = [Net.HttpWebRequest]::Create($url)
    $request.Method = 'PUT'; $request.ContentType = ''
    $bytes = [Text.Encoding]::ASCII.GetBytes($body)
    $request.ContentLength = $bytes.Length
    $stream = $request.GetRequestStream(); $stream.Write($bytes, 0, $bytes.Length); $stream.Close()
    $request.GetResponse().Close()
}

function Invoke-Configure {
    Import-Module ActiveDirectory, GroupPolicy
    $secrets = Read-Secrets
    $steps = [ordered]@{
        Directory     = { Initialize-Directory $secrets }
        Ldaps         = { Enable-Ldaps $secrets }
        UserPolicies  = { Set-UserPolicies }
        Accounts      = { Set-AccountPolicies }
        Software      = { Set-SoftwarePolicies }
        Repository    = { Set-Repository }
        Server        = { Protect-Server }
        Observability = { Install-Observability }
        SelfCheck     = { Publish-SelfCheck }
        Signal        = { try { Send-Signal } catch { Write-Step "Senal no enviada: $($_.Exception.Message)" } }
    }
    foreach ($name in $steps.Keys) {
        Write-Step "Configure:$name"
        try { & $steps[$name] } catch {
            Write-Step "FALLO ${name}: $($_.Exception.Message) @ $($_.InvocationInfo.ScriptLineNumber)"
            throw
        }
    }
    Set-Content "$Root\configured.ok" (Get-ScriptHash)
    Write-Step 'Configure OK'
}

if ($Stage -eq 'Configure') { Invoke-Configure } else { Invoke-Auto }
