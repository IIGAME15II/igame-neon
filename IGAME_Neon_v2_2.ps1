<#
.SYNOPSIS
    IGAME NEON HUD v2.2.0 — Handcrafted Esports PC Utility
    Custom Frameless WindowChrome | Smooth CubicEase Page & Toggle Animations | 44 Pro Tweaks | CoD/ARC Profiles | OTA Updater
#>

$AppVersion = "2.2.0"
$DefaultManifestUrl = "https://raw.githubusercontent.com/IIGAME15II/igame-neon/main/version.json"

# Auto-elevate to Administrator
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $argList = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`""
    Start-Process powershell.exe -ArgumentList $argList -Verb RunAs
    exit
}

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

# --- Persistent Config for Auto-Updater ---
$ConfigDir = "$env:APPDATA\IGAME_Neon"
$ConfigFile = "$ConfigDir\config.json"
if (-not (Test-Path $ConfigDir)) { New-Item -Path $ConfigDir -ItemType Directory -Force | Out-Null }

function Get-ManifestUrl {
    if (Test-Path $ConfigFile) {
        try {
            $cfg = Get-Content $ConfigFile -Raw | ConvertFrom-Json
            if ($cfg.manifestUrl) { return $cfg.manifestUrl }
        } catch {}
    }
    return $DefaultManifestUrl
}
function Save-ManifestUrl($Url) {
    @{ manifestUrl = $Url } | ConvertTo-Json | Set-Content $ConfigFile -Encoding UTF8
}

# --- Fast Cached System State ---
$script:BcdCache = ""
$script:PowerActiveCache = ""
$script:PowerUsbCache = ""
$script:PowerParkCache = ""
$script:SvcCache = @{}

function Refresh-SystemCaches {
    $script:BcdCache = (bcdedit /enum "{current}" 2>$null) -join "`n"
    $script:PowerActiveCache = (powercfg /getactivescheme 2>$null) -join "`n"
    $script:PowerUsbCache = (powercfg /q SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 2>$null) -join "`n"
    $script:PowerParkCache = (powercfg /q SCHEME_CURRENT 54533251-82be-4824-96c1-47b60b740d00 0cc5b647-c1df-4637-891a-dec35c318583 2>$null) -join "`n"
    $script:SvcCache = @{}
    foreach ($s in @("DiagTrack", "dmwappushservice", "SysMain", "WSearch", "WerSvc")) {
        $script:SvcCache[$s] = Get-Service -Name $s -ErrorAction SilentlyContinue
    }
}

# --- Registry Helpers ---
function Get-Reg($Path, $Name) {
    if (Test-Path $Path) {
        $p = Get-ItemProperty -Path $Path -Name $Name -ErrorAction SilentlyContinue
        if ($null -ne $p) { return $p.$Name }
    }
    return $null
}
function Set-Dword($Path, $Name, $Val) {
    if (-not (Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
    Set-ItemProperty -Path $Path -Name $Name -Value $Val -Type DWord -Force
}
function Set-Str($Path, $Name, $Val) {
    if (-not (Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
    Set-ItemProperty -Path $Path -Name $Name -Value $Val -Type String -Force
}
function Del-Reg($Path, $Name) {
    if (Test-Path $Path) { Remove-ItemProperty -Path $Path -Name $Name -ErrorAction SilentlyContinue }
}
function Get-Bcd($Key) {
    if ($script:BcdCache -match "(?im)^\s*$Key\s+(.+)$") { return $Matches[1].Trim() }
    return $null
}
function Get-NetInterfaceGuids {
    $guids = @()
    $base = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces"
    if (Test-Path $base) {
        Get-ChildItem $base -ErrorAction SilentlyContinue | ForEach-Object {
            $ip = Get-Reg $_.PSPath "DhcpIPAddress"
            $sip = Get-Reg $_.PSPath "IPAddress"
            if (($ip -and $ip -ne "0.0.0.0") -or ($sip -and $sip -ne "0.0.0.0")) { $guids += $_.PSPath }
        }
    }
    return $guids
}

# --- 44 Deep Pro Tweaks Catalog ---
$Tweaks = @(
    @{ Id="t01"; Cat="Timers"; Safe=$true; Reboot=$true; Tag="Frametime Core"
       Title="إلغاء إجبار HPET (الاعتماد على Invariant TSC)"
       Desc="يحذف useplatformclock و useplatformtick من bcdedit؛ إجبار HPET يرفع DPC Latency ويسبب عومان الإيم."
       Check={ $null -eq (Get-Bcd "useplatformclock") }
       Apply={ bcdedit /deletevalue useplatformclock 2>$null | Out-Null; bcdedit /deletevalue useplatformtick 2>$null | Out-Null; Refresh-SystemCaches }
       Revert={ bcdedit /set useplatformclock true 2>$null | Out-Null; Refresh-SystemCaches } },

    @{ Id="t02"; Cat="Timers"; Safe=$true; Reboot=$true; Tag="Calypto / Fr33thy"
       Title="تعطيل Dynamic Tick (ثبات نبض المؤقت)"
       Desc="يمنع ويندوز من إبطاء مؤقت النظام ديناميكياً لتحقيق Frame Pacing ثابت في الألعاب التنافسية."
       Check={ (Get-Bcd "disabledynamictick") -match "Yes" }
       Apply={ bcdedit /set disabledynamictick yes 2>$null | Out-Null; Refresh-SystemCaches }
       Revert={ bcdedit /deletevalue disabledynamictick 2>$null | Out-Null; Refresh-SystemCaches } },

    @{ Id="t03"; Cat="Timers"; Safe=$true; Reboot=$true; Tag="Blur Busters"
       Title="تثبيت Timer Resolution عالمياً (Win 11)"
       Desc="يفعّل GlobalTimerResolutionRequests=1 لتستفيد جميع الألعاب من دقة مؤقت 0.5–1ms."
       Check={ (Get-Reg "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Kernel" "GlobalTimerResolutionRequests") -eq 1 }
       Apply={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Kernel" "GlobalTimerResolutionRequests" 1 }
       Revert={ Del-Reg "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Kernel" "GlobalTimerResolutionRequests" } },

    @{ Id="t04"; Cat="Timers"; Safe=$true; Reboot=$false; Tag="Pro Scheduling"
       Title="أولوية اللعبة بالواجهة (Win32PrioritySeparation = 0x26)"
       Desc="يضبط جدولة المعالج على 0x26 لإعطاء اللعبة استجابة أسرع فوق برامج الخلفية."
       Check={ (Get-Reg "HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl" "Win32PrioritySeparation") -eq 0x26 }
       Apply={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl" "Win32PrioritySeparation" 0x26 }
       Revert={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl" "Win32PrioritySeparation" 2 } },

    @{ Id="t05"; Cat="Timers"; Safe=$true; Reboot=$false; Tag="4K / 8K USB"
       Title="منع خمول منافذ USB (USB Selective Suspend = Off)"
       Desc="يبقي تغذية منافذ الـ USB كاملة لمنع أي تذبذب أو تقطيع في Polling Rate اليد أو الماوس."
       Check={ $script:PowerUsbCache -match "Current AC Power Setting Index:\s*0x00000000" }
       Apply={ powercfg /SETACVALUEINDEX SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0; powercfg /SETACTIVE SCHEME_CURRENT; Refresh-SystemCaches }
       Revert={ powercfg /SETACVALUEINDEX SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 1; powercfg /SETACTIVE SCHEME_CURRENT; Refresh-SystemCaches } },

    @{ Id="t06"; Cat="Timers"; Safe=$true; Reboot=$false; Tag="1:1 Raw"
       Title="إلغاء تسارع الماوس في ويندوز (Enhance Pointer Precision)"
       Desc="يضبط MouseSpeed=0 لضمان حركة خطية 1:1 للمؤشر بدون تدخل منحنى التسارع في ويندوز."
       Check={ (Get-Reg "HKCU:\Control Panel\Mouse" "MouseSpeed") -eq "0" }
       Apply={ Set-Str "HKCU:\Control Panel\Mouse" "MouseSpeed" "0"; Set-Str "HKCU:\Control Panel\Mouse" "MouseThreshold1" "0"; Set-Str "HKCU:\Control Panel\Mouse" "MouseThreshold2" "0" }
       Revert={ Set-Str "HKCU:\Control Panel\Mouse" "MouseSpeed" "1"; Set-Str "HKCU:\Control Panel\Mouse" "MouseThreshold1" "6"; Set-Str "HKCU:\Control Panel\Mouse" "MouseThreshold2" "10" } },

    @{ Id="t07"; Cat="Timers"; Safe=$true; Reboot=$true; Tag="4K/8K Buffer"
       Title="توسيع طابور بيانات الإدخال (DataQueueSize = 100)"
       Desc="يضمن عدم تصغير MouseDataQueueSize و KeyboardDataQueueSize لتفادي ضياع حزم 4K/8K."
       Check={ (Get-Reg "HKLM:\SYSTEM\CurrentControlSet\Services\mouclass\Parameters" "MouseDataQueueSize") -eq 100 }
       Apply={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Services\mouclass\Parameters" "MouseDataQueueSize" 100; Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Services\kbdclass\Parameters" "KeyboardDataQueueSize" 100 }
       Revert={ Del-Reg "HKLM:\SYSTEM\CurrentControlSet\Services\mouclass\Parameters" "MouseDataQueueSize"; Del-Reg "HKLM:\SYSTEM\CurrentControlSet\Services\kbdclass\Parameters" "KeyboardDataQueueSize" } },

    @{ Id="t08"; Cat="Timers"; Safe=$true; Reboot=$false; Tag="Clean Boot"
       Title="تعطيل التشغيل السريع (Fast Startup = Off)"
       Desc="يضمن إغلاق نواة النظام وتعريفات USB بالكامل عند Shutdown لمنع تراكم أخطاء الـ Latency."
       Check={ (Get-Reg "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power" "HiberbootEnabled") -eq 0 }
       Apply={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power" "HiberbootEnabled" 0 }
       Revert={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power" "HiberbootEnabled" 1 } },

    @{ Id="g01"; Cat="Display"; Safe=$true; Reboot=$true; Tag="NVIDIA / Reflex"
       Title="تفعيل HAGS (جدولة GPU بالهاردوير)"
       Desc="يفعّل HwSchMode=2 لتقليل تأخير طابور الإطارات ودعم NVIDIA Reflex بشكل مثالي."
       Check={ (Get-Reg "HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" "HwSchMode") -eq 2 }
       Apply={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" "HwSchMode" 2 }
       Revert={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" "HwSchMode" 1 } },

    @{ Id="g02"; Cat="Display"; Safe=$true; Reboot=$false; Tag="Dual Monitor"
       Title="تحسين ألعاب النوافذ (Independent Flip Model)"
       Desc="يسمح لوضع Borderless بتجاوز DWM والعمل بزمن استجابة مطابق للـ Fullscreen الحصري."
       Check={ (Get-Reg "HKCU:\Software\Microsoft\DirectX\UserGpuPreferences" "DirectXUserGlobalSettings") -match "SwapEffectUpgradeEnable=1" }
       Apply={
           $c = Get-Reg "HKCU:\Software\Microsoft\DirectX\UserGpuPreferences" "DirectXUserGlobalSettings"
           $n = if ([string]::IsNullOrEmpty($c)) { "SwapEffectUpgradeEnable=1;" } else { ($c -replace "SwapEffectUpgradeEnable=\d;?", "") + "SwapEffectUpgradeEnable=1;" }
           Set-Str "HKCU:\Software\Microsoft\DirectX\UserGpuPreferences" "DirectXUserGlobalSettings" $n
       }
       Revert={
           $c = Get-Reg "HKCU:\Software\Microsoft\DirectX\UserGpuPreferences" "DirectXUserGlobalSettings"
           if ($c) { Set-Str "HKCU:\Software\Microsoft\DirectX\UserGpuPreferences" "DirectXUserGlobalSettings" ($c -replace "SwapEffectUpgradeEnable=1;?", "SwapEffectUpgradeEnable=0;") }
       } },

    @{ Id="g03"; Cat="Display"; Safe=$false; Reboot=$true; Tag="280Hz+60Hz Test"
       Title="تعطيل MPO (OverlayTestMode = 5)"
       Desc="يعطّل Multiplane Overlay في DWM لحل وميض أو تقطيع الشاشة الثانية 60Hz مع الشاشة الرئيسية."
       Check={ (Get-Reg "HKLM:\SOFTWARE\Microsoft\Windows\Dwm" "OverlayTestMode") -eq 5 }
       Apply={ Set-Dword "HKLM:\SOFTWARE\Microsoft\Windows\Dwm" "OverlayTestMode" 5 }
       Revert={ Del-Reg "HKLM:\SOFTWARE\Microsoft\Windows\Dwm" "OverlayTestMode" } },

    @{ Id="g04"; Cat="Display"; Safe=$true; Reboot=$true; Tag="MMCSS High"
       Title="رفع أولوية GPU و CPU للألعاب (Tasks\Games)"
       Desc="يضبط GPU Priority=8 و Priority=6 و Scheduling Category=High في Multimedia SystemProfile."
       Check={ $p="HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games"; ((Get-Reg $p "GPU Priority") -eq 8) -and ((Get-Reg $p "Priority") -eq 6) }
       Apply={ $p="HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games"; Set-Dword $p "GPU Priority" 8; Set-Dword $p "Priority" 6; Set-Str $p "Scheduling Category" "High"; Set-Str $p "SFIO Priority" "High" }
       Revert={ $p="HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games"; Set-Dword $p "GPU Priority" 8; Set-Dword $p "Priority" 2; Set-Str $p "Scheduling Category" "Medium"; Set-Str $p "SFIO Priority" "Normal" } },

    @{ Id="g05"; Cat="Display"; Safe=$false; Reboot=$false; Tag="FSE Test"
       Title="تعطيل Fullscreen Optimizations عالمياً (FSO Off)"
       Desc="يجبر الألعاب على Fullscreen الحصري القديم بدل FSO. مفيد للاختبار إذا حسيت بتأخير DWM."
       Check={ (Get-Reg "HKCU:\System\GameConfigStore" "GameDVR_DXGIHonorFSEWindowsCompatible") -eq 1 }
       Apply={ Set-Dword "HKCU:\System\GameConfigStore" "GameDVR_DXGIHonorFSEWindowsCompatible" 1 }
       Revert={ Set-Dword "HKCU:\System\GameConfigStore" "GameDVR_DXGIHonorFSEWindowsCompatible" 0 } },

    @{ Id="g06"; Cat="Display"; Safe=$true; Reboot=$false; Tag="NVIDIA Clean"
       Title="تعطيل تتبع NVIDIA Telemetry (FTS)"
       Desc="يوقف جمع بيانات القياس الخلفي من تعريف NVIDIA بدون التأثير على عمل الكرت أو Reflex."
       Check={ (Get-Reg "HKLM:\SOFTWARE\NVIDIA Corporation\Global\FTS" "EnableRID44231") -eq 0 }
       Apply={ $p="HKLM:\SOFTWARE\NVIDIA Corporation\Global\FTS"; Set-Dword $p "EnableRID44231" 0; Set-Dword $p "EnableRID64640" 0; Set-Dword $p "EnableRID66610" 0 }
       Revert={ $p="HKLM:\SOFTWARE\NVIDIA Corporation\Global\FTS"; Del-Reg $p "EnableRID44231"; Del-Reg $p "EnableRID64640"; Del-Reg $p "EnableRID66610" } },

    @{ Id="g07"; Cat="Display"; Safe=$true; Reboot=$true; Tag="GPU Stability"
       Title="رفع مهلة استجابة الكرت (TdrDelay = 8s)"
       Desc="يمنع كراش اللعبة المفاجئ عند ارتفاع ضغط الـ Shaders عبر منح التعريف مهلة 8 ثوانٍ."
       Check={ (Get-Reg "HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" "TdrDelay") -eq 8 }
       Apply={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" "TdrDelay" 8 }
       Revert={ Del-Reg "HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" "TdrDelay" } },

    @{ Id="g08"; Cat="Display"; Safe=$true; Reboot=$true; Tag="DPC Clean"
       Title="تعطيل GPU Energy Tracking Driver"
       Desc="يعطّل تتبع استهلاك طاقة الكرت الخلفي في ويندوز لتخفيف مقاطعات النواة."
       Check={ (Get-Reg "HKLM:\SYSTEM\CurrentControlSet\Services\GpuEnergyDrv" "Start") -eq 4 }
       Apply={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Services\GpuEnergyDrv" "Start" 4 }
       Revert={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Services\GpuEnergyDrv" "Start" 2 } },

    @{ Id="c01"; Cat="CpuMem"; Safe=$true; Reboot=$true; Tag="Boost Lock"
       Title="تعطيل Power Throttling للمعالج"
       Desc="يمنع ويندوز من خفض تردد وتصنيف طاقة العمليات والألعاب التنافسية."
       Check={ (Get-Reg "HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling" "PowerThrottlingOff") -eq 1 }
       Apply={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling" "PowerThrottlingOff" 1 }
       Revert={ Del-Reg "HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling" "PowerThrottlingOff" } },

    @{ Id="c02"; Cat="CpuMem"; Safe=$true; Reboot=$false; Tag="Max Power"
       Title="تفعيل خطة الطاقة Ultimate Performance"
       Desc="يثبت تردد المعالج ويمنع هبوط الفولت أثناء الاشتباكات لتقليل تذبذب الفريمات 1% Low."
       Check={ $script:PowerActiveCache -match "Ultimate Performance|High performance|8c5e7fda|e9a42b02" }
       Apply={
           $l = (powercfg /list 2>$null) -join "`n"
           if ($l -notmatch "e9a42b02-d5df-448d-aa00-03f14749eb61") { powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 | Out-Null }
           $u = (powercfg /list 2>$null) | Where-Object { $_ -match "Ultimate Performance" } | Select-Object -First 1
           if ($u -match "([0-9a-fA-F-]{36})") { powercfg /setactive $Matches[1] } else { powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c }
           Refresh-SystemCaches
       }
       Revert={ powercfg /setactive 381b4222-f694-41f0-9685-ff5bb260df2e; Refresh-SystemCaches } },

    @{ Id="c03"; Cat="CpuMem"; Safe=$true; Reboot=$false; Tag="Zero Parking"
       Title="إلغاء ركن الأنوية (CPU Core Parking = 100%)"
       Desc="يبقي جميع أنوية المعالج نشطة 100% وقت اللعب بدل إطفاء بعضها وتأخير إيقاظها."
       Check={ $script:PowerParkCache -match "Current AC Power Setting Index:\s*0x00000064" }
       Apply={ powercfg /SETACVALUEINDEX SCHEME_CURRENT 54533251-82be-4824-96c1-47b60b740d00 0cc5b647-c1df-4637-891a-dec35c318583 100; powercfg /SETACTIVE SCHEME_CURRENT; Refresh-SystemCaches }
       Revert={ powercfg /SETACVALUEINDEX SCHEME_CURRENT 54533251-82be-4824-96c1-47b60b740d00 0cc5b647-c1df-4637-891a-dec35c318583 10; powercfg /SETACTIVE SCHEME_CURRENT; Refresh-SystemCaches } },

    @{ Id="c04"; Cat="CpuMem"; Safe=$true; Reboot=$false; Tag="NVMe SSD"
       Title="تعطيل SysMain (Superfetch)"
       Desc="على أقراص NVMe السريعة، خدمة SysMain تستهلك الرام والقرص بالخلفية بدون فائدة."
       Check={ $s=$script:SvcCache["SysMain"]; ($null -eq $s -or $s.StartType -eq "Disabled") }
       Apply={ Stop-Service "SysMain" -Force -ErrorAction SilentlyContinue; Set-Service "SysMain" -StartupType Disabled -ErrorAction SilentlyContinue; Refresh-SystemCaches }
       Revert={ Set-Service "SysMain" -StartupType Automatic -ErrorAction SilentlyContinue; Start-Service "SysMain" -ErrorAction SilentlyContinue; Refresh-SystemCaches } },

    @{ Id="c05"; Cat="CpuMem"; Safe=$true; Reboot=$true; Tag="Disk Clean"
       Title="تعطيل Prefetcher (EnablePrefetcher = 0)"
       Desc="يوقف التحميل المسبق العشوائي للملفات على أقراص SSD لتقليل نشاط الخلفية."
       Check={ (Get-Reg "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters" "EnablePrefetcher") -eq 0 }
       Apply={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters" "EnablePrefetcher" 0 }
       Revert={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters" "EnablePrefetcher" 3 } },

    @{ Id="c06"; Cat="CpuMem"; Safe=$true; Reboot=$true; Tag="16GB+ RAM"
       Title="إبقاء نواة النظام بالرام (DisablePagingExecutive = 1)"
       Desc="يمنع نقل ملفات النواة والتعريفات من الرام السريعة إلى القرص."
       Check={ (Get-Reg "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" "DisablePagingExecutive") -eq 1 }
       Apply={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" "DisablePagingExecutive" 1 }
       Revert={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" "DisablePagingExecutive" 0 } },

    @{ Id="c07"; Cat="CpuMem"; Safe=$true; Reboot=$true; Tag="Low Threads"
       Title="ضبط SvcHostSplitThreshold حسب حجم الرام"
       Desc="يدمج خدمات Windows المتشابهة في عمليات أقل لتقليل عدد الـ Threads بالخلفية."
       Check={ (Get-Reg "HKLM:\SYSTEM\CurrentControlSet\Control" "SvcHostSplitThresholdInKB") -ge 16000000 }
       Apply={ $kb=[int]((Get-CimInstance Win32_OperatingSystem).TotalVisibleMemorySize); Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control" "SvcHostSplitThresholdInKB" $kb }
       Revert={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control" "SvcHostSplitThresholdInKB" 3670016 } },

    @{ Id="n01"; Cat="Network"; Safe=$true; Reboot=$true; Tag="Online Core"
       Title="إلغاء تقنين حزم الشبكة (NetworkThrottlingIndex)"
       Desc="يضبط القيمة على 0xFFFFFFFF لإلغاء حد ويندوز (10 حزم/مللي ثانية) أثناء اللعب."
       Check={ $v=Get-Reg "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" "NetworkThrottlingIndex"; ($v -eq -1 -or $v -eq 4294967295 -or $v -eq 0xFFFFFFFF) }
       Apply={ Set-Dword "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" "NetworkThrottlingIndex" 0xFFFFFFFF }
       Revert={ Set-Dword "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" "NetworkThrottlingIndex" 10 } },

    @{ Id="n02"; Cat="Network"; Safe=$true; Reboot=$true; Tag="MMCSS"
       Title="تخصيص 90% من المعالج للألعاب (SystemResponsiveness = 10)"
       Desc="يخفض النسبة المحجوزة للخلفية من 20% إلى 10% بدون التأثير على صوت USB."
       Check={ $v=Get-Reg "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" "SystemResponsiveness"; ($v -eq 10 -or $v -eq 0) }
       Apply={ Set-Dword "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" "SystemResponsiveness" 10 }
       Revert={ Set-Dword "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" "SystemResponsiveness" 20 } },

    @{ Id="n03"; Cat="Network"; Safe=$true; Reboot=$false; Tag="Ping Shield"
       Title="إيقاف مشاركة التحديثات بالخلفية (Delivery Optimization)"
       Desc="يمنع ويندوز من سحب الـ Upload/Download لنشر تحديثات P2P أثناء الجيم."
       Check={ (Get-Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization" "DODownloadMode") -eq 0 }
       Apply={ Set-Dword "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization" "DODownloadMode" 0 }
       Revert={ Del-Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization" "DODownloadMode" } },

    @{ Id="n04"; Cat="Network"; Safe=$true; Reboot=$true; Tag="TcpNoDelay"
       Title="تعطيل Nagle's Algorithm (إرسال فوري للحزم)"
       Desc="يفعّل TcpAckFrequency=1 و TCPNoDelay=1 على كرت الشبكة النشط لتقليل تأخير تجميع الحزم."
       Check={ $g=Get-NetInterfaceGuids|Select-Object -First 1; if($g){((Get-Reg $g "TCPNoDelay") -eq 1) -and ((Get-Reg $g "TcpAckFrequency") -eq 1)}else{$false} }
       Apply={ foreach ($g in (Get-NetInterfaceGuids)) { Set-Dword $g "TCPNoDelay" 1; Set-Dword $g "TcpAckFrequency" 1 } }
       Revert={ foreach ($g in (Get-NetInterfaceGuids)) { Del-Reg $g "TCPNoDelay"; Del-Reg $g "TcpAckFrequency" } } },

    @{ Id="n05"; Cat="Network"; Safe=$true; Reboot=$false; Tag="Netsh TCP"
       Title="ضبط AutoTuning على Normal (توازن السرعة والثبات)"
       Desc="يعيد ضبط Windows TCP Auto-Tuning إلى Normal لتوازن استقرار الباكت وسرعة التحميل."
       Check={ ((netsh int tcp show global 2>$null) -join "`n") -match "Receive Window Auto-Tuning Level\s*:\s*normal" }
       Apply={ netsh int tcp set global autotuninglevel=normal 2>$null | Out-Null }
       Revert={ netsh int tcp set global autotuninglevel=disabled 2>$null | Out-Null } },

    @{ Id="n06"; Cat="Network"; Safe=$true; Reboot=$false; Tag="Ethernet"
       Title="تعطيل توفير الطاقة على كرت الشبكة (EEE / Green Ethernet)"
       Desc="يمنع منفذ الشبكة من الدخول في وضع توفير الطاقة أو تقليل سرعة الربط أثناء اللعب."
       Check={ (Get-NetAdapterAdvancedProperty -Name "*" -DisplayName "*Energy*" -ErrorAction SilentlyContinue | Where-Object { $_.DisplayValue -eq "Disabled" }).Count -gt 0 }
       Apply={ Get-NetAdapter -Physical -ErrorAction SilentlyContinue | ForEach-Object { Disable-NetAdapterPowerManagement -Name $_.Name -ErrorAction SilentlyContinue; Set-NetAdapterAdvancedProperty -Name $_.Name -DisplayName "*Energy-Efficient*" -DisplayValue "Disabled" -ErrorAction SilentlyContinue; Set-NetAdapterAdvancedProperty -Name $_.Name -DisplayName "*Green*" -DisplayValue "Disabled" -ErrorAction SilentlyContinue } }
       Revert={ Get-NetAdapter -Physical -ErrorAction SilentlyContinue | ForEach-Object { Enable-NetAdapterPowerManagement -Name $_.Name -ErrorAction SilentlyContinue; Set-NetAdapterAdvancedProperty -Name $_.Name -DisplayName "*Energy-Efficient*" -DisplayValue "Enabled" -ErrorAction SilentlyContinue } } },

    @{ Id="n07"; Cat="Network"; Safe=$true; Reboot=$true; Tag="Port Range"
       Title="تحديد MaxUserPort إلى 65534 (منع اختناق المنافذ)"
       Desc="يوسع نطاق منافذ الشبكة المؤقتة في ويندوز لتفادي تأخير فتح الاتصالات."
       Check={ (Get-Reg "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters" "MaxUserPort") -eq 65534 }
       Apply={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters" "MaxUserPort" 65534 }
       Revert={ Del-Reg "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters" "MaxUserPort" } },

    @{ Id="s01"; Cat="Services"; Safe=$true; Reboot=$false; Tag="GPU/CPU Free"
       Title="تعطيل Game DVR والتسجيل الخلفي"
       Desc="يغلق التسجيل الخلفي لـ Xbox Game Bar لتوفير 1–3% معالج ومنع تداخل الـ Encoder."
       Check={ ((Get-Reg "HKCU:\System\GameConfigStore" "GameDVR_Enabled") -eq 0) -and ((Get-Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR" "AllowGameDVR") -eq 0) }
       Apply={ Set-Dword "HKCU:\System\GameConfigStore" "GameDVR_Enabled" 0; Set-Dword "HKCU:\System\GameConfigStore" "GameDVR_FSEBehaviorMode" 2; Set-Dword "HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR" "AllowGameDVR" 0; Set-Dword "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\GameDVR" "AppCaptureEnabled" 0 }
       Revert={ Set-Dword "HKCU:\System\GameConfigStore" "GameDVR_Enabled" 1; Del-Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR" "AllowGameDVR"; Set-Dword "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\GameDVR" "AppCaptureEnabled" 1 } },

    @{ Id="s02"; Cat="Services"; Safe=$true; Reboot=$false; Tag="No Overlay"
       Title="تعطيل Xbox Game Bar Overlay بالكامل"
       Desc="يمنع تشغيل GameBarPresenceWriter.exe في الخلفية أو فتح الواجهة بالخطأ."
       Check={ (Get-Reg "HKCU:\SOFTWARE\Microsoft\GameBar" "UseNexusForGameBarEnabled") -eq 0 }
       Apply={ Set-Dword "HKCU:\SOFTWARE\Microsoft\GameBar" "UseNexusForGameBarEnabled" 0; Set-Dword "HKCU:\SOFTWARE\Microsoft\GameBar" "ShowStartupPanel" 0 }
       Revert={ Set-Dword "HKCU:\SOFTWARE\Microsoft\GameBar" "UseNexusForGameBarEnabled" 1; Set-Dword "HKCU:\SOFTWARE\Microsoft\GameBar" "ShowStartupPanel" 1 } },

    @{ Id="s03"; Cat="Services"; Safe=$true; Reboot=$false; Tag="Telemetry"
       Title="تعطيل خدمة DiagTrack (جمع البيانات)"
       Desc="يوقف ويعطل خدمة جمع البيانات التشخيصية التي تسبب قفزات CPU/Disk مفاجئة."
       Check={ $s=$script:SvcCache["DiagTrack"]; ($null -eq $s -or ($s.StartType -eq "Disabled" -and $s.Status -eq "Stopped")) }
       Apply={ Stop-Service "DiagTrack" -Force -ErrorAction SilentlyContinue; Set-Service "DiagTrack" -StartupType Disabled -ErrorAction SilentlyContinue; Refresh-SystemCaches }
       Revert={ Set-Service "DiagTrack" -StartupType Automatic -ErrorAction SilentlyContinue; Start-Service "DiagTrack" -ErrorAction SilentlyContinue; Refresh-SystemCaches } },

    @{ Id="s04"; Cat="Services"; Safe=$true; Reboot=$false; Tag="Telemetry"
       Title="تعطيل خدمة dmwappushservice (WAP Push)"
       Desc="خدمة تشخيص وتتبع إضافية تعمل في الخلفية بدون أي فائدة للألعاب."
       Check={ $s=$script:SvcCache["dmwappushservice"]; ($null -eq $s -or $s.StartType -eq "Disabled") }
       Apply={ Stop-Service "dmwappushservice" -Force -ErrorAction SilentlyContinue; Set-Service "dmwappushservice" -StartupType Disabled -ErrorAction SilentlyContinue; Refresh-SystemCaches }
       Revert={ Set-Service "dmwappushservice" -StartupType Manual -ErrorAction SilentlyContinue; Refresh-SystemCaches } },

    @{ Id="s05"; Cat="Services"; Safe=$true; Reboot=$false; Tag="SSD Clean"
       Title="إيقاف فهرسة البحث الخلفية (Windows Search)"
       Desc="يمنع WSearch من فهرسة الملفات على القرص أثناء اللعب."
       Check={ $s=$script:SvcCache["WSearch"]; ($null -eq $s -or $s.StartType -eq "Disabled") }
       Apply={ Stop-Service "WSearch" -Force -ErrorAction SilentlyContinue; Set-Service "WSearch" -StartupType Disabled -ErrorAction SilentlyContinue; Refresh-SystemCaches }
       Revert={ Set-Service "WSearch" -StartupType Automatic -ErrorAction SilentlyContinue; Start-Service "WSearch" -ErrorAction SilentlyContinue; Refresh-SystemCaches } },

    @{ Id="s06"; Cat="Services"; Safe=$true; Reboot=$false; Tag="Debloat"
       Title="تعطيل تشغيل تطبيقات UWP في الخلفية"
       Desc="يمنع تطبيقات ويندوز مثل الطقس والصور والمتجر من العمل في الخلفية وقت الجيم."
       Check={ (Get-Reg "HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications" "GlobalUserDisabled") -eq 1 }
       Apply={ Set-Dword "HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications" "GlobalUserDisabled" 1 }
       Revert={ Set-Dword "HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications" "GlobalUserDisabled" 0 } },

    @{ Id="s07"; Cat="Services"; Safe=$true; Reboot=$false; Tag="Start Menu"
       Title="تعطيل بحث الويب و Bing في قائمة ابدأ"
       Desc="يجعل البحث في ويندوز محلياً وفورياً بدون إرسال استعلامات بالخلفية للإنترنت."
       Check={ (Get-Reg "HKCU:\Software\Policies\Microsoft\Windows\Explorer" "DisableSearchBoxSuggestions") -eq 1 }
       Apply={ Set-Dword "HKCU:\Software\Policies\Microsoft\Windows\Explorer" "DisableSearchBoxSuggestions" 1 }
       Revert={ Del-Reg "HKCU:\Software\Policies\Microsoft\Windows\Explorer" "DisableSearchBoxSuggestions" } },

    @{ Id="s08"; Cat="Services"; Safe=$true; Reboot=$false; Tag="Debloat"
       Title="تعطيل اقتراحات وتثبيت تطبيقات ويندوز التلقائي"
       Desc="يمنع نظام Windows Consumer Features من تنزيل ألعاب وتطبيقات إعلانية تلقائياً."
       Check={ (Get-Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent" "DisableWindowsConsumerFeatures") -eq 1 }
       Apply={ Set-Dword "HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent" "DisableWindowsConsumerFeatures" 1 }
       Revert={ Del-Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent" "DisableWindowsConsumerFeatures" } },

    @{ Id="s09"; Cat="Services"; Safe=$true; Reboot=$false; Tag="Clean OS"
       Title="تعطيل المساعدة عن بُعد (Remote Assistance)"
       Desc="يغلق خدمة Remote Assistance غير المستخدمة في أجهزة الألعاب."
       Check={ (Get-Reg "HKLM:\SYSTEM\CurrentControlSet\Control\Remote Assistance" "fAllowToGetHelp") -eq 0 }
       Apply={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control\Remote Assistance" "fAllowToGetHelp" 0 }
       Revert={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control\Remote Assistance" "fAllowToGetHelp" 1 } },

    @{ Id="s10"; Cat="Services"; Safe=$true; Reboot=$false; Tag="Crash Free"
       Title="تعطيل خدمة تقارير أخطاء ويندوز (WerSvc)"
       Desc="يمنع جمع وإرسال تقارير الأخطاء الكبيرة في الخلفية عند إغلاق أي برنامج."
       Check={ $s=$script:SvcCache["WerSvc"]; ($null -eq $s -or $s.StartType -eq "Disabled") }
       Apply={ Stop-Service "WerSvc" -Force -ErrorAction SilentlyContinue; Set-Service "WerSvc" -StartupType Disabled -ErrorAction SilentlyContinue; Refresh-SystemCaches }
       Revert={ Set-Service "WerSvc" -StartupType Manual -ErrorAction SilentlyContinue; Refresh-SystemCaches } },

    @{ Id="a01"; Cat="Safety"; Safe=$false; Reboot=$true; Tag="تحذير: +2–8% FPS"
       Title="تعطيل VBS / Memory Integrity (Core Isolation)"
       Desc="يرفع الأداء ويقلل تأخير الذاكرة، لكنه يقلل الحماية الأمنية وقد تطلبه بعض ألعاب Anti-Cheat."
       Check={ (Get-Reg "HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard" "EnableVirtualizationBasedSecurity") -eq 0 }
       Apply={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard" "EnableVirtualizationBasedSecurity" 0; Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity" "Enabled" 0 }
       Revert={ Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard" "EnableVirtualizationBasedSecurity" 1; Set-Dword "HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity" "Enabled" 1 } },

    @{ Id="a02"; Cat="Safety"; Safe=$false; Reboot=$true; Tag="تحذير: +5–10% CPU"
       Title="تعطيل تخفيفات Spectre / Meltdown للمعالج"
       Desc="يلغي ترقيعات الأمان القديمة للمعالج لرفع سرعة الاستجابة، لكنه خيار متقدم يقلل العزل الأمني."
       Check={ (Get-Reg "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" "FeatureSettingsOverride") -eq 3 }
       Apply={ $p="HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management"; Set-Dword $p "FeatureSettingsOverride" 3; Set-Dword $p "FeatureSettingsOverrideMask" 3 }
       Revert={ $p="HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management"; Del-Reg $p "FeatureSettingsOverride"; Del-Reg $p "FeatureSettingsOverrideMask" } },

    @{ Id="a03"; Cat="Safety"; Safe=$true; Reboot=$false; Tag="Driver Shield"
       Title="منع Windows Update من تغيير تعريف كرت الشاشة"
       Desc="يمنع ويندوز من استبدال تعريف NVIDIA/AMD النظيف بتعريف قديم تلقائياً."
       Check={ (Get-Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" "ExcludeWUDriversInQualityUpdate") -eq 1 }
       Apply={ Set-Dword "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" "ExcludeWUDriversInQualityUpdate" 1 }
       Revert={ Del-Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" "ExcludeWUDriversInQualityUpdate" } },

    @{ Id="a04"; Cat="Safety"; Safe=$true; Reboot=$false; Tag="Zero Bloat"
       Title="تعطيل التحديث التلقائي لتطبيقات Microsoft Store"
       Desc="يمنع المتجر من سحب الباندويث وتحديث التطبيقات أثناء اللعب الأونلاين."
       Check={ (Get-Reg "HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore" "AutoDownload") -eq 2 }
       Apply={ Set-Dword "HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore" "AutoDownload" 2 }
       Revert={ Del-Reg "HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore" "AutoDownload" } }
)

# --- Handcrafted Frameless Esports XAML with Native Storyboard Animations ---
[xml]$XAML = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="IGAME NEON HUD v2.2"
        Height="820" Width="1240" MinHeight="680" MinWidth="980"
        WindowStartupLocation="CenterScreen" WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        Foreground="#E2E8F0" FlowDirection="RightToLeft" FontFamily="Segoe UI">

    <WindowChrome.WindowChrome>
        <WindowChrome CaptionHeight="42" ResizeBorderThickness="6" GlassFrameThickness="0" CornerRadius="14"/>
    </WindowChrome.WindowChrome>

    <Window.Resources>
        <!-- Animated Tactile Neon Toggle Switch -->
        <Style x:Key="NeonToggle" TargetType="CheckBox">
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="CheckBox">
                        <Border x:Name="Track" Width="58" Height="28" CornerRadius="14" Background="#161B26" BorderBrush="#283144" BorderThickness="1.2">
                            <Ellipse x:Name="Thumb" Width="20" Height="20" Fill="#64748B" HorizontalAlignment="Left" Margin="3.5,0,3.5,0">
                                <Ellipse.RenderTransform>
                                    <TranslateTransform x:Name="ThumbSlide" X="0"/>
                                </Ellipse.RenderTransform>
                            </Ellipse>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsChecked" Value="True">
                                <Trigger.EnterActions>
                                    <BeginStoryboard>
                                        <Storyboard>
                                            <DoubleAnimation Storyboard.TargetName="ThumbSlide" Storyboard.TargetProperty="X" To="29" Duration="0:0:0.18">
                                                <DoubleAnimation.EasingFunction><CubicEase EasingMode="EaseOut"/></DoubleAnimation.EasingFunction>
                                            </DoubleAnimation>
                                            <ColorAnimation Storyboard.TargetName="Track" Storyboard.TargetProperty="(Border.Background).(SolidColorBrush.Color)" To="#881337" Duration="0:0:0.18"/>
                                            <ColorAnimation Storyboard.TargetName="Track" Storyboard.TargetProperty="(Border.BorderBrush).(SolidColorBrush.Color)" To="#FB7185" Duration="0:0:0.18"/>
                                            <ColorAnimation Storyboard.TargetName="Thumb" Storyboard.TargetProperty="(Shape.Fill).(SolidColorBrush.Color)" To="#FFF1F2" Duration="0:0:0.18"/>
                                        </Storyboard>
                                    </BeginStoryboard>
                                </Trigger.EnterActions>
                                <Trigger.ExitActions>
                                    <BeginStoryboard>
                                        <Storyboard>
                                            <DoubleAnimation Storyboard.TargetName="ThumbSlide" Storyboard.TargetProperty="X" To="0" Duration="0:0:0.18">
                                                <DoubleAnimation.EasingFunction><CubicEase EasingMode="EaseOut"/></DoubleAnimation.EasingFunction>
                                            </DoubleAnimation>
                                            <ColorAnimation Storyboard.TargetName="Track" Storyboard.TargetProperty="(Border.Background).(SolidColorBrush.Color)" To="#161B26" Duration="0:0:0.18"/>
                                            <ColorAnimation Storyboard.TargetName="Track" Storyboard.TargetProperty="(Border.BorderBrush).(SolidColorBrush.Color)" To="#283144" Duration="0:0:0.18"/>
                                            <ColorAnimation Storyboard.TargetName="Thumb" Storyboard.TargetProperty="(Shape.Fill).(SolidColorBrush.Color)" To="#64748B" Duration="0:0:0.18"/>
                                        </Storyboard>
                                    </BeginStoryboard>
                                </Trigger.ExitActions>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Sidebar Nav Button with Smooth Hover -->
        <Style x:Key="NavBtn" TargetType="Button">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Foreground" Value="#94A3B8"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Padding" Value="12,9.5"/>
            <Setter Property="Margin" Value="0,0,0,4"/>
            <Setter Property="HorizontalContentAlignment" Value="Left"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" BorderBrush="Transparent" BorderThickness="1" CornerRadius="9" Padding="{TemplateBinding Padding}">
                            <ContentPresenter/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#141A28"/>
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#243047"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Window Caption Button -->
        <Style x:Key="WinBtn" TargetType="Button">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Foreground" Value="#94A3B8"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Width" Value="38"/>
            <Setter Property="Height" Value="32"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="WindowChrome.IsHitTestVisibleInChrome" Value="True"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" CornerRadius="6">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#1E2536"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
    </Window.Resources>

    <!-- Outer Rounded Frame -->
    <Border Background="#080A0F" BorderBrush="#1F293D" BorderThickness="1.2" CornerRadius="14" ClipToBounds="True">
        <Grid>
            <Grid.RowDefinitions>
                <RowDefinition Height="42"/>
                <RowDefinition Height="*"/>
            </Grid.RowDefinitions>

            <!-- CUSTOM FRAMELESS TITLEBAR -->
            <Border Grid.Row="0" Background="#0B0E15" BorderBrush="#182030" BorderThickness="0,0,0,1" Padding="14,0">
                <Grid>
                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                        <Border Width="8" Height="8" CornerRadius="4" Background="#F43F5E" Margin="0,0,8,0"/>
                        <TextBlock Text="IGAME NEON HUD" FontSize="12" FontWeight="Bold" Foreground="#E2E8F0"/>
                        <TextBlock Text="  •  v2.2.0 PRO" FontSize="11" FontWeight="SemiBold" Foreground="#38BDF8"/>
                    </StackPanel>
                    <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
                        <Button x:Name="BtnMin" Style="{StaticResource WinBtn}" Content="─" FontSize="11"/>
                        <Button x:Name="BtnMax" Style="{StaticResource WinBtn}" Content="□" FontSize="12"/>
                        <Button x:Name="BtnClose" Style="{StaticResource WinBtn}" Content="✕" FontSize="12" Foreground="#FB7185"/>
                    </StackPanel>
                </Grid>
            </Border>

            <!-- BODY -->
            <Grid Grid.Row="1">
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="265"/>
                    <ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>

                <!-- SIDEBAR -->
                <Border Grid.Column="0" Background="#0C1018" BorderBrush="#192132" BorderThickness="0,0,1,0" Padding="16">
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                            <RowDefinition Height="Auto"/>
                        </Grid.RowDefinitions>

                        <!-- Emblem -->
                        <Border Grid.Row="0" Background="#111622" BorderBrush="#232D42" BorderThickness="1" CornerRadius="12" Padding="12" Margin="0,2,0,16">
                            <StackPanel Orientation="Horizontal">
                                <Grid Width="38" Height="38" Margin="0,0,10,0">
                                    <Path Data="M19,2 L34,10 L34,28 L19,36 L4,28 L4,10 Z" Fill="#1A1020" Stroke="#F43F5E" StrokeThickness="1.5"/>
                                    <Path Data="M21,8 L12,20 H19 L17,30 L26,18 H19 Z" Fill="#38BDF8"/>
                                </Grid>
                                <StackPanel VerticalAlignment="Center">
                                    <TextBlock Text="IGAME NEON" FontSize="16.5" FontWeight="Black" Foreground="#F8FAFC"/>
                                    <TextBlock Text="ESPORTS UTILITY" FontSize="9.5" FontWeight="Bold" Foreground="#38BDF8"/>
                                </StackPanel>
                            </StackPanel>
                        </Border>

                        <!-- Nav Menu -->
                        <StackPanel Grid.Row="1">
                            <Button x:Name="NavHome" Style="{StaticResource NavBtn}">
                                <StackPanel Orientation="Horizontal">
                                    <Path Data="M12,2 L21,7 V17 L12,22 L3,17 V7 Z M12,7 L17,10 V14 L12,17 L7,14 V10 Z" Stroke="#38BDF8" StrokeThickness="1.7" Width="17" Height="17" Stretch="Uniform" Margin="0,0,10,0"/>
                                    <TextBlock Text="مركز القيادة (HUD)" FontSize="13" FontWeight="SemiBold"/>
                                </StackPanel>
                            </Button>
                            <Button x:Name="NavAll" Style="{StaticResource NavBtn}">
                                <StackPanel Orientation="Horizontal">
                                    <Path Data="M3,5 H9 V11 H3 Z M13,6 H21 M13,10 H18 M3,14 H9 V20 H3 Z M13,15 H21 M13,19 H18" Stroke="#FB7185" StrokeThickness="1.7" Width="17" Height="17" Stretch="Uniform" Margin="0,0,10,0"/>
                                    <TextBlock Text="جميع التويكات (44)" FontSize="13" FontWeight="SemiBold"/>
                                </StackPanel>
                            </Button>
                            <Button x:Name="NavTimers" Style="{StaticResource NavBtn}">
                                <StackPanel Orientation="Horizontal">
                                    <Path Data="M12,2 V5 M12,19 V22 M2,12 H5 M19,12 H22 M12,7 A5,5 0 1,0 17,12 L12,12 Z" Stroke="#38BDF8" StrokeThickness="1.7" Width="17" Height="17" Stretch="Uniform" Margin="0,0,10,0"/>
                                    <TextBlock Text="الإنبوت والمؤقتات (8)" FontSize="13" FontWeight="SemiBold"/>
                                </StackPanel>
                            </Button>
                            <Button x:Name="NavDisplay" Style="{StaticResource NavBtn}">
                                <StackPanel Orientation="Horizontal">
                                    <Path Data="M3,5 L21,5 L21,16 L15,16 L17,20 H7 L9,16 L3,16 Z M7,9 H13 M7,12 H17" Stroke="#FB7185" StrokeThickness="1.7" Width="17" Height="17" Stretch="Uniform" Margin="0,0,10,0"/>
                                    <TextBlock Text="الشاشة والكرت (8)" FontSize="13" FontWeight="SemiBold"/>
                                </StackPanel>
                            </Button>
                            <Button x:Name="NavCpuMem" Style="{StaticResource NavBtn}">
                                <StackPanel Orientation="Horizontal">
                                    <Path Data="M7,7 H17 V17 H7 Z M10,10 H14 V14 H10 Z M9,2 V5 M15,2 V5 M9,19 V22 M15,19 V22 M2,9 H5 M2,15 H5 M19,9 H22 M19,15 H22" Stroke="#38BDF8" StrokeThickness="1.7" Width="17" Height="17" Stretch="Uniform" Margin="0,0,10,0"/>
                                    <TextBlock Text="المعالج والرام (7)" FontSize="13" FontWeight="SemiBold"/>
                                </StackPanel>
                            </Button>
                            <Button x:Name="NavNetwork" Style="{StaticResource NavBtn}">
                                <StackPanel Orientation="Horizontal">
                                    <Path Data="M2,12 C5,7 19,7 22,12 M5,15 C8,11 16,11 19,15 M9,18 C11,16 13,16 15,18 M12,21 A1,1 0 1,0 12,20.9" Stroke="#FB7185" StrokeThickness="1.7" Width="17" Height="17" Stretch="Uniform" Margin="0,0,10,0"/>
                                    <TextBlock Text="الشبكة والأونلاين (7)" FontSize="13" FontWeight="SemiBold"/>
                                </StackPanel>
                            </Button>
                            <Button x:Name="NavServices" Style="{StaticResource NavBtn}">
                                <StackPanel Orientation="Horizontal">
                                    <Path Data="M4,7 H20 M4,12 H15 M4,17 H11 M18,14 L21,17 L18,20" Stroke="#38BDF8" StrokeThickness="1.7" Width="17" Height="17" Stretch="Uniform" Margin="0,0,10,0"/>
                                    <TextBlock Text="الخدمات والخلفية (10)" FontSize="13" FontWeight="SemiBold"/>
                                </StackPanel>
                            </Button>
                            <Button x:Name="NavGames" Style="{StaticResource NavBtn}">
                                <StackPanel Orientation="Horizontal">
                                    <Path Data="M6,9 H18 L21,17 C21,19 19,20 17,19 L14,16 H10 L7,19 C5,20 3,19 3,17 Z M7,13 H10 M8.5,11.5 V14.5 M15,12 A1,1 0 1,0 15,11.9 M17,14 A1,1 0 1,0 17,13.9" Stroke="#A855F7" StrokeThickness="1.7" Width="17" Height="17" Stretch="Uniform" Margin="0,0,10,0"/>
                                    <TextBlock Text="بروفايلات الألعاب (CoD/ARC)" FontSize="13" FontWeight="SemiBold"/>
                                </StackPanel>
                            </Button>
                            <Button x:Name="NavSafety" Style="{StaticResource NavBtn}">
                                <StackPanel Orientation="Horizontal">
                                    <Path Data="M12,2 L4,5 V11 C4,16.5 7.4,21.4 12,23 C16.6,21.4 20,16.5 20,11 V5 Z M12,8 V13 M12,16 V16.5" Stroke="#F59E0B" StrokeThickness="1.7" Width="17" Height="17" Stretch="Uniform" Margin="0,0,10,0"/>
                                    <TextBlock Text="الأمان والتحديثات (4)" FontSize="13" FontWeight="SemiBold"/>
                                </StackPanel>
                            </Button>
                            <Button x:Name="NavUpdate" Style="{StaticResource NavBtn}">
                                <StackPanel Orientation="Horizontal">
                                    <Path Data="M12,3 V13 M8,9 L12,13 L16,9 M4,17 V19 A2,2 0 0,0 6,21 H18 A2,2 0 0,0 20,19 V17" Stroke="#10B981" StrokeThickness="1.7" Width="17" Height="17" Stretch="Uniform" Margin="0,0,10,0"/>
                                    <TextBlock Text="التحديث التلقائي (Updater)" FontSize="13" FontWeight="SemiBold"/>
                                </StackPanel>
                            </Button>
                        </StackPanel>

                        <StackPanel Grid.Row="2">
                            <Button x:Name="BtnRestorePoint" Content="إنشاء نقطة استعادة (Backup)" Background="#121826" Foreground="#38BDF8" BorderBrush="#22304A" BorderThickness="1" Padding="10,9" Margin="0,0,0,7" FontWeight="SemiBold" Cursor="Hand"/>
                            <Button x:Name="BtnRefresh" Content="تحديث الحالة ↻" Background="#111622" Foreground="#CBD5E1" BorderBrush="#1F2738" BorderThickness="1" Padding="10,8" Cursor="Hand"/>
                        </StackPanel>
                    </Grid>
                </Border>

                <!-- MAIN CONTENT -->
                <Grid Grid.Column="1" Margin="22,18,22,18">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>

                    <!-- Header + Animated Score Bar -->
                    <Grid Grid.Row="0" Margin="0,0,0,12">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>
                        <StackPanel Grid.Column="0">
                            <TextBlock x:Name="PageTitle" Text="مركز القيادة" FontSize="22" FontWeight="Bold" Foreground="#F8FAFC"/>
                            <TextBlock x:Name="PageSubtitle" Text="واجهة احترافية مع أنيميشن انتقال سلس" FontSize="12.5" Foreground="#94A3B8" Margin="0,3,0,0"/>
                        </StackPanel>
                        <Border Grid.Column="1" Background="#111622" BorderBrush="#263147" BorderThickness="1" CornerRadius="10" Padding="14,8" VerticalAlignment="Center">
                            <StackPanel>
                                <StackPanel Orientation="Horizontal" Margin="0,0,0,5">
                                    <TextBlock Text="نسبة التحسين:" FontSize="12" Foreground="#94A3B8" VerticalAlignment="Center" Margin="0,0,8,0"/>
                                    <TextBlock x:Name="ScoreBadge" Text="0%" FontSize="14.5" FontWeight="Black" Foreground="#38BDF8" VerticalAlignment="Center"/>
                                </StackPanel>
                                <Border Width="150" Height="5" CornerRadius="2.5" Background="#1E2536" HorizontalAlignment="Left">
                                    <Border x:Name="ScoreBarFill" Width="0" Height="5" CornerRadius="2.5" HorizontalAlignment="Left" Background="#38BDF8"/>
                                </Border>
                            </StackPanel>
                        </Border>
                    </Grid>

                    <!-- Search -->
                    <Border Grid.Row="1" Background="#0F141F" BorderBrush="#1D2638" BorderThickness="1" CornerRadius="9" Padding="10,6" Margin="0,0,0,14">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="Auto"/>
                                <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>
                            <TextBlock Text="🔍 بحث فوري:" Foreground="#64748B" FontSize="12.5" VerticalAlignment="Center" Margin="0,0,10,0"/>
                            <TextBox x:Name="SearchBox" Grid.Column="1" Background="Transparent" Foreground="#F1F5F9" BorderThickness="0" FontSize="13" VerticalAlignment="Center" CaretBrush="#38BDF8"/>
                        </Grid>
                    </Border>

                    <!-- Animated Page Container -->
                    <ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto" Padding="0,0,6,0" PanningMode="VerticalOnly">
                        <StackPanel x:Name="MainContainer" Opacity="1">
                            <StackPanel.RenderTransform>
                                <TranslateTransform x:Name="ContainerSlide" Y="0"/>
                            </StackPanel.RenderTransform>
                        </StackPanel>
                    </ScrollViewer>

                    <!-- Footer -->
                    <Border Grid.Row="3" Background="#0C1018" BorderBrush="#1A2233" BorderThickness="1" CornerRadius="8" Padding="12,8" Margin="0,12,0,0">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <TextBlock x:Name="StatusText" Grid.Column="0" Text="جاهز — IGAME NEON HUD v2.2.0." Foreground="#94A3B8" FontSize="12" VerticalAlignment="Center"/>
                            <TextBlock Text="github.com/IIGAME15II/igame-neon" Grid.Column="1" Foreground="#64748B" FontSize="11" VerticalAlignment="Center"/>
                        </Grid>
                    </Border>
                </Grid>
            </Grid>
        </Grid>
    </Border>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader $XAML
$Window = [Windows.Markup.XamlReader]::Load($reader)

$MainContainer = $Window.FindName("MainContainer")
$ContainerSlide = $Window.FindName("ContainerSlide")
$PageTitle = $Window.FindName("PageTitle")
$PageSubtitle = $Window.FindName("PageSubtitle")
$ScoreBadge = $Window.FindName("ScoreBadge")
$ScoreBarFill = $Window.FindName("ScoreBarFill")
$StatusText = $Window.FindName("StatusText")
$SearchBox = $Window.FindName("SearchBox")
$BtnRestorePoint = $Window.FindName("BtnRestorePoint")
$BtnRefresh = $Window.FindName("BtnRefresh")
($Window.FindName("NavAll").Content.Children | Select-Object -Last 1).Text = "جميع التويكات ($($Tweaks.Count))"

# Window Chrome Buttons
$Window.FindName("BtnMin").Add_Click({ $Window.WindowState = "Minimized" })
$Window.FindName("BtnMax").Add_Click({
    if ($Window.WindowState -eq "Maximized") { $Window.WindowState = "Normal" } else { $Window.WindowState = "Maximized" }
})
$Window.FindName("BtnClose").Add_Click({ $Window.Close() })

$script:ActivePage = "Home"
$script:CachedCpuName = "جاري القراءة..."
$script:CachedGpuName = "جاري القراءة..."
$script:CachedRamTotal = "--"
$script:CachedCores = 8

function New-Brush($Hex) {
    $bc = New-Object System.Windows.Media.BrushConverter
    return $bc.ConvertFromString($Hex)
}

function Play-PageTransition {
    $ease = New-Object System.Windows.Media.Animation.CubicEase
    $ease.EasingMode = "EaseOut"

    $fade = New-Object System.Windows.Media.Animation.DoubleAnimation
    $fade.From = 0.0; $fade.To = 1.0
    $fade.Duration = [TimeSpan]::FromMilliseconds(180)
    $fade.EasingFunction = $ease

    $slide = New-Object System.Windows.Media.Animation.DoubleAnimation
    $slide.From = 14.0; $slide.To = 0.0
    $slide.Duration = [TimeSpan]::FromMilliseconds(200)
    $slide.EasingFunction = $ease

    $MainContainer.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $fade)
    $ContainerSlide.BeginAnimation([System.Windows.Media.TranslateTransform]::YProperty, $slide)
}

function Update-Score {
    $safe = $Tweaks | Where-Object { $_.Safe }
    $on = 0
    foreach ($t in $safe) { if (& $t.Check) { $on++ } }
    $pct = [math]::Round(($on / $safe.Count) * 100, 0)
    $ScoreBadge.Text = "$pct% ($on/$($safe.Count))"

    $targetWidth = [double](($pct / 100.0) * 150.0)
    $ease = New-Object System.Windows.Media.Animation.CubicEase; $ease.EasingMode = "EaseOut"
    $barAnim = New-Object System.Windows.Media.Animation.DoubleAnimation
    $barAnim.To = $targetWidth; $barAnim.Duration = [TimeSpan]::FromMilliseconds(320); $barAnim.EasingFunction = $ease
    $ScoreBarFill.BeginAnimation([System.Windows.FrameworkElement]::WidthProperty, $barAnim)
}

function Add-TweakCard($t) {
    $isOn = & $t.Check

    $card = New-Object System.Windows.Controls.Border
    $card.Background = New-Brush "#111622"
    $card.BorderBrush = New-Brush $(if ($isOn) { "#6B1D3A" } else { "#1D2536" })
    $card.BorderThickness = New-Object System.Windows.Thickness(1)
    $card.CornerRadius = New-Object System.Windows.CornerRadius(10)
    $card.Padding = New-Object System.Windows.Thickness(15)
    $card.Margin = New-Object System.Windows.Thickness(0, 0, 0, 9)

    $grid = New-Object System.Windows.Controls.Grid
    $c1 = New-Object System.Windows.Controls.ColumnDefinition; $c1.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
    $c2 = New-Object System.Windows.Controls.ColumnDefinition; $c2.Width = [System.Windows.GridLength]::Auto
    $grid.ColumnDefinitions.Add($c1); $grid.ColumnDefinitions.Add($c2)

    $left = New-Object System.Windows.Controls.StackPanel
    [System.Windows.Controls.Grid]::SetColumn($left, 0)

    $topRow = New-Object System.Windows.Controls.StackPanel; $topRow.Orientation = "Horizontal"
    $titleTb = New-Object System.Windows.Controls.TextBlock
    $titleTb.Text = $t.Title; $titleTb.FontSize = 14; $titleTb.FontWeight = "SemiBold"; $titleTb.Foreground = New-Brush "#F1F5F9"
    $topRow.Children.Add($titleTb) | Out-Null

    $tagB = New-Object System.Windows.Controls.Border
    $tagB.Background = New-Brush "#0F2235"; $tagB.BorderBrush = New-Brush "#1E3A5F"; $tagB.BorderThickness = New-Object System.Windows.Thickness(1)
    $tagB.CornerRadius = New-Object System.Windows.CornerRadius(5); $tagB.Padding = New-Object System.Windows.Thickness(7, 2, 7, 2); $tagB.Margin = New-Object System.Windows.Thickness(8, 0, 0, 0)
    $tagTb = New-Object System.Windows.Controls.TextBlock; $tagTb.Text = $t.Tag; $tagTb.FontSize = 10.5; $tagTb.Foreground = New-Brush "#7DD3FC"
    $tagB.Child = $tagTb; $topRow.Children.Add($tagB) | Out-Null

    if ($t.Reboot) {
        $rb = New-Object System.Windows.Controls.Border
        $rb.Background = New-Brush "#261E12"; $rb.CornerRadius = New-Object System.Windows.CornerRadius(5); $rb.Padding = New-Object System.Windows.Thickness(6, 2, 6, 2); $rb.Margin = New-Object System.Windows.Thickness(6, 0, 0, 0)
        $rbt = New-Object System.Windows.Controls.TextBlock; $rbt.Text = "إعادة تشغيل"; $rbt.FontSize = 10; $rbt.Foreground = New-Brush "#FBBF24"
        $rb.Child = $rbt; $topRow.Children.Add($rb) | Out-Null
    }

    $descTb = New-Object System.Windows.Controls.TextBlock
    $descTb.Text = $t.Desc; $descTb.FontSize = 12; $descTb.Foreground = New-Brush "#94A3B8"; $descTb.TextWrapping = "Wrap"; $descTb.Margin = New-Object System.Windows.Thickness(0, 5, 14, 0)

    $left.Children.Add($topRow) | Out-Null; $left.Children.Add($descTb) | Out-Null

    $right = New-Object System.Windows.Controls.StackPanel
    $right.Orientation = "Horizontal"; $right.VerticalAlignment = "Center"
    [System.Windows.Controls.Grid]::SetColumn($right, 1)

    $stateTb = New-Object System.Windows.Controls.TextBlock
    $stateTb.Text = $(if ($isOn) { "مُفعّل ON" } else { "مُطفّى OFF" })
    $stateTb.FontSize = 11.5; $stateTb.FontWeight = "Bold"; $stateTb.VerticalAlignment = "Center"; $stateTb.Margin = New-Object System.Windows.Thickness(0, 0, 12, 0)
    $stateTb.Foreground = New-Brush $(if ($isOn) { "#FB7185" } else { "#64748B" })

    $toggle = New-Object System.Windows.Controls.CheckBox
    $toggle.Style = $Window.FindResource("NeonToggle")
    $toggle.IsChecked = [bool]$isOn
    $toggle.Tag = @{ Tweak = $t; StateTb = $stateTb; Card = $card }
    $toggle.Add_Click({
        param($sender, $e)
        $ctx = $sender.Tag; $tw = $ctx.Tweak
        try {
            if ($sender.IsChecked) { & $tw.Apply; $StatusText.Text = "تم تفعيل: $($tw.Title)" }
            else { & $tw.Revert; $StatusText.Text = "تم إيقاف/استرجاع: $($tw.Title)" }
            $nowOn = & $tw.Check
            $sender.IsChecked = [bool]$nowOn
            $ctx.StateTb.Text = $(if ($nowOn) { "مُفعّل ON" } else { "مُطفّى OFF" })
            $ctx.StateTb.Foreground = New-Brush $(if ($nowOn) { "#FB7185" } else { "#64748B" })
            $ctx.Card.BorderBrush = New-Brush $(if ($nowOn) { "#6B1D3A" } else { "#1D2536" })
            Update-Score
        } catch {
            [System.Windows.MessageBox]::Show("خطأ: $($_.Exception.Message)", "خطأ", "OK", "Error") | Out-Null
        }
    })

    $right.Children.Add($stateTb) | Out-Null; $right.Children.Add($toggle) | Out-Null
    $grid.Children.Add($left) | Out-Null; $grid.Children.Add($right) | Out-Null
    $card.Child = $grid
    $MainContainer.Children.Add($card) | Out-Null
}

function Invoke-AutoUpdateCheck($Silent = $false) {
    $mUrl = Get-ManifestUrl
    try {
        $manifest = Invoke-RestMethod -Uri $mUrl -UseBasicParsing -TimeoutSec 6 -ErrorAction Stop
        if ([version]$manifest.version -gt [version]$AppVersion) {
            $res = [System.Windows.MessageBox]::Show("يتوفر تحديث جديد v$($manifest.version) (الحالي v$AppVersion):`n$($manifest.changelog)`n`nهل تريد التحديث الآن تلقائياً؟", "تحديث متاح", "YesNo", "Information")
            if ($res -eq "Yes") {
                $tmp = "$env:TEMP\igame_neon_update.ps1"
                Invoke-WebRequest -Uri $manifest.downloadUrl -OutFile $tmp -UseBasicParsing -ErrorAction Stop
                Copy-Item $PSCommandPath "$PSCommandPath.bak" -Force
                Copy-Item $tmp $PSCommandPath -Force
                [System.Windows.MessageBox]::Show("تم التحديث إلى v$($manifest.version)! جاري إعادة التشغيل...", "تم التحديث") | Out-Null
                Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`"" -Verb RunAs
                $Window.Close()
            }
        } elseif (-not $Silent) {
            [System.Windows.MessageBox]::Show("أنت على أحدث إصدار حالياً (v$AppVersion).", "محدّث") | Out-Null
        }
    } catch {
        if (-not $Silent) { [System.Windows.MessageBox]::Show("تعذّر التحقق من التحديث: $($_.Exception.Message)", "تنبيه") | Out-Null }
    }
}

function Render-Page($Animate = $true) {
    $MainContainer.Children.Clear()
    Update-Score
    $q = $SearchBox.Text.Trim()

    if (-not [string]::IsNullOrEmpty($q)) {
        $PageTitle.Text = "نتائج البحث: $q"
        $PageSubtitle.Text = "تصفية فورية عبر جميع التويكات"
        foreach ($t in ($Tweaks | Where-Object { $_.Title -match [regex]::Escape($q) -or $_.Desc -match [regex]::Escape($q) -or $_.Tag -match [regex]::Escape($q) })) { Add-TweakCard $t }
        return
    }

    if ($script:ActivePage -eq "Home") {
        $PageTitle.Text = "مركز القيادة — نظرة عامة"
        $PageSubtitle.Text = "44 تويك احترافي + أنيميشن انتقال سلس + تحديث تلقائي"

        # 3-Column KPI Row
        $kpiGrid = New-Object System.Windows.Controls.Grid; $kpiGrid.Margin = New-Object System.Windows.Thickness(0, 0, 0, 12)
        for ($i = 0; $i -lt 3; $i++) { $col = New-Object System.Windows.Controls.ColumnDefinition; $col.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star); $kpiGrid.ColumnDefinitions.Add($col) }

        $safeCount = ($Tweaks | Where-Object { $_.Safe }).Count
        $activeCount = 0; $rebootCount = 0
        foreach ($t in $Tweaks) { if (& $t.Check) { $activeCount++ } }
        $kpis = @(
            @("التويكات المفعّلة", "$activeCount / $($Tweaks.Count)", "#38BDF8"),
            @("الموصى بها للإنبوت", "$safeCount عملية آمنة", "#FB7185"),
            @("حالة النواة", $(if ($null -eq (Get-Bcd "useplatformclock")) { "TSC نظيف" } else { "HPET تحذير" }), "#34D399")
        )
        for ($i = 0; $i -lt 3; $i++) {
            $kc = New-Object System.Windows.Controls.Border
            $kc.Background = New-Brush "#111622"; $kc.BorderBrush = New-Brush "#1E2638"; $kc.BorderThickness = New-Object System.Windows.Thickness(1)
            $kc.CornerRadius = New-Object System.Windows.CornerRadius(10); $kc.Padding = New-Object System.Windows.Thickness(14)
            $kc.Margin = New-Object System.Windows.Thickness($(if($i -eq 0){0}else{6}), 0, $(if($i -eq 2){0}else{6}), 0)
            [System.Windows.Controls.Grid]::SetColumn($kc, $i)
            $ks = New-Object System.Windows.Controls.StackPanel
            $kl = New-Object System.Windows.Controls.TextBlock; $kl.Text = $kpis[$i][0]; $kl.FontSize = 11.5; $kl.Foreground = New-Brush "#94A3B8"
            $kv = New-Object System.Windows.Controls.TextBlock; $kv.Text = $kpis[$i][1]; $kv.FontSize = 17; $kv.FontWeight = "Bold"; $kv.Foreground = New-Brush $kpis[$i][2]; $kv.Margin = New-Object System.Windows.Thickness(0, 4, 0, 0)
            $ks.Children.Add($kl)|Out-Null; $ks.Children.Add($kv)|Out-Null; $kc.Child = $ks; $kpiGrid.Children.Add($kc)|Out-Null
        }
        $MainContainer.Children.Add($kpiGrid) | Out-Null

        $hero = New-Object System.Windows.Controls.Border
        $hero.Background = New-Brush "#111622"; $hero.BorderBrush = New-Brush "#22304A"; $hero.BorderThickness = New-Object System.Windows.Thickness(1)
        $hero.CornerRadius = New-Object System.Windows.CornerRadius(12); $hero.Padding = New-Object System.Windows.Thickness(16); $hero.Margin = New-Object System.Windows.Thickness(0, 0, 0, 14)
        $hs = New-Object System.Windows.Controls.StackPanel
        $ht = New-Object System.Windows.Controls.TextBlock; $ht.Text = "مواصفات جهازك (HUD Hardware Telemetry)"; $ht.FontSize = 14; $ht.FontWeight = "Bold"; $ht.Foreground = New-Brush "#38BDF8"; $ht.Margin = New-Object System.Windows.Thickness(0, 0, 0, 6)
        $cTb = New-Object System.Windows.Controls.TextBlock; $cTb.Text = "المعالج: $script:CachedCpuName ($script:CachedCores Physical Cores)  |  الذاكرة: $script:CachedRamTotal GB RAM"; $cTb.FontSize = 12.5; $cTb.Foreground = New-Brush "#E2E8F0"; $cTb.Margin = New-Object System.Windows.Thickness(0, 0, 0, 3)
        $gTb = New-Object System.Windows.Controls.TextBlock; $gTb.Text = "كرت الشاشة: $script:CachedGpuName"; $gTb.FontSize = 12.5; $gTb.Foreground = New-Brush "#94A3B8"
        $hs.Children.Add($ht)|Out-Null; $hs.Children.Add($cTb)|Out-Null; $hs.Children.Add($gTb)|Out-Null
        $hero.Child = $hs; $MainContainer.Children.Add($hero) | Out-Null

        $act = New-Object System.Windows.Controls.StackPanel; $act.Orientation = "Horizontal"; $act.Margin = New-Object System.Windows.Thickness(0, 0, 0, 16)
        $b1 = New-Object System.Windows.Controls.Button; $b1.Content = "⚡ تفعيل التويكات الآمنة الموصى بها"; $b1.Background = New-Brush "#9F1239"; $b1.Foreground = New-Brush "#FFFFFF"; $b1.BorderThickness = New-Object System.Windows.Thickness(0); $b1.Padding = New-Object System.Windows.Thickness(16, 10, 16, 10); $b1.Margin = New-Object System.Windows.Thickness(0, 0, 10, 0); $b1.FontWeight = "Bold"; $b1.Cursor = [System.Windows.Input.Cursors]::Hand
        $b1.Add_Click({ foreach ($t in $Tweaks) { if ($t.Safe) { & $t.Apply } }; Refresh-SystemCaches; $StatusText.Text = "تم تفعيل جميع التويكات الآمنة!"; Render-Page $true })

        $b2 = New-Object System.Windows.Controls.Button; $b2.Content = "🧹 تنظيف الكاش (Temp + DirectX)"; $b2.Background = New-Brush "#102033"; $b2.Foreground = New-Brush "#7DD3FC"; $b2.BorderBrush = New-Brush "#1E3A5F"; $b2.BorderThickness = New-Object System.Windows.Thickness(1); $b2.Padding = New-Object System.Windows.Thickness(14, 10, 14, 10); $b2.Margin = New-Object System.Windows.Thickness(0, 0, 10, 0); $b2.FontWeight = "SemiBold"; $b2.Cursor = [System.Windows.Input.Cursors]::Hand
        $b2.Add_Click({ Remove-Item "$env:TEMP\*" -Recurse -Force -ErrorAction SilentlyContinue; Remove-Item "$env:LOCALAPPDATA\D3DSCache\*" -Recurse -Force -ErrorAction SilentlyContinue; $StatusText.Text = "تم تنظيف Temp و DirectX Shader Cache." })

        $b3 = New-Object System.Windows.Controls.Button; $b3.Content = "↺ استرجاع الكل للافتراضي"; $b3.Background = New-Brush "#141926"; $b3.Foreground = New-Brush "#CBD5E1"; $b3.BorderBrush = New-Brush "#263147"; $b3.BorderThickness = New-Object System.Windows.Thickness(1); $b3.Padding = New-Object System.Windows.Thickness(14, 10, 14, 10); $b3.Cursor = [System.Windows.Input.Cursors]::Hand
        $b3.Add_Click({ foreach ($t in $Tweaks) { & $t.Revert }; Refresh-SystemCaches; $StatusText.Text = "تم استرجاع الإعدادات الافتراضية."; Render-Page $true })

        $act.Children.Add($b1)|Out-Null; $act.Children.Add($b2)|Out-Null; $act.Children.Add($b3)|Out-Null
        $MainContainer.Children.Add($act) | Out-Null

        $st = New-Object System.Windows.Controls.TextBlock; $st.Text = "أهم تويكات الإنبوت والمؤقتات:"; $st.FontSize = 14.5; $st.FontWeight = "Bold"; $st.Foreground = New-Brush "#F8FAFC"; $st.Margin = New-Object System.Windows.Thickness(0, 0, 0, 10)
        $MainContainer.Children.Add($st) | Out-Null
        foreach ($t in ($Tweaks | Where-Object { $_.Cat -eq "Timers" })) { Add-TweakCard $t }
    }
    elseif ($script:ActivePage -eq "Games") {
        $PageTitle.Text = "بروفايلات الألعاب التنافسية (CoD & ARC Raiders)"
        $PageSubtitle.Text = "تشخيص ملفات الكونفق وحساب RendererWorkerCount واختبار DNS"

        $codCard = New-Object System.Windows.Controls.Border
        $codCard.Background = New-Brush "#111622"; $codCard.BorderBrush = New-Brush "#3B204A"; $codCard.BorderThickness = New-Object System.Windows.Thickness(1); $codCard.CornerRadius = New-Object System.Windows.CornerRadius(12); $codCard.Padding = New-Object System.Windows.Thickness(18); $codCard.Margin = New-Object System.Windows.Thickness(0, 0, 0, 12)
        $cs = New-Object System.Windows.Controls.StackPanel
        $recWorkers = [math]::Max(4, [math]::Min(8, $script:CachedCores - 1))
        $ct1 = New-Object System.Windows.Controls.TextBlock; $ct1.Text = "Call of Duty — فحص RendererWorkerCount و NVIDIA Reflex"; $ct1.FontSize = 15; $ct1.FontWeight = "Bold"; $ct1.Foreground = New-Brush "#C084FC"; $ct1.Margin = New-Object System.Windows.Thickness(0, 0, 0, 6)
        $ct2 = New-Object System.Windows.Controls.TextBlock; $ct2.Text = "بناءً على أنوية معالجك الفعلية ($script:CachedCores أنوية)، القيمة المثالية لـ RendererWorkerCount في ملف s.1.0.cod*.txt هي: $recWorkers لتجنب تزاحم الخيوط وعومان الإيم، مع تثبيت الفريمات على 275 وتفعيل Reflex = On (بدون Frame Gen)."; $ct2.FontSize = 12.5; $ct2.Foreground = New-Brush "#CBD5E1"; $ct2.TextWrapping = "Wrap"; $ct2.Margin = New-Object System.Windows.Thickness(0, 0, 0, 10)
        $btnOpenCod = New-Object System.Windows.Controls.Button; $btnOpenCod.Content = "📂 فتح مجلد كونفق Call of Duty (players)"; $btnOpenCod.Background = New-Brush "#1E162B"; $btnOpenCod.Foreground = New-Brush "#E9D5FF"; $btnOpenCod.BorderBrush = New-Brush "#A855F7"; $btnOpenCod.BorderThickness = New-Object System.Windows.Thickness(1); $btnOpenCod.Padding = New-Object System.Windows.Thickness(12, 8, 12, 8); $btnOpenCod.HorizontalAlignment = "Left"; $btnOpenCod.Cursor = [System.Windows.Input.Cursors]::Hand
        $btnOpenCod.Add_Click({
            $p = "$env:LOCALAPPDATA\Activision\Call of Duty\players"
            if (Test-Path $p) { Start-Process explorer.exe $p }
            else { [System.Windows.MessageBox]::Show("لم يتم العثور على مجلد players في المسار الافتراضي: $p", "معلومة") | Out-Null }
        })
        $cs.Children.Add($ct1)|Out-Null; $cs.Children.Add($ct2)|Out-Null; $cs.Children.Add($btnOpenCod)|Out-Null
        $codCard.Child = $cs; $MainContainer.Children.Add($codCard) | Out-Null

        $dnsCard = New-Object System.Windows.Controls.Border
        $dnsCard.Background = New-Brush "#111622"; $dnsCard.BorderBrush = New-Brush "#1E3A5F"; $dnsCard.BorderThickness = New-Object System.Windows.Thickness(1); $dnsCard.CornerRadius = New-Object System.Windows.CornerRadius(12); $dnsCard.Padding = New-Object System.Windows.Thickness(18)
        $ds = New-Object System.Windows.Controls.StackPanel
        $dt1 = New-Object System.Windows.Controls.TextBlock; $dt1.Text = "اختبار سرعة الاستجابة وتبديل DNS (Cloudflare vs Google)"; $dt1.FontSize = 15; $dt1.FontWeight = "Bold"; $dt1.Foreground = New-Brush "#38BDF8"; $dt1.Margin = New-Object System.Windows.Thickness(0, 0, 0, 6)
        $dnsResTb = New-Object System.Windows.Controls.TextBlock; $dnsResTb.Text = "اضغط لاختبار بنق السيرفرات الآن..."; $dnsResTb.FontSize = 12.5; $dnsResTb.Foreground = New-Brush "#94A3B8"; $dnsResTb.Margin = New-Object System.Windows.Thickness(0, 0, 0, 10)
        $dBtns = New-Object System.Windows.Controls.StackPanel; $dBtns.Orientation = "Horizontal"
        $bPing = New-Object System.Windows.Controls.Button; $bPing.Content = "📡 فحص البنق الآن"; $bPing.Background = New-Brush "#0F2235"; $bPing.Foreground = New-Brush "#7DD3FC"; $bPing.BorderBrush = New-Brush "#38BDF8"; $bPing.BorderThickness = New-Object System.Windows.Thickness(1); $bPing.Padding = New-Object System.Windows.Thickness(12, 8, 12, 8); $bPing.Margin = New-Object System.Windows.Thickness(0, 0, 8, 0); $bPing.Cursor = [System.Windows.Input.Cursors]::Hand
        $bPing.Add_Click({
            $c = (Test-Connection "1.1.1.1" -Count 3 -ErrorAction SilentlyContinue | Measure-Object ResponseTime -Average).Average
            $g = (Test-Connection "8.8.8.8" -Count 3 -ErrorAction SilentlyContinue | Measure-Object ResponseTime -Average).Average
            $dnsResTb.Text = "Cloudflare (1.1.1.1): $([math]::Round($c,1)) ms   |   Google (8.8.8.8): $([math]::Round($g,1)) ms"
        })
        $bCf = New-Object System.Windows.Controls.Button; $bCf.Content = "تثبيت 1.1.1.1"; $bCf.Background = New-Brush "#181E2C"; $bCf.Foreground = New-Brush "#E2E8F0"; $bCf.BorderThickness = New-Object System.Windows.Thickness(0); $bCf.Padding = New-Object System.Windows.Thickness(12, 8, 12, 8); $bCf.Margin = New-Object System.Windows.Thickness(0, 0, 8, 0); $bCf.Cursor = [System.Windows.Input.Cursors]::Hand
        $bCf.Add_Click({ Get-NetAdapter -Physical | Where-Object Status -eq "Up" | ForEach-Object { Set-DnsClientServerAddress -InterfaceIndex $_.ifIndex -ServerAddresses ("1.1.1.1","1.0.0.1") }; $StatusText.Text = "تم تثبيت Cloudflare DNS (1.1.1.1)." })
        $bDhcp = New-Object System.Windows.Controls.Button; $bDhcp.Content = "استرجاع DNS تلقائي"; $bDhcp.Background = New-Brush "#181E2C"; $bDhcp.Foreground = New-Brush "#94A3B8"; $bDhcp.BorderThickness = New-Object System.Windows.Thickness(0); $bDhcp.Padding = New-Object System.Windows.Thickness(12, 8, 12, 8); $bDhcp.Cursor = [System.Windows.Input.Cursors]::Hand
        $bDhcp.Add_Click({ Get-NetAdapter -Physical | Where-Object Status -eq "Up" | ForEach-Object { Set-DnsClientServerAddress -InterfaceIndex $_.ifIndex -ResetServerAddresses }; $StatusText.Text = "تمت استعادة DNS التلقائي." })
        $dBtns.Children.Add($bPing)|Out-Null; $dBtns.Children.Add($bCf)|Out-Null; $dBtns.Children.Add($bDhcp)|Out-Null
        $ds.Children.Add($dt1)|Out-Null; $ds.Children.Add($dnsResTb)|Out-Null; $ds.Children.Add($dBtns)|Out-Null
        $dnsCard.Child = $ds; $MainContainer.Children.Add($dnsCard) | Out-Null
    }
    elseif ($script:ActivePage -eq "Update") {
        $PageTitle.Text = "نظام التحديث التلقائي (OTA Auto-Updater)"
        $PageSubtitle.Text = "متصل بمستودع IIGAME15II/igame-neon للتحديثات الفورية"

        $uCard = New-Object System.Windows.Controls.Border
        $uCard.Background = New-Brush "#111622"; $uCard.BorderBrush = New-Brush "#10B981"; $uCard.BorderThickness = New-Object System.Windows.Thickness(1); $uCard.CornerRadius = New-Object System.Windows.CornerRadius(12); $uCard.Padding = New-Object System.Windows.Thickness(20)
        $us = New-Object System.Windows.Controls.StackPanel

        $ut1 = New-Object System.Windows.Controls.TextBlock; $ut1.Text = "الإصدار الحالي: v$AppVersion"; $ut1.FontSize = 16; $ut1.FontWeight = "Bold"; $ut1.Foreground = New-Brush "#34D399"; $ut1.Margin = New-Object System.Windows.Thickness(0, 0, 0, 8)
        $ut2 = New-Object System.Windows.Controls.TextBlock; $ut2.Text = "رابط ملف التحديثات (version.json):"; $ut2.FontSize = 12.5; $ut2.Foreground = New-Brush "#CBD5E1"; $ut2.Margin = New-Object System.Windows.Thickness(0, 0, 0, 8)
        $urlBox = New-Object System.Windows.Controls.TextBox; $urlBox.Background = New-Brush "#080A0F"; $urlBox.Foreground = New-Brush "#F8FAFC"; $urlBox.BorderBrush = New-Brush "#2A3347"; $urlBox.Padding = New-Object System.Windows.Thickness(10, 7, 10, 7); $urlBox.Margin = New-Object System.Windows.Thickness(0, 0, 0, 10); $urlBox.Text = (Get-ManifestUrl)

        $uBtns = New-Object System.Windows.Controls.StackPanel; $uBtns.Orientation = "Horizontal"; $uBtns.Margin = New-Object System.Windows.Thickness(0, 0, 0, 18)
        $bSave = New-Object System.Windows.Controls.Button; $bSave.Content = "💾 حفظ الرابط"; $bSave.Background = New-Brush "#181E2C"; $bSave.Foreground = New-Brush "#E2E8F0"; $bSave.BorderThickness = New-Object System.Windows.Thickness(0); $bSave.Padding = New-Object System.Windows.Thickness(14, 9, 14, 9); $bSave.Margin = New-Object System.Windows.Thickness(0, 0, 8, 0); $bSave.Cursor = [System.Windows.Input.Cursors]::Hand
        $bSave.Add_Click({ Save-ManifestUrl $urlBox.Text.Trim(); $StatusText.Text = "تم حفظ رابط التحديثات التلقائي." })

        $bCheck = New-Object System.Windows.Controls.Button; $bCheck.Content = "🚀 فحص وتنزيل التحديث الآن"; $bCheck.Background = New-Brush "#059669"; $bCheck.Foreground = New-Brush "#FFFFFF"; $bCheck.BorderThickness = New-Object System.Windows.Thickness(0); $bCheck.Padding = New-Object System.Windows.Thickness(16, 9, 16, 9); $bCheck.FontWeight = "Bold"; $bCheck.Cursor = [System.Windows.Input.Cursors]::Hand
        $bCheck.Add_Click({ Save-ManifestUrl $urlBox.Text.Trim(); Invoke-AutoUpdateCheck $false })
        $uBtns.Children.Add($bSave)|Out-Null; $uBtns.Children.Add($bCheck)|Out-Null

        $ut3 = New-Object System.Windows.Controls.TextBlock; $ut3.Text = "أو التحديث الفوري من ملف محلي (.ps1):"; $ut3.FontSize = 12.5; $ut3.Foreground = New-Brush "#94A3B8"; $ut3.Margin = New-Object System.Windows.Thickness(0, 0, 0, 8)
        $bLocal = New-Object System.Windows.Controls.Button; $bLocal.Content = "📥 استيراد ملف تحديث (.ps1) وتطبيقه"; $bLocal.Background = New-Brush "#102033"; $bLocal.Foreground = New-Brush "#7DD3FC"; $bLocal.BorderBrush = New-Brush "#1E3A5F"; $bLocal.BorderThickness = New-Object System.Windows.Thickness(1); $bLocal.Padding = New-Object System.Windows.Thickness(14, 9, 14, 9); $bLocal.HorizontalAlignment = "Left"; $bLocal.Cursor = [System.Windows.Input.Cursors]::Hand
        $bLocal.Add_Click({
            $dlg = New-Object System.Windows.Forms.OpenFileDialog; $dlg.Filter = "PowerShell Script (*.ps1)|*.ps1"
            if ($dlg.ShowDialog() -eq "OK") {
                if ($dlg.FileName -eq $PSCommandPath) { return }
                Copy-Item $PSCommandPath "$PSCommandPath.bak" -Force; Copy-Item $dlg.FileName $PSCommandPath -Force
                [System.Windows.MessageBox]::Show("تم تثبيت التحديث! جاري إعادة التشغيل...", "تحديث") | Out-Null
                Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`"" -Verb RunAs
                $Window.Close()
            }
        })

        $us.Children.Add($ut1)|Out-Null; $us.Children.Add($ut2)|Out-Null; $us.Children.Add($urlBox)|Out-Null; $us.Children.Add($uBtns)|Out-Null; $us.Children.Add($ut3)|Out-Null; $us.Children.Add($bLocal)|Out-Null
        $uCard.Child = $us; $MainContainer.Children.Add($uCard) | Out-Null
    }
    elseif ($script:ActivePage -eq "All") {
        $PageTitle.Text = "جميع التويكات ($($Tweaks.Count) عملية)"
        $PageSubtitle.Text = "استعراض كامل لجميع الإعدادات المتاحة"
        foreach ($t in $Tweaks) { Add-TweakCard $t }
    }
    else {
        $titles = @{
            "Timers"   = @("الإنبوت والمؤقتات (8)", "HPET / TSC و Dynamic Tick و Timer Resolution و USB و Mouse")
            "Display"  = @("الشاشة وكرت الشاشة (8)", "HAGS و Flip Model و MPO و MMCSS و NVIDIA Telemetry")
            "CpuMem"   = @("المعالج والذاكرة (7)", "Core Parking و Ultimate Power و SysMain و Paging Executive")
            "Network"  = @("الشبكة والأونلاين (7)", "Nagle's Algorithm و NetworkThrottling و EEE و AutoTuning")
            "Services" = @("الخدمات والخلفية (10)", "Game DVR و Xbox Game Bar و DiagTrack و Search Indexing")
            "Safety"   = @("الأمان والتحديثات (4)", "VBS و Spectre/Meltdown وحماية تعريف الكرت")
        }
        $PageTitle.Text = $titles[$script:ActivePage][0]
        $PageSubtitle.Text = $titles[$script:ActivePage][1]
        foreach ($t in ($Tweaks | Where-Object { $_.Cat -eq $script:ActivePage })) { Add-TweakCard $t }
    }

    if ($Animate) { Play-PageTransition }
}

$NavMap = @{
    "NavHome"="Home"; "NavAll"="All"; "NavTimers"="Timers"; "NavDisplay"="Display"
    "NavCpuMem"="CpuMem"; "NavNetwork"="Network"; "NavServices"="Services"; "NavGames"="Games"; "NavSafety"="Safety"; "NavUpdate"="Update"
}
function Set-Nav($Name) {
    $script:ActivePage = $NavMap[$Name]
    foreach ($k in $NavMap.Keys) {
        $b = $Window.FindName($k)
        if ($k -eq $Name) { $b.Background = New-Brush "#161D2C"; $b.Foreground = New-Brush "#F8FAFC" }
        else { $b.Background = [System.Windows.Media.Brushes]::Transparent; $b.Foreground = New-Brush "#94A3B8" }
    }
    Render-Page $true
}
foreach ($k in $NavMap.Keys) { $Window.FindName($k).Add_Click({ param($s,$e); $SearchBox.Text=""; Set-Nav $s.Name }) }
$SearchBox.Add_TextChanged({ Render-Page $false })
$BtnRefresh.Add_Click({ Refresh-SystemCaches; Render-Page $true; $StatusText.Text = "تم تحديث الحالة الحية." })
$BtnRestorePoint.Add_Click({
    try {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
        Checkpoint-Computer -Description "IGAME_NEON_v2_2" -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop
        [System.Windows.MessageBox]::Show("تم إنشاء نقطة استعادة النظام بنجاح.", "تم") | Out-Null
    } catch { [System.Windows.MessageBox]::Show("تعذّر إنشاء نقطة الاستعادة: $($_.Exception.Message)", "تنبيه") | Out-Null }
})

Refresh-SystemCaches
$cpuObj = Get-CimInstance Win32_Processor | Select-Object -First 1
$script:CachedCpuName = $cpuObj.Name
$script:CachedCores = [int]$cpuObj.NumberOfCores
$script:CachedGpuName = (Get-CimInstance Win32_VideoController | Select-Object -First 1).Name
$script:CachedRamTotal = [math]::Round((Get-CimInstance Win32_OperatingSystem).TotalVisibleMemorySize / 1MB, 0)

Set-Nav "NavHome"

$updTimer = New-Object System.Windows.Threading.DispatcherTimer
$updTimer.Interval = [TimeSpan]::FromMilliseconds(1500)
$updTimer.Add_Tick({
    $updTimer.Stop()
    Invoke-AutoUpdateCheck $true
})
$updTimer.Start()

$Window.ShowDialog() | Out-Null
