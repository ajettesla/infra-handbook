# Protect administrative access and test a second session

> **Draft lab** · Ubuntu 24.04 or RHEL 9/10 · Disposable VM with console access · Live test pending

Before changing SSH, sudo or firewall policy, keep console access and an already working session. Use a second terminal for testing with an authorized non-root test account. Check the host key fingerprint through a trusted console. Generate an individual client key with a passphrase and install its public half only. Keep ~/.ssh owned by that user at 0700 and authorized_keys at 0600.

## Lab

```bash
sudo sshd -t
sudo sshd -T | grep -E 'pubkeyauthentication|passwordauthentication|permitrootlogin|allowusers'
sudo visudo -c
sudo -l
timedatectl status
ss -lnt
sudo journalctl -u ssh -u sshd --since '15 minutes ago'
```

## Read the result and recover

Use sshd -T with -C matching the test account and client if Match blocks apply. Verify the second connection and a permitted sudo operation. Use visudo -f for a narrow rule in /etc/sudoers.d. PAM account restrictions and expired identities can reject an otherwise valid key.

On Ubuntu inspect `sudo ufw status verbose`. With firewalld inspect `sudo firewall-cmd --get-active-zones` and `sudo firewall-cmd --zone=ZONE --list-all`. Test a temporary narrowly scoped rule before persisting changes. Verify time synchronization and apply vendor updates using the package lessons. Roll back changed drop-ins from the console, validate and reload the correct service before closing the working session.

## Reference

[Technical documentation](https://man.openbsd.org/sshd_config)

[Linux index](../../overview/docs/00-index.md) · [Read and adjust an AppArmor profile](../../apparmor/docs/01-profiles.md) · [Collect Linux evidence across boots](../../logging/docs/01-journal.md)
