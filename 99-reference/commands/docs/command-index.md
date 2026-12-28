# Command Index

Find the command when you know the task but not the tool.

| I want to... | Command | Guide |
|---|---|---|
| check disk usage | `df -h`, `du -sh *` | [Linux](../../../01-linux/overview/docs/00-index.md) |
| check listening ports | `ss -tulpn` | [Linux](../../../01-linux/overview/docs/00-index.md) |
| list VLANs on a switch | `show vlan brief` | [Cisco IOS](../../../03-networking/overview/docs/00-index.md#part-5-switch) |
| check routes on a router | `show ip route` | [Cisco IOS](../../../03-networking/overview/docs/00-index.md#part-6-route) |
| list pods in all namespaces | `kubectl get pods -A` | [Kubernetes](../../../04-kubernetes/overview/docs/00-index.md) |
| format Terraform | `terraform fmt -recursive` | [Terraform](../../../05-infrastructure-automation/terraform/docs/00-index.md) |
| run a playbook | `ansible-playbook -i inventory site.yml` | [Ansible](../../../05-infrastructure-automation/ansible/docs/00-index.md) |
| practice SQL without a server | `python3 12-databases/labs/scripts/event-lab.py shell` | [Sign-in lab](../../../12-databases/labs/docs/01-event-lab.md) |
| check missing hosts and arrival gaps | `python3 12-databases/labs/scripts/event-lab.py reports` | [Window functions](../../../12-databases/sql/docs/06-windows.md) |
| find PostgreSQL settings | `SHOW config_file;`, `SHOW hba_file;` | [PostgreSQL](../../../12-databases/postgresql/docs/01-install.md) |
| verify a MySQL account | `SELECT USER(), CURRENT_USER();`, `SHOW GRANTS;` | [Database identities](../../../12-databases/mysql/docs/01-install-users.md) |
| check SQL Server audit status | `SELECT name, status_desc FROM sys.dm_server_audit_status;` | [SQL Server Audit](../../../12-databases/sql-server/docs/02-audit.md) |
| review a change before committing | `git diff --cached`, `git diff --cached --check` | [Staging](../../../13-version-control/git/docs/00-first-repository.md) |
| understand a rejected push | `git fetch origin`, `git log --left-right --oneline HEAD...origin/main` | [Remotes](../../../13-version-control/collaboration/docs/01-remotes.md) |
| find the first failing commit | `git bisect start`, `git bisect run` | [History investigation](../../../13-version-control/recovery/docs/02-investigate.md) |
| locate a previous branch tip | `git reflog show HEAD` | [Recovery](../../../13-version-control/recovery/docs/01-undo.md) |
| trace a pull request to its build | `gh pr view`, `gh run list` | [Audit and detection](../../../13-version-control/logging/docs/01-audit-and-detection.md) |
| check interface and its owner | `ip -br link`, `ethtool -i $NIC` | [Linux networking N01](../../../01-linux/networking/docs/01-links.md) |
| address a private link and inspect neighbors | `ip netns add`, `ip addr add` | [Linux networking N02](../../../01-linux/networking/docs/02-addresses.md) |
| persist a network and recover safely | `nmcli`, `networkctl` | [Linux networking N03](../../../01-linux/networking/docs/03-persistence.md) |
| trace a Windows service from config to events | `Get-Service`, `Get-EventLog` | [Windows services N01](../../../02-windows/services/docs/services-complete.md) |
| parse Windows events by field name | `Get-WinEvent -FilterHashtable` | [Windows PowerShell N09](../../../02-windows/powershell/docs/powershell-complete.md#105-extract-named-fields-from-xml) |
| schedule a report and detect stale output | `Get-ScheduledTask`, `Get-ScheduledTaskInfo` | [Windows scheduled tasks N01](../../../02-windows/scheduled-tasks/docs/scheduled-tasks-complete.md#52-read-the-exact-task-path-in-the-logs) |
| trace a file request from client to server | `tracert`, `tracepath` | [Networking book N04](../../../03-networking/overview/docs/00-index.md#part-4-build) |
| investigate nine sign-ins offline | `python3 12-databases/labs/scripts/event-lab.py shell` | [Sign-in lab](../../../12-databases/labs/docs/01-event-lab.md) |

> Add a row every time you look something up twice.
