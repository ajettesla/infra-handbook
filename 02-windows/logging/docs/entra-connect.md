# Entra Connect Sync operations

**How-to** · Advanced · Entra Connect Sync  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A completed import does not prove that a directory change reached the cloud. Follow the export step.

## Prerequisites

Use the active synchronization server. Confirm the environment uses Connect Sync before choosing these tools.

Start with read access. Keep the service settings and any exports private. Only run optional changes in an isolated practice environment.

## Steps

On the active sync server inspect `Get-Service ADSync` and, in the installed ADSync module, `Get-ADSyncScheduler | Format-List SyncCycleEnabled,StagingModeEnabled,NextSyncCycleStartTimeInUTC`. Confirm the active server and configured interval. A staging server normally skips exports. This lab concerns Entra Connect Sync, not the separate Cloud Sync agent.

1. Open **Synchronization Service Manager → Operations** with authorized sync access. Pick a scheduled run. Record the connector [link to a directory], partition, start and end times, run profile and result.
2. Follow import → synchronization → export. Inspect changed counts and open the relevant error list for a known test object. Use a permitted, in-scope lab description change only if that attribute is part of the configured flow. Verify the target independently. A successful import proves only the first stage.
3. Look in Application on this host. Discover actual provider names with `(Get-WinEvent -ListLog Application).ProviderNames | Where-Object { $_ -match 'ADSync|Directory Synchronization|Azure AD Connect' }`. Use the returned names in a provider/time filter. Correlate sync engine failures with the Operations record and separate tenant audit history.
4. Preserve run evidence before history cleanup. Investigate stale cycles, repeated export failures or a sudden unexpected change in counts. Avoid forcing full syncs or changing staging mode for a test.

## What you should see

Follow one scheduled cycle from connector and run profile to import, synchronization and export results. Verify the change at the destination.

## If it goes wrong

Identify staging mode and export errors. Distinguish filtering from failed synchronization and from a separate sign-in failure.

## Restore and verify

No sync settings need changing. Protect run history and leave the schedule intact.

## References

- [Connect Sync operations](https://learn.microsoft.com/en-us/entra/identity/hybrid/connect/how-to-connect-sync-service-manager-ui-operations)

---

**Next** · [6.33 · Exchange Server audit and transport logs](exchange.md)
