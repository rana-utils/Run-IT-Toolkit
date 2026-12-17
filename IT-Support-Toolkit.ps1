<#
=====================================================================
 IT-SUPPORT-TOOLKIT.ps1
 All-in-one, menu-driven toolkit for daily IT hardware support work.

 How to run:
   1) Double-click Run-IT-Toolkit.bat (it asks for admin rights itself)
   2) Or from PowerShell:
        powershell -ExecutionPolicy Bypass -File .\IT-Support-Toolkit.ps1

 Only the CONFIG section below needs editing. Everything else runs
 from the menus. Press [E] in the main menu to open this file in Notepad.

 Requirements: Windows 10/11, PowerShell 5.1+, administrator rights.
 winget is needed only for the Software Install menu.
=====================================================================
#>

# ======================= CONFIG (EDIT THIS ONCE) =======================
$Config = @{
    DefaultIP    = "192.168.1.100"          # default static IP
    SubnetPrefix = 24                       # 24 = 255.255.255.0 , 16 = 255.255.0.0
    Gateway      = "192.168.1.1"
    DNS          = @("8.8.8.8", "8.8.4.4")  # change to your office DNS if needed
    ReportFolder = "$env:USERPROFILE\Desktop\IT-Reports"   # reports and session logs are saved here
}

# Software list for the install menu:  "Display name" = "winget package ID"
# To add an app, add one line. To find an ID run:  winget search <name>
$Apps = [ordered]@{
    "Google Chrome"        = "Google.Chrome"
    "Mozilla Firefox"      = "Mozilla.Firefox"
    "7-Zip"                = "7zip.7zip"
    "WinRAR"               = "RARLab.WinRAR"
    "VLC Media Player"     = "VideoLAN.VLC"
    "Adobe Acrobat Reader" = "Adobe.Acrobat.Reader.64-bit"
    "Notepad++"            = "Notepad++.Notepad++"
    "LibreOffice"          = "TheDocumentFoundation.LibreOffice"
    "AnyDesk"              = "AnyDeskSoftwareGmbH.AnyDesk"
    "CrystalDiskInfo"      = "CrystalDewWorld.CrystalDiskInfo"
    "HWiNFO"               = "REALiX.HWiNFO"
    "WinDbg (BSOD dumps)"  = "Microsoft.WinDbg"
}

# BSOD stop code -> meaning and what to check (add more lines if you like)
$BugChecks = @{
    '0xa'   = 'IRQL_NOT_LESS_OR_EQUAL | Driver or RAM. Remove newly installed drivers/RAM, run a memory test.'
    '0x19'  = 'BAD_POOL_HEADER | RAM or driver corruption. Memory test + driver update.'
    '0x1a'  = 'MEMORY_MANAGEMENT | Faulty or loose RAM. Clean the slots, test one stick at a time.'
    '0x1e'  = 'KMODE_EXCEPTION_NOT_HANDLED | Driver/software conflict. Remove recent installs.'
    '0x24'  = 'NTFS_FILE_SYSTEM | Disk or file system error. Run CHKDSK and check disk health.'
    '0x2e'  = 'DATA_BUS_ERROR | RAM or motherboard problem.'
    '0x3b'  = 'SYSTEM_SERVICE_EXCEPTION | Usually a driver (GPU/antivirus). Update or roll back drivers.'
    '0x3f'  = 'NO_MORE_SYSTEM_PTES | Driver memory leak. Update drivers.'
    '0x4e'  = 'PFN_LIST_CORRUPT | RAM or driver. Run a memory test.'
    '0x50'  = 'PAGE_FAULT_IN_NONPAGED_AREA | RAM / driver / disk. Memory test + SFC.'
    '0x77'  = 'KERNEL_STACK_INPAGE_ERROR | Disk or SATA cable/port. Check disk health.'
    '0x7a'  = 'KERNEL_DATA_INPAGE_ERROR | Disk, cable or RAM. Check disk SMART data.'
    '0x7b'  = 'INACCESSIBLE_BOOT_DEVICE | Storage driver / BIOS AHCI-RAID mode / disk. Check SATA mode in BIOS.'
    '0x7e'  = 'SYSTEM_THREAD_EXCEPTION_NOT_HANDLED | Driver. Update the driver named in the crash (.sys file).'
    '0x7f'  = 'UNEXPECTED_KERNEL_MODE_TRAP | RAM, overheating or CPU.'
    '0x8e'  = 'KERNEL_MODE_EXCEPTION_NOT_HANDLED_M | Driver or RAM.'
    '0x9c'  = 'MACHINE_CHECK_EXCEPTION | CPU/motherboard hardware error. Check temperatures and PSU.'
    '0x9f'  = 'DRIVER_POWER_STATE_FAILURE | Power/sleep driver. On laptops update chipset and power drivers.'
    '0xbe'  = 'ATTEMPTED_WRITE_TO_READONLY_MEMORY | Driver. Roll back the recent driver.'
    '0xc2'  = 'BAD_POOL_CALLER | Driver. Remove recent drivers/software.'
    '0xc4'  = 'DRIVER_VERIFIER_DETECTED_VIOLATION | Driver Verifier is on, or a bad driver.'
    '0xc5'  = 'DRIVER_CORRUPTED_EXPOOL | Driver or RAM.'
    '0xd1'  = 'DRIVER_IRQL_NOT_LESS_OR_EQUAL | Driver (often network/WiFi/GPU). Update or roll back.'
    '0xea'  = 'THREAD_STUCK_IN_DEVICE_DRIVER | GPU driver or GPU hardware. Clean driver install + check temperature.'
    '0xf4'  = 'CRITICAL_OBJECT_TERMINATION | Failing disk or boot drive. Check disk health now and back up data.'
    '0xfc'  = 'ATTEMPTED_EXECUTE_OF_NOEXECUTE_MEMORY | Driver or RAM.'
    '0x101' = 'CLOCK_WATCHDOG_TIMEOUT | CPU/BIOS. Update BIOS, disable overclocking.'
    '0x109' = 'CRITICAL_STRUCTURE_CORRUPTION | RAM or driver. Run a memory test.'
    '0x116' = 'VIDEO_TDR_FAILURE | GPU driver. Clean install, check GPU temperature and PSU.'
    '0x117' = 'VIDEO_TDR_TIMEOUT_DETECTED | GPU driver or GPU hardware.'
    '0x124' = 'WHEA_UNCORRECTABLE_ERROR | Hardware error: CPU/RAM/PSU/overheating. Run the Hardware Health menu.'
    '0x133' = 'DPC_WATCHDOG_VIOLATION | SSD/storage driver or SSD firmware. Update storage driver and firmware.'
    '0x139' = 'KERNEL_SECURITY_CHECK_FAILURE | Driver or RAM corruption. Run SFC/DISM + memory test.'
    '0x141' = 'VIDEO_ENGINE_TIMEOUT_DPC | GPU driver.'
    '0x154' = 'UNEXPECTED_STORE_EXCEPTION | SSD/disk or antivirus. Check disk health.'
}
# ======================= CONFIG END =======================

# ---------------------- Admin check (self-elevates) ----------------------
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Start-Process powershell -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    exit
}

if (-not (Test-Path $Config.ReportFolder)) { New-Item -ItemType Directory -Path $Config.ReportFolder -Force | Out-Null }
try {
    Start-Transcript -Path (Join-Path $Config.ReportFolder ("session_{0}.log" -f (Get-Date -Format 'yyyyMMdd_HHmmss'))) | Out-Null
} catch { }

# ---------------------- Helpers ----------------------
function Header($t) {
    Clear-Host
    Write-Host "================================================================" -ForegroundColor Cyan
    Write-Host "  $t" -ForegroundColor Yellow
    Write-Host ("  PC: {0}   User: {1}   {2}" -f $env:COMPUTERNAME, $env:USERNAME, (Get-Date -Format 'dd-MMM-yyyy HH:mm')) -ForegroundColor DarkGray
    Write-Host "================================================================" -ForegroundColor Cyan
    Write-Host ""
}
function Pause-Key { Write-Host ""; [void](Read-Host "Press Enter to go back") }
function Say-Info($m) { Write-Host "[*] $m" -ForegroundColor Cyan }
function Say-Ok($m)   { Write-Host "[OK] $m" -ForegroundColor Green }
function Say-Warn($m) { Write-Host "[!] $m" -ForegroundColor Yellow }
function Say-Bad($m)  { Write-Host "[X] $m" -ForegroundColor Red }
function Ask-YesNo($q) { return ((Read-Host "$q (y/n)") -match '^[yY]') }
function Run-Cmd($label, [scriptblock]$sb) {
    Say-Info $label
    try { & $sb } catch { Say-Bad $_.Exception.Message }
}

# ======================= 1. SYSTEM INFO REPORT =======================
function Do-SystemReport {
    Header "SYSTEM INFO REPORT (useful for AMC / inventory)"
    $os   = Get-CimInstance Win32_OperatingSystem
    $cs   = Get-CimInstance Win32_ComputerSystem
    $bios = Get-CimInstance Win32_BIOS
    $cpu  = Get-CimInstance Win32_Processor | Select-Object -First 1
    $ram  = Get-CimInstance Win32_PhysicalMemory
    $gpu  = Get-CimInstance Win32_VideoController
    $dsk  = Get-CimInstance Win32_DiskDrive
    $nic  = Get-CimInstance Win32_NetworkAdapterConfiguration | Where-Object { $_.IPEnabled }
    $lic  = Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL AND Name LIKE 'Windows%'" -ErrorAction SilentlyContinue | Select-Object -First 1
    $act  = if ($lic -and $lic.LicenseStatus -eq 1) { 'Activated' } else { 'NOT activated / unknown' }
    $up   = (Get-Date) - $os.LastBootUpTime

    $L = New-Object System.Collections.Generic.List[string]
    $L.Add("IT SYSTEM REPORT  -  " + (Get-Date -Format 'dd-MMM-yyyy HH:mm'))
    $L.Add("----------------------------------------------------------------")
    $L.Add("Computer Name : $($cs.Name)")
    $L.Add("Logged-in User: $env:USERNAME")
    $L.Add("Domain/Group  : $($cs.Domain)")
    $L.Add("Make / Model  : $($cs.Manufacturer) $($cs.Model)")
    $L.Add("Serial Number : $($bios.SerialNumber)")
    $L.Add("BIOS          : $($bios.SMBIOSBIOSVersion)  ($($bios.ReleaseDate))")
    $L.Add("OS            : $($os.Caption)  Build $($os.BuildNumber)  ($($os.OSArchitecture))")
    $L.Add("Windows Status: $act")
    $L.Add("Last Boot     : $($os.LastBootUpTime)   (uptime {0}d {1}h)" -f $up.Days, $up.Hours)
    $L.Add("CPU           : $($cpu.Name.Trim())  ($($cpu.NumberOfCores) cores / $($cpu.NumberOfLogicalProcessors) threads)")
    $L.Add("RAM Total     : {0} GB" -f [math]::Round($cs.TotalPhysicalMemory / 1GB, 1))
    foreach ($m in $ram) {
        $L.Add(("   Slot {0}: {1} GB  {2} MHz  {3} {4}" -f $m.DeviceLocator, [math]::Round($m.Capacity / 1GB), $m.Speed, $m.Manufacturer, $m.PartNumber.Trim()))
    }
    foreach ($g in $gpu) { $L.Add("GPU           : $($g.Name)  Driver $($g.DriverVersion)  ($($g.DriverDate))") }
    foreach ($d in $dsk) { $L.Add(("Disk          : {0}  {1} GB  SMART status: {2}" -f $d.Model, [math]::Round($d.Size / 1GB), $d.Status)) }
    Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" | ForEach-Object {
        $L.Add(("Drive {0}        : {1} GB free of {2} GB" -f $_.DeviceID, [math]::Round($_.FreeSpace / 1GB, 1), [math]::Round($_.Size / 1GB, 1)))
    }
    foreach ($n in $nic) {
        $L.Add("NIC           : $($n.Description)")
        $L.Add("   MAC        : $($n.MACAddress)")
        $L.Add("   IP         : $($n.IPAddress -join ', ')")
        $L.Add("   Gateway    : $($n.DefaultIPGateway -join ', ')")
        $L.Add("   DNS        : $($n.DNSServerSearchOrder -join ', ')")
        $L.Add("   DHCP       : $($n.DHCPEnabled)")
    }

    $L | ForEach-Object { Write-Host $_ }
    $file = Join-Path $Config.ReportFolder ("{0}_report_{1}.txt" -f $env:COMPUTERNAME, (Get-Date -Format 'yyyyMMdd_HHmm'))
    $L | Out-File -FilePath $file -Encoding UTF8
    Write-Host ""
    Say-Ok "Report saved: $file"
    Pause-Key
}

# ======================= 2. BSOD / CRASH ANALYZER =======================
function Get-BugCheckInfo($hex) {
    try { $n = [Convert]::ToInt64($hex, 16); $k = '0x{0:x}' -f $n } catch { return 'Unknown code' }
    if ($BugChecks.ContainsKey($k)) { return $BugChecks[$k] }
    return "Not in the built-in list. Search online for: bugcheck $k"
}

function BSOD-Analyze {
    Header "BSOD / CRASH ANALYZER"

    Say-Info "Recent BSOD (BugCheck) records:"
    $ev = Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 1001; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting' } -MaxEvents 20 -ErrorAction SilentlyContinue
    $codes = @()
    if (-not $ev) {
        Say-Ok "No BugCheck events found (no BSOD recorded, or the event log was cleared)."
    } else {
        foreach ($e in $ev) {
            if ($e.Message -match '(0x[0-9a-fA-F]{8})') {
                $code = $Matches[1]
                $codes += $code
                Write-Host ("{0}   {1}" -f $e.TimeCreated.ToString('dd-MMM-yy HH:mm'), $code) -ForegroundColor Red
                Write-Host ("     -> " + (Get-BugCheckInfo $code)) -ForegroundColor Gray
            }
        }
        if ($codes.Count -gt 0) {
            Write-Host ""
            Say-Info "Most frequent stop codes:"
            $codes | Group-Object | Sort-Object Count -Descending | Select-Object -First 3 | ForEach-Object {
                Write-Host ("   {0}  ({1} times)  {2}" -f $_.Name, $_.Count, (Get-BugCheckInfo $_.Name)) -ForegroundColor Yellow
            }
        }
    }

    Write-Host ""
    Say-Info "Unexpected shutdowns (Kernel-Power 41), last 30 days:"
    $kp = Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 41; ProviderName = 'Microsoft-Windows-Kernel-Power'; StartTime = (Get-Date).AddDays(-30) } -ErrorAction SilentlyContinue
    if (-not $kp) {
        Say-Ok "No unexpected shutdowns."
    } else {
        $noBug = @($kp | Where-Object { $_.Properties[0].Value -eq 0 }).Count
        Write-Host ("   Total: {0}   Without a BSOD (power loss / hard reset / PSU / overheating): {1}" -f $kp.Count, $noBug) -ForegroundColor Yellow
        if ($noBug -ge 3) { Say-Warn "Repeated shutdowns without a BSOD: check PSU, overheating, loose power cable or UPS." }
    }

    Write-Host ""
    Say-Info "Minidump files (C:\Windows\Minidump):"
    $dumpDir = "$env:SystemRoot\Minidump"
    $dumps = Get-ChildItem $dumpDir -Filter *.dmp -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending
    if ($dumps) { $dumps | Select-Object -First 10 Name, LastWriteTime, @{n = 'KB'; e = { [math]::Round($_.Length / 1KB) } } | Format-Table -AutoSize }
    else { Say-Warn "No minidumps found (dump settings may be off - use option 3 below to enable them)." }
    if (Test-Path "$env:SystemRoot\MEMORY.DMP") { Say-Info "A full dump also exists: $env:SystemRoot\MEMORY.DMP" }

    Write-Host ""
    Write-Host "  [1] Open minidump folder" -ForegroundColor White
    Write-Host "  [2] Install WinDbg (to see the exact driver/file that crashed)" -ForegroundColor White
    Write-Host "  [3] Enable dump creation + disable auto-restart (so the BSOD screen stays readable)" -ForegroundColor White
    Write-Host "  [4] Show hardware error events (WHEA / disk / GPU)" -ForegroundColor White
    Write-Host "  [5] BSOD fix checklist" -ForegroundColor White
    Write-Host "  [0] Back" -ForegroundColor White
    $c = Read-Host "Choice"
    switch ($c) {
        '1' { if (Test-Path $dumpDir) { Start-Process explorer.exe $dumpDir } else { Say-Warn "Folder does not exist."; Pause-Key } ; BSOD-Analyze }
        '2' {
            if (Get-Command winget -ErrorAction SilentlyContinue) {
                winget install -e --id Microsoft.WinDbg --accept-package-agreements --accept-source-agreements
                Say-Info "In WinDbg: File > Open Dump File, then run the command:  !analyze -v"
            } else { Say-Bad "winget not found. Install WinDbg from the Microsoft Store." }
            Pause-Key; BSOD-Analyze
        }
        '3' {
            $k = 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl'
            Set-ItemProperty -Path $k -Name CrashDumpEnabled -Value 3 -Type DWord
            Set-ItemProperty -Path $k -Name AutoReboot -Value 0 -Type DWord
            Say-Ok "Small memory dump ON, auto-restart OFF. The next BSOD will stay on screen and create a dump."
            Pause-Key; BSOD-Analyze
        }
        '4' { Hardware-Errors; BSOD-Analyze }
        '5' { BSOD-Checklist; BSOD-Analyze }
        default { return }
    }
}

function Hardware-Errors {
    Header "HARDWARE ERROR EVENTS (last 30 days)"
    $providers = 'Microsoft-Windows-WHEA-Logger', 'disk', 'Ntfs', 'storahci', 'stornvme', 'volmgr', 'Display', 'nvlddmkm', 'amdkmdag'
    $ev = Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = $providers; Level = 1, 2, 3; StartTime = (Get-Date).AddDays(-30) } -ErrorAction SilentlyContinue
    if (-not $ev) { Say-Ok "No hardware / disk / GPU error events found."; Pause-Key; return }
    Say-Info "Summary (source, event id, count):"
    $ev | Group-Object ProviderName, Id | Sort-Object Count -Descending | Select-Object -First 10 | ForEach-Object {
        Write-Host ("   {0}   x{1}" -f $_.Name, $_.Count) -ForegroundColor Yellow
    }
    Write-Host ""
    Say-Info "Latest 10 events:"
    $ev | Select-Object -First 10 | ForEach-Object {
        $msg = ($_.Message -split "`n")[0]
        if ($msg.Length -gt 110) { $msg = $msg.Substring(0, 110) + '...' }
        Write-Host ("{0}  [{1} / {2}]  {3}" -f $_.TimeCreated.ToString('dd-MMM HH:mm'), $_.ProviderName, $_.Id, $msg)
    }
    Write-Host ""
    Write-Host "Meaning: WHEA = CPU/RAM/PSU/overheating | disk 7,11,51,153 = disk or cable | Ntfs 55/98 = file system | Display 4101 = GPU driver" -ForegroundColor DarkGray
    Pause-Key
}

function BSOD-Checklist {
    Header "BSOD FIX CHECKLIST (follow in this order)"
@'
 1. Was new hardware or a new driver/software installed recently? Remove it or roll it back first.
 2. If it will not boot: Safe Mode (force shutdown 3 times -> Advanced options -> Startup Settings).
 3. Disk: Hardware Health menu -> disk SMART/health. Warning or Unhealthy = replace the disk, back up data first.
 4. RAM: Hardware Health menu -> Windows Memory Diagnostic, or MemTest86+ from a USB stick. If errors appear:
       - remove the RAM, clean the gold contacts, reseat it
       - test one stick at a time to find the faulty one
 5. Drivers: GPU, chipset, storage (Intel RST / NVMe), LAN/WiFi - get the latest (or last stable) from the vendor.
    For GPU use a clean install (DDU in Safe Mode).
 6. System files: Repair menu -> Full Repair (DISM + SFC + CHKDSK).
 7. Temperature: CPU/GPU running hot? Clean heatsink, replace thermal paste, check fans.
 8. PSU / power: restarts without a BSOD point to PSU, power cable or UPS. On a desktop try a known-good PSU.
 9. BIOS: latest BIOS, XMP/overclock off (default settings). Do not change SATA mode if you see error 0x7B.
10. Still crashing: Reset this PC (keep files) or a fresh Windows install. If it still crashes the hardware is
    faulty - swap parts to test in this order: RAM -> disk -> motherboard/CPU.
'@ | Write-Host
    Pause-Key
}

# ======================= 3. HARDWARE HEALTH =======================
function Menu-Hardware {
    while ($true) {
        Header "HARDWARE HEALTH CHECK"
        Write-Host "  [1] Disk health (SMART / wear / errors)"
        Write-Host "  [2] RAM info + Windows Memory Diagnostic (tests on restart)"
        Write-Host "  [3] Temperature (whatever WMI exposes)"
        Write-Host "  [4] CPU / RAM load + top 10 heavy processes"
        Write-Host "  [5] Battery report (laptops)"
        Write-Host "  [6] Problem devices (yellow mark in Device Manager)"
        Write-Host "  [7] Hardware error events (WHEA / disk / GPU)"
        Write-Host "  [0] Back"
        $c = Read-Host "Choice"
        switch ($c) {
            '1' {
                Header "DISK HEALTH"
                Get-PhysicalDisk | ForEach-Object {
                    $r = $_ | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue
                    [pscustomobject]@{
                        Disk     = $_.FriendlyName
                        Type     = "$($_.MediaType)/$($_.BusType)"
                        GB       = [math]::Round($_.Size / 1GB)
                        Health   = $_.HealthStatus
                        Status   = $_.OperationalStatus
                        TempC    = $r.Temperature
                        WearPct  = $r.Wear
                        PowerHrs = $r.PowerOnHours
                        ReadErr  = $r.ReadErrorsTotal
                        WriteErr = $r.WriteErrorsTotal
                    }
                } | Format-Table -AutoSize
                Say-Info "Health should read 'Healthy'. Warning/Unhealthy, wear above 80% or read/write errors = plan a disk replacement."
                Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" | ForEach-Object {
                    Write-Host ("   Drive {0}  {1} GB free of {2} GB" -f $_.DeviceID, [math]::Round($_.FreeSpace / 1GB, 1), [math]::Round($_.Size / 1GB, 1))
                }
                Pause-Key
            }
            '2' {
                Header "RAM INFO"
                Get-CimInstance Win32_PhysicalMemory | Select-Object DeviceLocator, @{n = 'GB'; e = { [math]::Round($_.Capacity / 1GB) } }, Speed, Manufacturer, PartNumber | Format-Table -AutoSize
                if (Ask-YesNo "Schedule Windows Memory Diagnostic now (the PC will restart)?") {
                    Start-Process mdsched.exe
                } else { Say-Info "For a more thorough test, run MemTest86+ from a USB stick." }
                Pause-Key
            }
            '3' {
                Header "TEMPERATURE"
                try {
                    $t = Get-CimInstance -Namespace root/wmi -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction Stop
                    $t | ForEach-Object { Write-Host ("   {0}  :  {1} C" -f $_.InstanceName, [math]::Round(($_.CurrentTemperature / 10) - 273.15, 1)) }
                    Say-Warn "This is the ACPI thermal zone, not the exact CPU core temperature. Use HWiNFO for accurate readings."
                } catch { Say-Warn "This PC does not expose temperatures through WMI. Install HWiNFO (it is in the Software Install menu)." }
                $disks = Get-PhysicalDisk | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue
                foreach ($d in $disks) { if ($d.Temperature) { Write-Host ("   Disk temp: {0} C" -f $d.Temperature) } }
                Pause-Key
            }
            '4' {
                Header "LOAD CHECK"
                $os = Get-CimInstance Win32_OperatingSystem
                $cpu = (Get-CimInstance Win32_Processor | Measure-Object LoadPercentage -Average).Average
                $usedPct = [math]::Round((($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / $os.TotalVisibleMemorySize) * 100)
                Write-Host ("   CPU load: {0}%    RAM used: {1}%" -f $cpu, $usedPct) -ForegroundColor Yellow
                Write-Host ""
                Say-Info "Top 10 processes by RAM:"
                Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 10 Name, Id, @{n = 'RAM_MB'; e = { [math]::Round($_.WorkingSet64 / 1MB) } }, @{n = 'CPU_s'; e = { [math]::Round($_.CPU, 1) } } | Format-Table -AutoSize
                Pause-Key
            }
            '5' {
                Header "BATTERY REPORT"
                if (-not (Get-CimInstance Win32_Battery)) { Say-Warn "No battery found (is this a desktop?)." }
                else {
                    $f = Join-Path $Config.ReportFolder ("battery_{0}.html" -f $env:COMPUTERNAME)
                    powercfg /batteryreport /output "$f" | Out-Null
                    Say-Ok "Report created: $f  (compare Design capacity vs Full charge capacity)"
                    Start-Process $f
                }
                Pause-Key
            }
            '6' {
                Header "PROBLEM DEVICES"
                $bad = Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Error' -or $_.Status -eq 'Degraded' -or $_.Status -eq 'Unknown' }
                if ($bad) { $bad | Select-Object Status, Class, FriendlyName, InstanceId | Format-Table -AutoSize; Say-Warn "Install or update drivers for these devices (Drivers menu)." }
                else { Say-Ok "No problem devices." }
                Pause-Key
            }
            '7' { Hardware-Errors }
            '0' { return }
        }
    }
}

# ======================= 4. WINDOWS REPAIR =======================
function Reset-WindowsUpdate {
    Header "WINDOWS UPDATE RESET"
    if (-not (Ask-YesNo "Reset Windows Update components?")) { return }
    $svc = 'wuauserv', 'bits', 'cryptsvc', 'msiserver'
    foreach ($s in $svc) { Stop-Service $s -Force -ErrorAction SilentlyContinue }
    $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    Rename-Item "$env:SystemRoot\SoftwareDistribution" "SoftwareDistribution.old_$stamp" -ErrorAction SilentlyContinue
    Rename-Item "$env:SystemRoot\System32\catroot2" "catroot2.old_$stamp" -ErrorAction SilentlyContinue
    netsh winsock reset | Out-Null
    foreach ($s in $svc) { Start-Service $s -ErrorAction SilentlyContinue }
    Say-Ok "Reset complete. Restart the PC and try Windows Update again."
    Pause-Key
}

function Full-Repair {
    Header "FULL REPAIR (DISM + SFC + CHKDSK scan)"
    Say-Warn "This can take 20-60 minutes. DISM works best with a working internet connection."
    if (-not (Ask-YesNo "Start now?")) { return }
    Run-Cmd "DISM RestoreHealth..." { DISM /Online /Cleanup-Image /RestoreHealth }
    Run-Cmd "SFC scan..." { sfc /scannow }
    Run-Cmd "CHKDSK (online scan)..." { chkdsk $env:SystemDrive /scan }
    Say-Ok "Finished. Read the results above: 'corrupt files repaired' or 'no integrity violations'."
    Pause-Key
}

function Boot-Help {
    Header "BOOT FAILURE / BLACK SCREEN / RECOVERY GUIDE"
@'
 A) Windows will not boot - boot from a Windows USB (or Ventoy) -> Repair your computer
    -> Troubleshoot -> Command Prompt  (or press Shift+F10 on the setup screen)

    diskpart
      list vol                (find the Windows drive letter, say D: ; the EFI partition is FAT32, ~100-500 MB)
      sel vol <EFI volume number>
      assign letter=S
      exit

    Legacy/MBR:   bootrec /fixmbr
                  bootrec /fixboot
                  bootrec /scanos
                  bootrec /rebuildbcd

    UEFI/GPT:     bcdboot D:\Windows /s S: /f UEFI

    Repair files: sfc /scannow /offbootdir=D:\ /offwindir=D:\Windows
                  DISM /Image:D:\ /Cleanup-Image /RestoreHealth
                  chkdsk D: /f /r

 B) Black screen (no desktop, but the cursor is visible):
    Ctrl+Shift+Esc -> File -> Run new task -> explorer.exe
    Win+Ctrl+Shift+B (resets the graphics driver)
    In Safe Mode uninstall the GPU driver, then do a clean install.
    Try another monitor / cable / HDMI port, and reseat the RAM.

 C) Automatic Repair loop: Advanced options -> Startup Settings -> Safe Mode,
    or Uninstall Updates (latest quality update).

 D) Forgotten password / need to copy data: Hiren's BootCD PE (add it to a Ventoy USB).
'@ | Write-Host
    Write-Host ""
    if (Ask-YesNo "Try a BCD repair on this running Windows (bcdboot)?") {
        bcdboot "$env:SystemRoot"
    }
    Pause-Key
}

function Menu-Repair {
    while ($true) {
        Header "WINDOWS REPAIR"
        Write-Host "  [1] Full Repair (DISM + SFC + CHKDSK scan)  <- most useful"
        Write-Host "  [2] SFC /scannow"
        Write-Host "  [3] DISM CheckHealth + ScanHealth + RestoreHealth"
        Write-Host "  [4] Schedule CHKDSK (/f /r on next restart)"
        Write-Host "  [5] Windows Update reset"
        Write-Host "  [6] Boot / Black screen / Recovery guide (bootrec, bcdboot)"
        Write-Host "  [7] Recovery environment (WinRE) status / enable"
        Write-Host "  [8] Create a restore point"
        Write-Host "  [0] Back"
        $c = Read-Host "Choice"
        switch ($c) {
            '1' { Full-Repair }
            '2' { Run-Cmd "Running SFC..." { sfc /scannow }; Pause-Key }
            '3' {
                Run-Cmd "CheckHealth..." { DISM /Online /Cleanup-Image /CheckHealth }
                Run-Cmd "ScanHealth..." { DISM /Online /Cleanup-Image /ScanHealth }
                Run-Cmd "RestoreHealth..." { DISM /Online /Cleanup-Image /RestoreHealth }
                Pause-Key
            }
            '4' {
                $d = Read-Host "Drive letter [C]"; if (-not $d) { $d = 'C' }
                Say-Warn "CHKDSK will run at the next restart (it can take a while)."
                cmd /c "echo Y| chkdsk ${d}: /f /r"
                if (Ask-YesNo "Restart now?") { Restart-Computer -Force }
                Pause-Key
            }
            '5' { Reset-WindowsUpdate }
            '6' { Boot-Help }
            '7' { reagentc /info; if (Ask-YesNo "Enable WinRE?") { reagentc /enable }; Pause-Key }
            '8' {
                try {
                    Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
                    Checkpoint-Computer -Description "IT-Toolkit $(Get-Date -Format 'dd-MMM HH:mm')" -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
                    Say-Ok "Restore point created."
                } catch { Say-Bad $_.Exception.Message }
                Pause-Key
            }
            '0' { return }
        }
    }
}

# ======================= 5. DRIVER TOOLS =======================
function Menu-Drivers {
    while ($true) {
        Header "DRIVER TOOLS"
        Write-Host "  [1] Problem devices (missing / failing drivers)"
        Write-Host "  [2] List non-Microsoft drivers (oldest first)"
        Write-Host "  [3] Check for unsigned drivers"
        Write-Host "  [4] Back up all drivers (do this before reformatting)"
        Write-Host "  [5] Scan for hardware changes (pnputil)"
        Write-Host "  [6] Open Device Manager"
        Write-Host "  [7] Restore drivers (install from a backup folder)"
        Write-Host "  [0] Back"
        $c = Read-Host "Choice"
        switch ($c) {
            '1' {
                $bad = Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.Status -in 'Error', 'Degraded', 'Unknown' }
                if ($bad) { $bad | Select-Object Status, Class, FriendlyName | Format-Table -AutoSize } else { Say-Ok "All devices are OK." }
                Pause-Key
            }
            '2' {
                Get-CimInstance Win32_PnPSignedDriver | Where-Object { $_.DeviceName -and $_.DriverProviderName -ne 'Microsoft' -and $_.DriverDate } |
                    Sort-Object DriverDate | Select-Object -First 40 DeviceName, DriverProviderName, DriverVersion, @{n = 'Date'; e = { $_.DriverDate.ToString('yyyy-MM-dd') } } | Format-Table -AutoSize
                Say-Info "GPU / chipset / storage drivers that are 3-4 years old are good update candidates."
                Pause-Key
            }
            '3' { driverquery /si; Pause-Key }
            '4' {
                $dest = Join-Path $Config.ReportFolder ("DriverBackup_{0}_{1}" -f $env:COMPUTERNAME, (Get-Date -Format 'yyyyMMdd'))
                New-Item -ItemType Directory -Path $dest -Force | Out-Null
                Say-Info "Backing up drivers to: $dest"
                Export-WindowsDriver -Online -Destination $dest | Out-Null
                Say-Ok "Done. Copy this folder to a USB drive."
                Pause-Key
            }
            '5' { pnputil /scan-devices; Pause-Key }
            '6' { Start-Process devmgmt.msc }
            '7' {
                $p = Read-Host "Path of the driver backup folder"
                if (Test-Path $p) { pnputil /add-driver "$p\*.inf" /subdirs /install } else { Say-Bad "Folder not found." }
                Pause-Key
            }
            '0' { return }
        }
    }
}

# ======================= 6. NETWORK & IP =======================
function Pick-Adapter {
    $ad = @(Get-NetAdapter | Where-Object { $_.HardwareInterface })
    if ($ad.Count -eq 0) { Say-Bad "No network adapter found."; return $null }
    for ($i = 0; $i -lt $ad.Count; $i++) {
        Write-Host ("  [{0}] {1}  ({2})  Status: {3}  MAC: {4}" -f ($i + 1), $ad[$i].Name, $ad[$i].InterfaceDescription, $ad[$i].Status, $ad[$i].MacAddress)
    }
    $c = Read-Host "Adapter number [1]"
    if (-not $c) { $c = 1 }
    if ("$c" -notmatch '^\d+$' -or [int]$c -lt 1 -or [int]$c -gt $ad.Count) { Say-Bad "Invalid number."; return $null }
    return $ad[[int]$c - 1]
}

function Set-StaticIP {
    Header "SET STATIC IP"
    $a = Pick-Adapter
    if (-not $a) { Pause-Key; return }
    $ip = Read-Host ("IP address [{0}]" -f $Config.DefaultIP);                              if (-not $ip) { $ip = $Config.DefaultIP }
    $pl = Read-Host ("Prefix length, 24 = 255.255.255.0 [{0}]" -f $Config.SubnetPrefix);    if (-not $pl) { $pl = $Config.SubnetPrefix }
    $gw = Read-Host ("Gateway [{0}]" -f $Config.Gateway);                                   if (-not $gw) { $gw = $Config.Gateway }
    $dn = Read-Host ("DNS servers, comma separated [{0}]" -f ($Config.DNS -join ','));      if (-not $dn) { $dns = $Config.DNS } else { $dns = $dn -split '\s*,\s*' }

    try { [void][ipaddress]$ip; [void][ipaddress]$gw } catch { Say-Bad "Invalid IP or gateway format."; Pause-Key; return }

    Say-Info "Conflict check: does anything already reply on $ip ..."
    if (Test-Connection -ComputerName $ip -Count 2 -Quiet -ErrorAction SilentlyContinue) {
        Say-Warn "A device is replying on $ip. This may be an IP conflict (or it is already this PC's current IP)."
        if (-not (Ask-YesNo "Continue anyway?")) { return }
    } else { Say-Ok "The IP looks free." }

    try {
        $idx = $a.ifIndex
        Set-NetIPInterface -InterfaceIndex $idx -Dhcp Disabled -ErrorAction Stop
        Get-NetIPAddress -InterfaceIndex $idx -AddressFamily IPv4 -ErrorAction SilentlyContinue | Remove-NetIPAddress -Confirm:$false -ErrorAction SilentlyContinue
        Get-NetRoute -InterfaceIndex $idx -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Remove-NetRoute -Confirm:$false -ErrorAction SilentlyContinue
        New-NetIPAddress -InterfaceIndex $idx -IPAddress $ip -PrefixLength ([int]$pl) -DefaultGateway $gw -ErrorAction Stop | Out-Null
        Set-DnsClientServerAddress -InterfaceIndex $idx -ServerAddresses $dns -ErrorAction Stop
        Say-Ok "Static IP set: $ip/$pl  GW $gw  DNS $($dns -join ', ')"
        if (Test-Connection -ComputerName $gw -Count 2 -Quiet -ErrorAction SilentlyContinue) { Say-Ok "Gateway is reachable." } else { Say-Warn "Gateway is not replying. Check cable / VLAN / IP settings." }
    } catch { Say-Bad $_.Exception.Message }
    Pause-Key
}

function Set-DHCP {
    Header "ENABLE DHCP (AUTOMATIC IP)"
    $a = Pick-Adapter
    if (-not $a) { Pause-Key; return }
    try {
        $idx = $a.ifIndex
        Set-NetIPInterface -InterfaceIndex $idx -Dhcp Enabled -ErrorAction Stop
        Get-NetRoute -InterfaceIndex $idx -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Remove-NetRoute -Confirm:$false -ErrorAction SilentlyContinue
        Set-DnsClientServerAddress -InterfaceIndex $idx -ResetServerAddresses
        ipconfig /release | Out-Null
        ipconfig /renew | Out-Null
        Say-Ok "DHCP enabled."
        Get-NetIPConfiguration -InterfaceIndex $idx | Format-List InterfaceAlias, IPv4Address, IPv4DefaultGateway, DNSServer
    } catch { Say-Bad $_.Exception.Message }
    Pause-Key
}

function Ping-Sweep {
    Header "SUBNET SCAN (which IPs are in use)"
    $cur = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '169.*' -and $_.IPAddress -ne '127.0.0.1' } | Select-Object -First 1
    $def = if ($cur) { ($cur.IPAddress -replace '\.\d+$', '') } else { '192.168.1' }
    $b = Read-Host "Network base [$def]  (e.g. 192.168.1)"; if (-not $b) { $b = $def }
    Say-Info "Scanning $b.1 to $b.254 (10-15 seconds)..."
    $tasks = 1..254 | ForEach-Object {
        $p = New-Object System.Net.NetworkInformation.Ping
        [pscustomobject]@{ IP = "$b.$_"; Task = $p.SendPingAsync("$b.$_", 800) }
    }
    try { [void][System.Threading.Tasks.Task]::WaitAll([System.Threading.Tasks.Task[]]@($tasks.Task)) } catch { }
    $alive = $tasks | Where-Object { $_.Task.Status -eq 'RanToCompletion' -and $_.Task.Result.Status -eq 'Success' } | ForEach-Object { $_.IP }
    Say-Ok ("Active devices: {0}" -f @($alive).Count)
    $arp = arp -a
    foreach ($i in $alive) {
        $line = $arp | Where-Object { $_ -match ("^\s*{0}\s" -f [regex]::Escape($i)) } | Select-Object -First 1
        $mac = if ($line) { ($line -split '\s+')[2] } else { '' }
        Write-Host ("   {0,-16} {1}" -f $i, $mac)
    }
    Write-Host ""
    Say-Info "IPs missing from this list may be free. Printers/servers can block ping, so confirm with your IP sheet."
    Pause-Key
}

function Menu-Network {
    while ($true) {
        Header "NETWORK & IP TOOLS"
        Write-Host "  [1] Show current IP configuration"
        Write-Host "  [2] Set static IP (uses the defaults from CONFIG)"
        Write-Host "  [3] Enable DHCP (automatic IP)"
        Write-Host "  [4] Flush DNS + release/renew IP"
        Write-Host "  [5] Full network reset (winsock + ip reset, needs restart)"
        Write-Host "  [6] Connectivity test (gateway / 8.8.8.8 / google.com)"
        Write-Host "  [7] Subnet scan - active IPs + MAC addresses"
        Write-Host "  [8] Traceroute / NSLookup"
        Write-Host "  [9] Show proxy settings"
        Write-Host "  [0] Back"
        $c = Read-Host "Choice"
        switch ($c) {
            '1' { ipconfig /all; Pause-Key }
            '2' { Set-StaticIP }
            '3' { Set-DHCP }
            '4' { ipconfig /flushdns; ipconfig /release | Out-Null; ipconfig /renew; Pause-Key }
            '5' {
                if (Ask-YesNo "Reset Winsock and TCP/IP? (VPN / static settings may be lost)") {
                    netsh winsock reset; netsh int ip reset; ipconfig /flushdns
                    Say-Ok "Done. A restart is required."
                    if (Ask-YesNo "Restart now?") { Restart-Computer -Force }
                }
                Pause-Key
            }
            '6' {
                $gw = (Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1).NextHop
                foreach ($t in @($gw, '8.8.8.8', 'google.com')) {
                    if ($t) {
                        $r = Test-Connection -ComputerName $t -Count 2 -Quiet -ErrorAction SilentlyContinue
                        if ($r) { Say-Ok "$t is reachable" } else { Say-Bad "$t is NOT reachable" }
                    }
                }
                Write-Host ""
                Say-Info "Gateway fails = cable/switch/IP; 8.8.8.8 fails = router/internet; only google.com fails = DNS problem."
                Pause-Key
            }
            '7' { Ping-Sweep }
            '8' {
                $h = Read-Host "Host / IP"
                if ($h) { tracert -d -h 20 $h; nslookup $h }
                Pause-Key
            }
            '9' { netsh winhttp show proxy; Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' | Select-Object ProxyEnable, ProxyServer, AutoConfigURL | Format-List; Pause-Key }
            '0' { return }
        }
    }
}

# ======================= 7. OPTIMIZE / CLEANUP =======================
function Clean-Temp {
    $before = (Get-PSDrive -Name ($env:SystemDrive.TrimEnd(':'))).Free
    $paths = @($env:TEMP, "$env:SystemRoot\Temp")
    foreach ($p in $paths) {
        if (Test-Path $p) { Get-ChildItem $p -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue }
    }
    Clear-RecycleBin -Force -ErrorAction SilentlyContinue
    $after = (Get-PSDrive -Name ($env:SystemDrive.TrimEnd(':'))).Free
    Say-Ok ("Cleanup done. Freed approximately: {0} MB" -f [math]::Round(($after - $before) / 1MB))
}

function Menu-Optimize {
    while ($true) {
        Header "OPTIMIZE / CLEANUP"
        Write-Host "  [1] Quick Optimize (temp files + recycle bin + disk optimize)  <- one click"
        Write-Host "  [2] Clean temp files + recycle bin only"
        Write-Host "  [3] Windows component store cleanup (DISM StartComponentCleanup)"
        Write-Host "  [4] Optimize disk (SSD = TRIM, HDD = defrag)"
        Write-Host "  [5] List startup programs / open Task Manager Startup tab"
        Write-Host "  [6] Power plan: enable High performance"
        Write-Host "  [7] Turn hibernate OFF (frees several GB of hiberfil.sys)"
        Write-Host "  [8] Clear Windows Update download cache (SoftwareDistribution\Download)"
        Write-Host "  [0] Back"
        $c = Read-Host "Choice"
        switch ($c) {
            '1' {
                Clean-Temp
                Run-Cmd "Optimizing disk..." { defrag "$env:SystemDrive" /O }
                Say-Info "If startup is slow, use option 5 to disable unnecessary startup apps."
                Pause-Key
            }
            '2' { Clean-Temp; Pause-Key }
            '3' { Run-Cmd "Component cleanup (this takes a while)..." { DISM /Online /Cleanup-Image /StartComponentCleanup }; Pause-Key }
            '4' { Run-Cmd "Optimizing..." { defrag "$env:SystemDrive" /O /U /V }; Pause-Key }
            '5' {
                Get-CimInstance Win32_StartupCommand | Select-Object Name, Command, Location, User | Format-Table -AutoSize -Wrap
                Say-Info "Open the Startup tab in Task Manager and Disable what you do not need."
                Start-Process taskmgr.exe -ArgumentList '/0 /startup' -ErrorAction SilentlyContinue
                Pause-Key
            }
            '6' {
                $out = powercfg /list
                if ($out -match 'High performance') { powercfg /setactive SCHEME_MIN; Say-Ok "High performance plan is active." }
                else { powercfg /duplicatescheme 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c | Out-Null; Say-Info "High performance plan created. Run option 6 again to activate it." }
                Pause-Key
            }
            '7' { if (Ask-YesNo "Turn hibernate off? (Fast Startup is disabled too)") { powercfg -h off; Say-Ok "Hibernate is OFF." }; Pause-Key }
            '8' {
                Stop-Service wuauserv -Force -ErrorAction SilentlyContinue
                Get-ChildItem "$env:SystemRoot\SoftwareDistribution\Download" -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
                Start-Service wuauserv -ErrorAction SilentlyContinue
                Say-Ok "Update cache cleared."
                Pause-Key
            }
            '0' { return }
        }
    }
}

# ======================= 8. SOFTWARE INSTALL (winget) =======================
function Install-App($id) {
    Say-Info "Installing: $id"
    winget install -e --id $id --accept-package-agreements --accept-source-agreements --silent
}

function Menu-Install {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Header "SOFTWARE INSTALL"
        Say-Bad "winget was not found. Install or update 'App Installer' from the Microsoft Store (Windows 10 1809+ / 11)."
        Pause-Key; return
    }
    while ($true) {
        Header "SOFTWARE INSTALL (winget)"
        $names = @($Apps.Keys)
        for ($i = 0; $i -lt $names.Count; $i++) { Write-Host ("  [{0,2}] {1}" -f ($i + 1), $names[$i]) }
        Write-Host ""
        Write-Host "  [A] Install all   [U] Upgrade all installed apps   [S] Search   [C] Custom winget ID   [0] Back"
        $c = (Read-Host "Choice (multiple: 1,3,5)").Trim()
        if ($c -eq '0') { return }
        elseif ($c -match '^[aA]$') { foreach ($n in $names) { Install-App $Apps[$n] }; Pause-Key }
        elseif ($c -match '^[uU]$') { winget upgrade --all --accept-package-agreements --accept-source-agreements --silent; Pause-Key }
        elseif ($c -match '^[sS]$') { $q = Read-Host "What do you want to search for"; if ($q) { winget search $q }; Pause-Key }
        elseif ($c -match '^[cC]$') { $id = Read-Host "winget ID (e.g. Zoom.Zoom)"; if ($id) { Install-App $id }; Pause-Key }
        else {
            foreach ($tok in ($c -split '\s*,\s*')) {
                if ($tok -match '^\d+$' -and [int]$tok -ge 1 -and [int]$tok -le $names.Count) { Install-App $Apps[$names[[int]$tok - 1]] }
                elseif ($tok) { Say-Warn "'$tok' is not a valid choice." }
            }
            Pause-Key
        }
    }
}

# ======================= 9. QUICK FIXES =======================
function Menu-QuickFix {
    while ($true) {
        Header "QUICK FIXES (everyday small jobs)"
        Write-Host "  [1] Clear stuck print jobs + restart Spooler (full printer menu: [P] in main menu)"
        Write-Host "  [2] Restart Explorer (taskbar / desktop hang)"
        Write-Host "  [3] Rebuild icon + thumbnail cache"
        Write-Host "  [4] Restart Windows Search service"
        Write-Host "  [5] Time sync (domain / NTP)"
        Write-Host "  [6] Windows activation status"
        Write-Host "  [7] Pending reboot check"
        Write-Host "  [8] Shortcuts: Services / Event Viewer / Disk Management / Programs"
        Write-Host "  [0] Back"
        $c = Read-Host "Choice"
        switch ($c) {
            '1' { Reset-Spooler; Pause-Key }
            '2' { Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue; Start-Sleep 1; if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }; Say-Ok "Explorer restarted."; Pause-Key }
            '3' {
                Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
                Remove-Item "$env:LOCALAPPDATA\IconCache.db" -Force -ErrorAction SilentlyContinue
                Remove-Item "$env:LOCALAPPDATA\Microsoft\Windows\Explorer\iconcache*" -Force -ErrorAction SilentlyContinue
                Remove-Item "$env:LOCALAPPDATA\Microsoft\Windows\Explorer\thumbcache*" -Force -ErrorAction SilentlyContinue
                Start-Process explorer.exe
                Say-Ok "Caches will be rebuilt automatically."
                Pause-Key
            }
            '4' { Restart-Service WSearch -Force -ErrorAction SilentlyContinue; Say-Ok "Search service restarted."; Pause-Key }
            '5' { w32tm /resync /force; Pause-Key }
            '6' { cscript //nologo "$env:SystemRoot\System32\slmgr.vbs" /xpr; cscript //nologo "$env:SystemRoot\System32\slmgr.vbs" /dli; Pause-Key }
            '7' {
                $p = $false
                if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') { $p = $true }
                if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') { $p = $true }
                if ($p) { Say-Warn "A reboot is pending. Restart and try again." } else { Say-Ok "No pending reboot." }
                Pause-Key
            }
            '8' {
                Write-Host "  a) services.msc  b) eventvwr.msc  c) diskmgmt.msc  d) appwiz.cpl  e) compmgmt.msc"
                $s = Read-Host "Choice"
                $map = @{ a = 'services.msc'; b = 'eventvwr.msc'; c = 'diskmgmt.msc'; d = 'appwiz.cpl'; e = 'compmgmt.msc' }
                if ($map.ContainsKey($s)) { Start-Process $map[$s] }
            }
            '0' { return }
        }
    }
}

# ======================= 10. PRINTER TOOLS =======================
function Test-TcpPort($h, $p, $ms = 1500) {
    $c = New-Object System.Net.Sockets.TcpClient
    try {
        $a = $c.BeginConnect($h, $p, $null, $null)
        return ($a.AsyncWaitHandle.WaitOne($ms, $false) -and $c.Connected)
    } catch { return $false } finally { $c.Close() }
}

function Pick-Printer {
    $pr = @(Get-Printer -ErrorAction SilentlyContinue)
    if ($pr.Count -eq 0) { Say-Warn "No printers are installed."; return $null }
    for ($i = 0; $i -lt $pr.Count; $i++) {
        Write-Host ("  [{0}] {1}   Driver: {2}   Port: {3}   Status: {4}" -f ($i + 1), $pr[$i].Name, $pr[$i].DriverName, $pr[$i].PortName, $pr[$i].PrinterStatus)
    }
    $c = (Read-Host "Printer number").Trim()
    if ($c -notmatch '^\d+$' -or [int]$c -lt 1 -or [int]$c -gt $pr.Count) { Say-Bad "Invalid number."; return $null }
    return $pr[[int]$c - 1]
}

function Reset-Spooler {
    Say-Info "Stopping Print Spooler..."
    Stop-Service Spooler -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    if ((Get-Service Spooler).Status -ne 'Stopped') {
        Stop-Process -Name spoolsv -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
    }
    Remove-Item "$env:SystemRoot\System32\spool\PRINTERS\*" -Force -ErrorAction SilentlyContinue
    Set-Service Spooler -StartupType Automatic -ErrorAction SilentlyContinue
    Start-Service Spooler -ErrorAction SilentlyContinue
    if ((Get-Service Spooler).Status -eq 'Running') { Say-Ok "Spooler is running and the stuck queue is cleared." }
    else { Say-Bad "Spooler did not start. Check the RPC service and the Print Spooler event log." }
}

function Install-PrinterDriverINF {
    $p = Read-Host "Path of the driver folder or .inf file"
    if (-not (Test-Path $p)) { Say-Bad "Path not found."; return }
    if ((Get-Item $p).PSIsContainer) { pnputil /add-driver "$p\*.inf" /subdirs /install | Out-Host }
    else { pnputil /add-driver "$p" /install | Out-Host }
    $n = Read-Host "Exact driver model name as written in the INF (e.g. HP Universal Printing PCL 6) - press Enter to skip"
    if ($n) {
        try { Add-PrinterDriver -Name $n -ErrorAction Stop; Say-Ok "Printer driver added: $n" }
        catch { Say-Bad $_.Exception.Message }
    }
}

function Pick-PrinterDriver {
    while ($true) {
        $drv = @(Get-PrinterDriver -ErrorAction SilentlyContinue | Sort-Object Name)
        for ($i = 0; $i -lt $drv.Count; $i++) { Write-Host ("  [{0}] {1}" -f ($i + 1), $drv[$i].Name) }
        Write-Host "  [I] Install a new driver from an INF file   [0] Cancel"
        $c = (Read-Host "Driver number").Trim()
        if ($c -eq '0') { return $null }
        if ($c -match '^[iI]$') { Install-PrinterDriverINF | Out-Host; continue }
        if ($c -match '^\d+$' -and [int]$c -ge 1 -and [int]$c -le $drv.Count) { return $drv[[int]$c - 1].Name }
        Say-Warn "Invalid choice."
    }
}

function Print-Test($name) {
    $p = Get-CimInstance Win32_Printer -Filter ("Name='{0}'" -f ($name -replace "'", "''"))
    if ($p) { [void](Invoke-CimMethod -InputObject $p -MethodName PrintTestPage); Say-Ok "Test page sent to: $name" }
    else { Say-Bad "Printer not found." }
}

function Add-IPPrinter {
    Header "ADD NETWORK PRINTER (by IP)"
    $ip = Read-Host "Printer IP"
    try { [void][ipaddress]$ip } catch { Say-Bad "Invalid IP format."; Pause-Key; return }
    if (-not (Test-Connection -ComputerName $ip -Count 2 -Quiet -ErrorAction SilentlyContinue)) {
        Say-Warn "The printer does not reply to ping (check power / cable / IP / VLAN)."
        if (-not (Ask-YesNo "Continue anyway?")) { return }
    } else { Say-Ok "Printer replies to ping." }
    if (Test-TcpPort $ip 9100) { Say-Ok "Port 9100 (RAW printing) is open." } else { Say-Warn "Port 9100 is closed. Is RAW/9100 enabled on the printer (or does it use LPR/IPP)?" }

    $name = Read-Host "Printer name [Printer_$ip]"
    if (-not $name) { $name = "Printer_$ip" }
    Write-Host ""
    Say-Info "Choose a driver:"
    $drvName = Pick-PrinterDriver
    if (-not $drvName) { return }
    try {
        $portName = "IP_$ip"
        if (-not (Get-PrinterPort -Name $portName -ErrorAction SilentlyContinue)) {
            Add-PrinterPort -Name $portName -PrinterHostAddress $ip -ErrorAction Stop
        }
        Add-Printer -Name $name -DriverName $drvName -PortName $portName -ErrorAction Stop
        Say-Ok "Printer added: $name  ($ip)"
        if (Ask-YesNo "Print a test page?") { Print-Test $name }
    } catch { Say-Bad $_.Exception.Message }
    Pause-Key
}

function Remove-PrinterFully {
    Header "FULL PRINTER RESET (remove printer + driver + port)"
    $p = Pick-Printer
    if (-not $p) { Pause-Key; return }
    Say-Warn "This will remove printer '$($p.Name)', driver '$($p.DriverName)' and port '$($p.PortName)' (if no other printer uses them)."
    if (-not (Ask-YesNo "Are you sure?")) { return }
    $drv = $p.DriverName
    $port = $p.PortName
    try { Remove-Printer -Name $p.Name -ErrorAction Stop; Say-Ok "Printer removed." } catch { Say-Bad $_.Exception.Message }
    Reset-Spooler
    $pp = Get-PrinterPort -Name $port -ErrorAction SilentlyContinue
    $stillUsed = @(Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.PortName -eq $port }).Count
    if ($pp -and $pp.PrinterHostAddress -and $stillUsed -eq 0) {
        try { Remove-PrinterPort -Name $port -ErrorAction Stop; Say-Ok "Port removed: $port" } catch { Say-Warn $_.Exception.Message }
    }
    $drvUsed = @(Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.DriverName -eq $drv }).Count
    if ($drvUsed -eq 0) {
        try { Remove-PrinterDriver -Name $drv -ErrorAction Stop; Say-Ok "Driver removed: $drv" }
        catch { Say-Warn "Driver could not be removed yet (still in use). Restart and try again: $($_.Exception.Message)" }
    } else { Say-Info "Driver '$drv' is used by other printers, so it was kept." }
    Say-Info "Now use 'Add network printer' to add it again with a fresh driver."
    Pause-Key
}

function Menu-Printer {
    while ($true) {
        Header "PRINTER TOOLS"
        $sp = Get-Service Spooler -ErrorAction SilentlyContinue
        Write-Host ("  Spooler status: {0}   Startup: {1}" -f $sp.Status, $sp.StartType) -ForegroundColor DarkGray
        Write-Host ""
        Write-Host "  [1]  List printers + status + default"
        Write-Host "  [2]  SPOOLER RESET (restart service + clear stuck queue)  <- most useful"
        Write-Host "  [3]  View print queue / clear all jobs"
        Write-Host "  [4]  Add network printer (by IP, port 9100)"
        Write-Host "  [5]  Add shared printer (\\server\printer)"
        Write-Host "  [6]  Printer drivers: list / install from INF / remove"
        Write-Host "  [7]  Full printer reset (remove printer + driver + port)"
        Write-Host "  [8]  Print a test page"
        Write-Host "  [9]  Set default printer"
        Write-Host "  [10] Printer IP / port test (ping, 9100, 515, 631)"
        Write-Host "  [11] Shared printer error fix (0x0000011b / 0x00000bcb)"
        Write-Host "  [12] Open Windows printer tools (Devices, Print Management, driver properties)"
        Write-Host "  [13] Recent spooler / print errors (event log)"
        Write-Host "  [0]  Back"
        $c = (Read-Host "Choice").Trim()
        switch ($c) {
            '1' {
                Header "PRINTERS"
                Get-Printer -ErrorAction SilentlyContinue | Select-Object Name, DriverName, PortName, PrinterStatus, Shared | Format-Table -AutoSize -Wrap
                $def = Get-CimInstance Win32_Printer | Where-Object { $_.Default }
                if ($def) { Say-Info "Default printer: $($def.Name)" }
                Say-Info "'Offline' = check power / cable / IP. 'Error' = paper / toner / jam or a driver problem."
                Pause-Key
            }
            '2' { Reset-Spooler; Pause-Key }
            '3' {
                Header "PRINT QUEUE"
                $jobs = @(Get-Printer -ErrorAction SilentlyContinue | ForEach-Object { Get-PrintJob -PrinterName $_.Name -ErrorAction SilentlyContinue })
                if ($jobs.Count -eq 0) { Say-Ok "The queue is empty." }
                else {
                    $jobs | Select-Object PrinterName, ID, DocumentName, UserName, JobStatus | Format-Table -AutoSize -Wrap
                    if (Ask-YesNo "Delete all jobs?") {
                        foreach ($j in $jobs) { Remove-PrintJob -PrinterName $j.PrinterName -ID $j.ID -ErrorAction SilentlyContinue }
                        if (@(Get-Printer | ForEach-Object { Get-PrintJob -PrinterName $_.Name -ErrorAction SilentlyContinue }).Count -gt 0) {
                            Say-Warn "Some jobs are stuck. Run Spooler Reset (option 2)."
                        } else { Say-Ok "Queue cleared." }
                    }
                }
                Pause-Key
            }
            '4' { Add-IPPrinter }
            '5' {
                Header "ADD SHARED PRINTER"
                $path = Read-Host "Path (e.g. \\PRINTSERVER\HP-Floor2)"
                if ($path) {
                    try { Add-Printer -ConnectionName $path -ErrorAction Stop; Say-Ok "Shared printer added: $path" }
                    catch { Say-Bad $_.Exception.Message; Say-Info "For 0x11b / 0xbcb errors see option 11." }
                }
                Pause-Key
            }
            '6' {
                Header "PRINTER DRIVERS"
                Get-PrinterDriver -ErrorAction SilentlyContinue | Select-Object Name, Manufacturer, PrinterEnvironment | Format-Table -AutoSize -Wrap
                Write-Host "  [I] Install a new driver from INF   [R] Remove a driver   [Enter] Back"
                $d = (Read-Host "Choice").Trim()
                if ($d -match '^[iI]$') { Install-PrinterDriverINF | Out-Host; Pause-Key }
                elseif ($d -match '^[rR]$') {
                    Say-Warn "Remove any printer that uses the driver first, otherwise removal will fail."
                    $dn = Pick-PrinterDriver
                    if ($dn -and (Ask-YesNo "Remove driver '$dn'?")) {
                        try { Remove-PrinterDriver -Name $dn -ErrorAction Stop; Say-Ok "Driver removed." }
                        catch { Say-Bad $_.Exception.Message; Say-Info "Try a Spooler Reset or restart, then try again." }
                    }
                    Pause-Key
                }
            }
            '7' { Remove-PrinterFully }
            '8' { Header "TEST PAGE"; $p = Pick-Printer; if ($p) { Print-Test $p.Name }; Pause-Key }
            '9' {
                Header "DEFAULT PRINTER"
                $p = Pick-Printer
                if ($p) {
                    $cp = Get-CimInstance Win32_Printer -Filter ("Name='{0}'" -f ($p.Name -replace "'", "''"))
                    [void](Invoke-CimMethod -InputObject $cp -MethodName SetDefaultPrinter)
                    Say-Ok "Default printer set: $($p.Name)"
                    Say-Info "If 'Let Windows manage my default printer' is ON (Settings > Printers), Windows may change it back."
                }
                Pause-Key
            }
            '10' {
                Header "PRINTER IP / PORT TEST"
                $ip = Read-Host "Printer IP or hostname"
                if ($ip) {
                    if (Test-Connection -ComputerName $ip -Count 2 -Quiet -ErrorAction SilentlyContinue) { Say-Ok "Ping OK" } else { Say-Bad "Ping failed (power / cable / IP / VLAN)" }
                    foreach ($pt in @(@(9100, 'RAW'), @(515, 'LPR'), @(631, 'IPP'), @(80, 'Web page'))) {
                        if (Test-TcpPort $ip $pt[0]) { Say-Ok ("Port {0} ({1}) is open" -f $pt[0], $pt[1]) } else { Write-Host ("[-] Port {0} ({1}) is closed" -f $pt[0], $pt[1]) -ForegroundColor DarkGray }
                    }
                    Say-Info "If port 80 is open, browse to http://$ip to see the printer status and IP settings."
                }
                Pause-Key
            }
            '11' {
                Header "SHARED PRINTER ERROR FIX"
                Write-Host " 0x0000011b : 'Operation failed' - cannot connect to a shared printer (common after Windows updates)"
                Write-Host " 0x00000bcb : 'Cannot install driver' - Point and Print restriction"
                Write-Host ""
                Say-Warn "These settings slightly reduce security. Confirm with your IT policy / admin before applying."
                Write-Host "  [1] Fix 0x11b (turn off RPC privacy level)    [2] Fix 0xbcb (allow driver install)    [Enter] Back"
                $f = (Read-Host "Choice").Trim()
                if ($f -eq '1' -and (Ask-YesNo "Apply?")) {
                    $k = 'HKLM:\SYSTEM\CurrentControlSet\Control\Print'
                    if (-not (Test-Path $k)) { New-Item $k -Force | Out-Null }
                    New-ItemProperty -Path $k -Name RpcAuthnLevelPrivacyEnabled -Value 0 -PropertyType DWord -Force | Out-Null
                    Restart-Service Spooler -Force
                    Say-Ok "Applied. Try adding the printer again. (The print server may need the same setting.)"
                }
                elseif ($f -eq '2' -and (Ask-YesNo "Apply?")) {
                    $k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Printers\PointAndPrint'
                    if (-not (Test-Path $k)) { New-Item $k -Force | Out-Null }
                    New-ItemProperty -Path $k -Name RestrictDriverInstallationToAdministrators -Value 0 -PropertyType DWord -Force | Out-Null
                    Restart-Service Spooler -Force
                    Say-Ok "Applied. Try adding the printer again."
                }
                Pause-Key
            }
            '12' {
                Write-Host "  a) Devices and Printers  b) Print Management  c) Print server driver properties  d) Printers & scanners (Settings)"
                $s = (Read-Host "Choice").Trim().ToLower()
                switch ($s) {
                    'a' { Start-Process control.exe -ArgumentList 'printers' }
                    'b' { Start-Process printmanagement.msc -ErrorAction SilentlyContinue }
                    'c' { Start-Process printui.exe -ArgumentList '/s /t2' }
                    'd' { Start-Process 'ms-settings:printers' }
                }
            }
            '13' {
                Header "SPOOLER / PRINT ERRORS"
                $ev = Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-PrintService', 'Service Control Manager'; Level = 1, 2, 3; StartTime = (Get-Date).AddDays(-14) } -MaxEvents 15 -ErrorAction SilentlyContinue |
                    Where-Object { $_.Message -match 'print|spool' -or $_.ProviderName -eq 'Microsoft-Windows-PrintService' }
                $ev2 = Get-WinEvent -LogName 'Microsoft-Windows-PrintService/Admin' -MaxEvents 15 -ErrorAction SilentlyContinue
                $all = @($ev) + @($ev2) | Where-Object { $_ } | Sort-Object TimeCreated -Descending | Select-Object -First 15
                if (-not $all) { Say-Ok "No recent print errors found." }
                else {
                    foreach ($e in $all) {
                        $m = ($e.Message -split "`n")[0]
                        if ($m.Length -gt 110) { $m = $m.Substring(0, 110) + '...' }
                        Write-Host ("{0}  [{1}]  {2}" -f $e.TimeCreated.ToString('dd-MMM HH:mm'), $e.Id, $m)
                    }
                }
                Pause-Key
            }
            '0' { return }
        }
    }
}

# ======================= MAIN MENU =======================
function Main-Menu {
    while ($true) {
        Header "IT SUPPORT TOOLKIT  -  MAIN MENU"
        Write-Host "  [1] System Info Report (serial, model, RAM, disk, IP) - saved to file"
        Write-Host "  [2] BSOD / Crash Analyzer (cause + hardware/software fixes)"
        Write-Host "  [3] Hardware Health (disk SMART, RAM, temperature, battery)"
        Write-Host "  [4] Windows Repair (SFC / DISM / CHKDSK / boot / update reset)"
        Write-Host "  [5] Driver Tools"
        Write-Host "  [6] Network & IP Tools (static IP, DHCP, scan, reset)"
        Write-Host "  [7] Optimize / Cleanup"
        Write-Host "  [8] Software Install (winget)"
        Write-Host "  [9] Quick Fixes (Explorer, time sync, activation...)"
        Write-Host "  [P] Printer Tools (spooler reset, drivers, add/remove, queue, test page)"
        Write-Host "  [E] Edit CONFIG (open this script in Notepad)"
        Write-Host "  [0] Exit"
        Write-Host ""
        $c = Read-Host "Choice"
        switch ($c.ToUpper()) {
            '1' { Do-SystemReport }
            '2' { BSOD-Analyze }
            '3' { Menu-Hardware }
            '4' { Menu-Repair }
            '5' { Menu-Drivers }
            '6' { Menu-Network }
            '7' { Menu-Optimize }
            '8' { Menu-Install }
            '9' { Menu-QuickFix }
            'P' { Menu-Printer }
            'E' { Start-Process notepad.exe -ArgumentList "`"$PSCommandPath`""; Say-Info "Edit and save, then run the toolkit again."; Pause-Key }
            '0' { try { Stop-Transcript | Out-Null } catch { }; return }
        }
    }
}

try { Main-Menu } catch { Say-Bad $_.Exception.Message; Pause-Key }
