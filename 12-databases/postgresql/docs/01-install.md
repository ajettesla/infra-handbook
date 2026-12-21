# Install PostgreSQL and trace a connection

A PostgreSQL cluster is one server installation's group of databases sharing a data directory and roles. One host can run several clusters. A client selects a server endpoint, one database and a role. Inside that database a schema groups tables and other objects. A socket connection can use a different login rule from a TCP connection on the same machine.

## Create an isolated Ubuntu practice server

Use a disposable Ubuntu Server 24.04 VM, a local console, enough disk space and sudo. Review [APT sources](../../../01-linux/packages/docs/02-apt.md) first. Use the supported distribution package. Confirm the installed major version before applying this PostgreSQL 16 example.

```bash
sudo apt-get update
apt-cache policy postgresql
sudo apt-get install postgresql postgresql-client
pg_lsclusters
systemctl status postgresql --no-pager
sudo -u postgres psql -X -d postgres
```

On Ubuntu, pg_lsclusters identifies the actual version, port, state, owner, data directory and log. The parent service can be active while an individual cluster has problems. For a cluster named 16/main inspect `systemctl status postgresql@16-main` and `journalctl -u postgresql@16-main`. Substitute the reported name. A client package alone cannot provide a server.

At the psql prompt, backslash commands are client commands. SQL uses a semicolon.

```postgresql
\conninfo
\l
SELECT version(), current_database(), current_user, session_user;
SHOW data_directory;
SHOW config_file;
SHOW hba_file;
SHOW listen_addresses;
SHOW port;
SHOW search_path;
SELECT inet_client_addr(), inet_server_port();
```

A NULL client address can mean a local socket. Verify the actual server before relying on a familiar database name. Leave with `\q`. The OS user postgres and the database role postgres are separate identities that commonly match under local peer authentication.

## Decide which connection should work

The server needs a listener and a network path. pg_hba.conf [host-based authentication rules] then selects the first matching record for connection type, database, user and address. A failed authentication does not proceed to a later rule. Permissions inside a database are another separate decision.

For local labs keep the existing local listener and administrator console. For an approved remote deployment use a narrowly scoped network rule, TLS with a trusted certificate, a role with LOGIN, an approved authentication method and an explicit database grant. One illustrative record for an authorized application subnet follows. Do not replace your administrative path with it.

```text
hostssl  practice  ingest_login  192.0.2.0/28  scram-sha-256
```

Inspect `SELECT line_number,type,database,user_name,address,auth_method,error FROM pg_hba_file_rules ORDER BY line_number;` as a permitted administrator. Back up the old configuration, resolve parse errors and reload with `SELECT pg_reload_conf();`. Listener changes can require a restart. Test a second session, certificate hostname validation and the intended denial before closing the console. Restore the earlier rules and reload if the application cannot connect.

## Run a second isolated check

With the server tools in PATH and a non-root account on Linux, run the helper from the checkout. It creates its own temporary cluster with peer authentication, a private socket and no TCP listener. It tests role grants, reports, a denied write and a restore, then stops the temporary server. The helper does not target the installed service.

```bash
export PATH="/usr/lib/postgresql/16/bin:$PATH"
bash 12-databases/postgresql/scripts/check-postgres.sh
```

## References

[Ubuntu PostgreSQL](https://documentation.ubuntu.com/server/how-to/databases/install-postgresql/) · [Authentication rules](https://www.postgresql.org/docs/16/auth-pg-hba-conf.html) · [TLS client verification](https://www.postgresql.org/docs/16/libpq-ssl.html) · [psql](https://www.postgresql.org/docs/16/app-psql.html)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Read query plans and design indexes](../../performance/docs/01-indexes.md) · [Next · Create a PostgreSQL database and delegate access](02-roles.md)
