# WDS and PXE: network boot, WinPE and supported deployment boundaries

**Chapter 15 · Further study 15.09 — Windows Server roles**

[Main lesson](server-roles-complete.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](wsus-update-management.md) · [Next →](rds-deployment.md)

> Draft · isolated deployment subnet, WDS01 and EMPTY test VM. Read [Windows deployment](../../basics/docs/windows-deployment.md) first. WDS is a legacy technology; Microsoft documents deprecation and changing boot support, including restrictions on hands-free deployments in updated systems. Verify current supported workflow before installing. No automated disk wipe in this lab.

## 1. Firmware to Windows PE

```mermaid
sequenceDiagram
    participant C as Empty VM firmware
    participant D as DHCP
    participant P as PXE/WDS
    participant T as Boot file service
    C->>D: DHCP discovery
    D-->>C: Offer address and network options
    C->>P: PXE boot discovery / architecture
    P-->>C: Approved boot response
    C->>T: Download network bootstrap and image
    T-->>C: Boot files and custom WinPE
    C->>C: Start signed WinPE environment
```

PXE is firmware-assisted network boot. DHCP allocates address/options, PXE server supplies a suitable boot program, TFTP [simple file transfer protocol] transfers boot files, Windows PE is a small bootable OS. The boot WIM starts WinPE; install WIM contains OS image payload. PXE success is not Windows setup success. Architecture (UEFI x64 vs legacy BIOS) and secure boot signatures matter. DHCP commonly UDP 67/68, TFTP 69 followed by transfer-specific UDP ports, PXE/BINL 4011 in applicable WDS flows. Across VLANs use deliberate relay/IP-helper configuration to DHCP and PXE service as supported. Avoid hardcoded DHCP 66/67 redirects for mixed firmware and don't allow rogue PXE/DHCP on normal networks.

Microsoft blocks stock Windows 11 installation-media boot.wim end-to-end WDS deployment and documents restrictions for newer server releases (2022 shows a deprecation warning; consult current support matrix for 2025 and later). WDS PXE transport with supported custom boot images is distinct. WDS is deprecated following Server 2025; updated versions also change hands-free behavior. Do not bypass the newer approval safeguards or use WDS as a new universal deployment platform.

## 2. Configure safe network boot only

```powershell
Get-WindowsFeature WDS*
Install-WindowsFeature WDS -IncludeManagementTools -WhatIf
# WDS01 isolated member:
Install-WindowsFeature WDS -IncludeManagementTools
Get-Command -Module WDS -ErrorAction SilentlyContinue
Get-Service WDSServer
```

Open Windows Deployment Services console (wdsmgmt.msc) → Servers → WDS01 → Configure Server. Choose AD-integrated (for known/prestaged directory computers) or standalone according to supported scenario, use dedicated NTFS path D:\RemoteInstall, choose **respond only to known client computers** with explicit authorization. Prestage the empty VM's actual firmware GUID/MAC where supported in console/AD; verify it matches exactly, keep approval prompts. If DHCP is co-hosted, use documented WDS DHCP settings (do not listen on DHCP ports, option 60 only in applicable co-hosted design). In this lab use separate DHCP server and same subnet; check actual lease and WDS discovery rather than adding global DHCP options.

Prepare signed custom WinPE on an approved technician machine: install supported Windows ADK Deployment Tools and matching Windows PE add-on. From elevated Deployment and Imaging Tools Environment:

```cmd
copype amd64 C:\WinPE_amd64
```

Review custom image and startup scripts: no diskpart clean, format, unattended setup or credentials. Import C:\WinPE_amd64\media\sources\boot.wim through WDS → Boot Images → Add Boot Image if supported by installed version. Name HB-WinPE. Do not import unsupported stock setup image as workaround. Keep image controlled, scanned and verify secure boot compatibility.

```powershell
wdsutil.exe /get-server /show:config
Get-Service WDSServer
Get-WinEvent -ListLog '*Deployment-Services*','*WDS*' -ErrorAction SilentlyContinue |
  Select-Object LogName,IsEnabled,RecordCount
```

On EMPTY VM choose network boot from firmware, approve known client, confirm correct custom image and stop at WinPE prompt. In WinPE run:

```cmd
wpeutil InitializeNetwork
ipconfig /all
diskpart
list disk
exit
```

Only list disks; do not apply images. Compare DHCP lease, PXE server log and assigned network. If installation is later needed, follow chapter 01 image deployment on a separate authorized disposable target; actual Windows Setup produces Panther logs, an earlier PXE failure does not.

## 3. Troubleshooting

| Boundary | Evidence |
|---|---|
| No IP | DHCP lease, VLAN, relay |
| IP but no boot offer | WDS service, known client approval, PXE relay |
| Boot program fails | architecture, signing, Secure Boot, transfer UDP |
| WinPE starts without NIC | supported WinPE drivers and image version |
| No setup log | setup was not started; look at bootstrap logs |

Remove only HB-WinPE and the lab-client authorization, restore prior server response settings, remove role only if lab-exclusive. Acceptance is a known empty VM reaching custom WinPE while an unknown client is not authorized; no unattended installation is claimed.

References: [WDS boot support and deprecation](https://learn.microsoft.com/en-us/windows/deployment/wds-boot-support) · [WinPE bootable media](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/winpe-create-usb-bootable-drive) · [WDSUTIL](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/wdsutil).
