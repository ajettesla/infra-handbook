# Install MySQL or MariaDB and create a reader

The server owns the data directory and accepts connections. The mysql or mariadb program is just a client. A Unix socket uses a local filesystem path. TCP uses an address and port. Choosing a socket determines the transport. The server still selects an account and its authentication method.

## Prepare a local server

Use one fresh Ubuntu VM per product. Inspect the package candidate and source before installing. Distribution versions can differ from the tested container versions, MySQL 8.4 and MariaDB 11.4. For MySQL on Ubuntu, use the following sequence.

```bash
sudo apt update
apt-cache policy mysql-server mariadb-server
sudo apt install mysql-server
sudo systemctl status mysql --no-pager
sudo ss -lntp
sudo mysql --protocol=SOCKET
```

For MariaDB install mariadb-server instead, inspect the mariadb unit and use `sudo mariadb --protocol=SOCKET` if your distribution enables local administrator authentication. If login fails, follow the chosen package's administrator setup. Keep the VM isolated and confirm listener addresses, including any additional protocol ports. Do not change root authentication just to make a client connect.

```sql
SELECT VERSION(), USER(), CURRENT_USER(), DATABASE();
SHOW VARIABLES WHERE Variable_name IN
 ('socket','port','bind_address','datadir','default_storage_engine','sql_mode');
SHOW GRANTS;
```

USER() reports the client identity and origin. CURRENT_USER() identifies the matched account in this top-level query. A user name and host together identify a MySQL-family account. Check the actual account when changing between localhost, a TCP address and a remote client. DATABASE() is NULL until a database is selected.

## Grant access to a single table

Create school_lab using [the student exercise](../../sql/docs/02-sql-basics.md). On MySQL 8.4 an authorized administrator can generate a unique password with the next statement. It returns the secret once. Use a private terminal with no recording and store it in a secret manager.

```sql
CREATE USER 'course_reader'@'localhost' IDENTIFIED BY RANDOM PASSWORD;
```

On MariaDB, provision a separate local account using the supported authentication method for that installation. For a Linux VM with the unix_socket plugin active and a matching dedicated OS user named course_reader, use `CREATE USER 'course_reader'@'localhost' IDENTIFIED VIA unix_socket;`. Run the client as that OS user. Do not mix the two creation statements.

```sql
GRANT SELECT ON school_lab.student TO 'course_reader'@'localhost';
SHOW GRANTS FOR 'course_reader'@'localhost';
```

Open another terminal as the reader. For MySQL use `mysql --protocol=SOCKET -u course_reader -p school_lab`. Use the matching MariaDB client and omit -p for OS authentication. Check the active identity before testing.

```sql
SELECT CURRENT_USER(), COUNT(*) FROM student;
START TRANSACTION;
DELETE FROM student WHERE student_id=1;
ROLLBACK;
```

Run individually. Expect eight and a DELETE permission error, then issue ROLLBACK even if the delete unexpectedly succeeded. Investigate other roles if the delete worked. In the administrator session use `REVOKE SELECT ON school_lab.student FROM 'course_reader'@'localhost';`, reconnect and confirm the read fails. SQL account commands update grants directly. Manually modifying system tables or issuing a routine FLUSH PRIVILEGES is unnecessary here.

## References

[Ubuntu MySQL](https://documentation.ubuntu.com/server/how-to/databases/install-mysql/) · [MySQL account names](https://dev.mysql.com/doc/refman/8.4/en/account-names.html) · [CREATE USER](https://dev.mysql.com/doc/refman/8.4/en/create-user.html) · [GRANT](https://dev.mysql.com/doc/refman/8.4/en/grant.html) · [MariaDB socket authentication](https://mariadb.com/docs/server/reference/plugins/authentication-plugins/authentication-plugin-unix-socket)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Restore a PostgreSQL database and plan point-in-time recovery](../../postgresql/docs/04-recovery.md) · [Next · SQL Basics — CREATE, INSERT, UPDATE, SELECT](../../sql/docs/02-sql-basics.md)
