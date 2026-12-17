# IT Support Toolkit

An all-in-one, menu-driven PowerShell toolkit for everyday Windows IT hardware support: diagnosing BSODs, repairing Windows, fixing printers, setting IPs, cleaning up PCs and installing software in bulk.

## Features

| Menu | What it does |
|------|--------------|
| System Info Report | Model, serial number, BIOS, OS, RAM slots, disks, GPU, IP/MAC. Saved to a text file (handy for AMC / inventory). |
| BSOD / Crash Analyzer | Reads recent BugCheck codes, explains likely causes, counts unexpected shutdowns, lists minidumps, enables dump creation, includes a fix checklist. |
| Hardware Health | Disk SMART / wear / errors, RAM info and memory diagnostic, temperatures, load, battery report, problem devices, WHEA/disk/GPU error events. |
| Windows Repair | Full repair (DISM + SFC + CHKDSK), Windows Update reset, boot / black screen / recovery guide, WinRE, restore point. |
| Driver Tools | Problem devices, old driver list, unsigned drivers, driver backup and restore. |
| Network & IP Tools | Static IP (with conflict check), DHCP, DNS flush, network reset, connectivity tests, subnet scan with MAC addresses, proxy check. |
| Optimize / Cleanup | Temp and recycle bin cleanup, component store cleanup, TRIM/defrag, startup programs, power plan, hibernate, update cache. |
| Software Install | Bulk install via winget from an editable list, upgrade all, search, custom IDs. |
| Quick Fixes | Restart Explorer, rebuild icon cache, time sync, activation status, pending reboot check. |
| Printer Tools | Spooler reset, queue clearing, add network/shared printers, driver install/remove, full printer reset, test page, port test, 0x11b / 0xbcb fixes. |

## Usage

1. Download `IT-Support-Toolkit.ps1` and `Run-IT-Toolkit.bat` into the same folder.
2. Double-click `Run-IT-Toolkit.bat` (it requests administrator rights).

Or run it from PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File .\IT-Support-Toolkit.ps1
```

## Configuration

Open `IT-Support-Toolkit.ps1` (or press `E` in the main menu) and edit the `CONFIG` section at the top:

- default static IP, prefix, gateway and DNS
- the list of apps shown in the Software Install menu (winget IDs)
- the BSOD code table
- the folder where reports and session logs are saved

## Requirements

- Windows 10 / 11
- PowerShell 5.1 or newer
- Administrator rights
- `winget` (App Installer) for the Software Install menu only

## Safety notes

- Some actions change system settings (static IP, registry fixes for shared printers, network reset, hibernate, CHKDSK). Each asks for confirmation first.
- On managed or government machines, PowerShell scripts and registry changes may be restricted by policy. Check with your IT policy before use.
- Use at your own risk. Test on a non-critical machine first.
