# Secure Boot, TPM, BitLocker, EFS and recovery

**Chapter 19 · Further study 19.08**

[Main book](security-complete.md) · [Previous → Credential and kernel protection](credential-kernel-protection.md) · [Next → Windows LAPS](windows-laps.md)

> Isolated VM, test data only. Do not encrypt an existing OS or data volume without recovery planning. Read [disks and volumes](../../storage/docs/disks-volumes-and-spaces.md) and [PKI](../../certificates/docs/crypto-trust-stores.md). Live validation pending.

## 1. Separate boot trust, measurements and encryption

```mermaid
flowchart TD
    U["UEFI: trusted boot signatures"] --> B["Boot manager and OS loader"]
    B --> K["Windows kernel"]
    U --> P["TPM PCR measurements"]
    B --> P
    P --> T["TPM protector policy"]
    R["Alternative recovery protector"] --> V["Volume master key (VMK)"]
    T --> V
    V --> F["Full volume encryption key (FVEK)"]
    F --> D["Encrypted disk sectors"]
```

Secure Boot verifies signatures of applicable boot components before execution. Measured Boot records hashes in TPM platform configuration registers (PCRs). A Trusted Platform Module (TPM) protects keys and can seal access to selected measurements; it does not encrypt every disk sector by itself. BitLocker encrypts sectors using the FVEK. The VMK protects the FVEK; key protectors protect access to the VMK. A TPM measurement change, firmware change or recovery condition may require the recovery mechanism.

| Control/protector | Purpose |
|---|---|
| TPM | Boot-dependent key release |
| TPM + PIN | Boot-dependent release plus user presence/knowledge |
| Recovery password/key | Alternate unlocking path when normal protector unavailable |
| Data-volume password | Supported non-OS volume protector |
| XTS-AES | Disk data encryption mode with 128/256-bit options |
| EFS | Per-file NTFS encryption under user or recovery certificate |

BitLocker protects locked storage against offline access. Once the volume is unlocked, filesystem ACLs, user tokens and endpoint protection govern live access. EFS uses file encryption keys protected by user/recovery public keys; a permitted user with no suitable private key cannot simply read an EFS file.

## 2. Inspect safely

```powershell
Get-Tpm | Select-Object TpmPresent,TpmReady,TpmEnabled
Confirm-SecureBootUEFI
Get-BitLockerVolume | Select-Object MountPoint,VolumeType,VolumeStatus,
    ProtectionStatus,EncryptionPercentage,EncryptionMethod,LockStatus
manage-bde -status
```

EncryptionPercentage 100 is not sufficient: ProtectionStatus matters because a fully encrypted volume may have suspended protectors. Do not export KeyProtector objects wholesale or write recovery passwords to terminal logs, Git or SIEM. Firmware commands may fail on legacy BIOS/unsupported VMs; record the limitation.

## 3. Lab: encrypt a dedicated test data volume

Create and format a new disposable VHDX-backed volume using the [storage lesson](../../storage/docs/disks-volumes-and-spaces.md); label it HB19-Encrypt and verify its unique volume ID and drive letter. Copy a benign file and compute Get-FileHash. Ensure the VM has BitLocker tooling and an approved private recovery location separate from this VHD. Do not use C:.

Open Control Panel > BitLocker Drive Encryption > Turn on BitLocker for that test data drive. Choose a supported protector, save recovery information using the approved private method, verify custody and select the encryption option. Wait for completion. Inspect volume status. Eject/detach only after closing file handles, then attach it via the storage lesson; if locked, unlock using the authorized GUI and verify the file hash. Verify recovery access with the authorized owner in the lab; never send the recovery value to logs.

| PowerShell / CLI family | Meaning |
|---|---|
| Enable-BitLocker | Select encryption method and initial protector |
| Add-BitLockerKeyProtector | Add another supported protector |
| Backup-BitLockerKeyProtector | Back up eligible recovery protector to configured AD DS |
| Get-BitLockerVolume / manage-bde -status | Check status without printing the secret |
| Lock-BitLocker / Unlock-BitLocker | Control access to supported data volumes; check open files |
| Resume-BitLocker / Suspend-BitLocker | Protector state during approved servicing, not decryption |
| Disable-BitLocker | Decrypt volume; not routine lab cleanup |

For automation, scope explicitly to the test drive, use SecureString input for a password protector and approved enterprise recovery escrow [protected storage of recovery material], never hard-code a key. Configuration lives under Computer Configuration > Administrative Templates > Windows Components > BitLocker Drive Encryption, with separate OS/fixed/removable drive policy. Require appropriate recovery backup before encryption where policy supports it. Protect AD recovery-object ACLs and delegated access. DC backup and recovery plans are separate.

Lab cleanup: detach and dispose of the test VHDX through your lab storage process after evidence collection. No production-volume decryption required.

## 4. EFS, data recovery agents and events

For a new folder containing only disposable text files, on supported NTFS and with an approved recovery certificate plan, use Properties > Advanced > Encrypt contents to secure data, or cipher /e on the test folder; then create a new file there and inspect cipher /c PATH. EFS availability varies by edition and configuration. Inspect certificates with certmgr.msc or Get-ChildItem Cert:\CurrentUser\My (no private-key export). A data recovery agent (DRA) is specified by public-key policy; protect its private key independently. Back up EFS keys through authorized custody before relying on EFS. Test a second account with consent and correct ACLs to distinguish EFS key access from NTFS access.

```powershell
Get-WinEvent -ListLog '*BitLocker*' | Select-Object LogName,IsEnabled
Get-WinEvent -ListLog '*TPM*' | Select-Object LogName,IsEnabled
```

Use the installed BitLocker Management and relevant TPM/boot channels; exact event IDs vary by operation/build. Query channel/provider metadata and read original XML, never secret fields. Log evidence plus status and a successful authorized recovery test are required. A report of enabled encryption is not proof of recovery.

**References:** [BitLocker overview](https://learn.microsoft.com/en-us/windows/security/operating-system-security/data-protection/bitlocker/) · [BitLocker recovery](https://learn.microsoft.com/en-us/windows/security/operating-system-security/data-protection/bitlocker/recovery-overview) · [cipher](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/cipher).
