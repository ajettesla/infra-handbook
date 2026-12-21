# SQL Basics — CREATE, INSERT, UPDATE, SELECT

The student exercise uses MySQL 8.4 or MariaDB 11.4. To learn SQL without installing a server, start with [the SQLite event lab](../../labs/docs/01-event-lab.md). The SQL below uses MySQL-family syntax.

## Goal

Create a table, insert eight course records, change the two Physics rows and verify the result. Each row describes a course record in a small demonstration. The repeated names do not uniquely identify a person.

## Prerequisites

Use an isolated local server and an account authorized to create a new practice database. Do not use production data. Choose either the loader or the manual exercise. Running both against the same database would repeat the changes.

From a Bash terminal at the checkout root, use an unused database name and your authorized local database username.

```bash
bash 12-databases/sql/scripts/load-demo.sh school_lab lab_admin
```

The client prompts once for the account password. For MariaDB prefix the command with `DB_CLIENT=mariadb`. Use `--socket-auth` as a third argument only when your local server authenticates the OS account without a password. The script uses a Unix socket [local connection through a file path]. To select a different local socket, set MYSQL_UNIX_PORT to its verified path. The database name must start with a letter, contain only letters, digits and underscores and have at most 64 characters.

The loader stops if the database already exists. It never drops a table. SQL files resolve relative to the script so the working directory can change. A later failure can leave an empty database or table because MySQL-family DDL can commit independently. Inspect that database before choosing a fresh name. For manual practice, connect to a private server, run `CREATE DATABASE school_manual;` once, then `USE school_manual;` and verify `SELECT DATABASE();`.

## Steps

### 1. Create the table

Use [the schema](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/sql/config/01-schema.sql) in the new, empty database.

```sql
CREATE TABLE student (
  student_id INT AUTO_INCREMENT,
  name VARCHAR(20) NOT NULL,
  major VARCHAR(20) DEFAULT 'not decided',
  gpa DECIMAL(4,2),
  PRIMARY KEY (student_id),
  CONSTRAINT chk_student_gpa CHECK (gpa BETWEEN 0 AND 10)
) ENGINE=InnoDB;
```

AUTO_INCREMENT supplies an ID. Gaps are possible. DECIMAL(4,2) stores four digits in total with two after the decimal point. The check allows only scores between 0 and 10 when a score is present. NULL remains valid because gpa is optional. Omitting major uses the default. Explicit NULL has a different meaning.

### 2. Insert rows

The [seed file](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/sql/config/02-seed.sql) contains the inserts and the following update. For the manual path type the statements below instead of loading that file.

```sql
START TRANSACTION;
INSERT INTO student (name, major, gpa) VALUES
  ('ajet', 'Physics', 10), ('ajet', 'Biology', 8.8),
  ('ajet', 'Chemistry', 9), ('winner', 'Biology', 8.6),
  ('winner', 'Chemistry', 8.8), ('winner', 'Physics', 8.9),
  ('winner', 'English', 9), ('winner', 'Telugu', 10);
SELECT COUNT(*) AS records FROM student;
```

Expect eight rows. The same connection can read its uncommitted writes. Stop and roll back if the count differs.

### 3. Update rows

```sql
SELECT student_id, name, major FROM student WHERE major = 'Physics';
UPDATE student SET major = 'phy' WHERE major = 'Physics';
SELECT ROW_COUNT() AS changed_rows;
SELECT COUNT(*) AS renamed FROM student WHERE major = 'phy';
```

Expect two matching rows, two changes and two rows under the new value. This lab uses the exact capitalization stored in the seed. Case matching depends on collation [rules for comparing and sorting text]. If the results match, run `COMMIT;`. Otherwise use `ROLLBACK;` while the transaction is open. A later rollback cannot undo a committed change.

### 4. Query rows

```sql
SELECT name, gpa FROM student ORDER BY name, gpa DESC, student_id;
SELECT * FROM student WHERE major = 'phy' ORDER BY student_id;
SELECT * FROM student WHERE name IN ('winner','ajet') ORDER BY student_id;
```

The first result sorts by name, then highest score first within that name. The ID breaks ties. The second result contains two rows. The last matches all eight because both sample names are listed. Compare the [query file](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/sql/config/03-queries.sql).

## Verify

```sql
SELECT DATABASE();
SHOW CREATE TABLE student;
SELECT COUNT(*) AS records, COUNT(DISTINCT name) AS display_names,
       MIN(gpa) AS lowest, MAX(gpa) AS highest FROM student;
START TRANSACTION;
DELETE FROM student WHERE major = 'Telugu';
SELECT COUNT(*) FROM student;
ROLLBACK;
SELECT COUNT(*) FROM student;
```

The summary gives 8, 2, 8.60 and 10.00. The temporary delete reduces the count to seven and rollback restores eight. Repeating the loader against the same database should fail with database already exists. Verify the previous records remain. Remove only the disposable instance when finished or retain it for later lessons.

## Troubleshooting

| Symptom | Check |
|---|---|
| Socket or login error | Verify the local service, socket, OS identity and host part of the database account |
| Existing database | Choose a fresh practice database. Do not drop an unknown object |
| Table missing | Verify the selected database and the first earlier SQL error |
| Unexpected row count | Check the filter, repeated manual inserts and transaction state before committing |
| Check constraint ignored | Inspect the actual server version and table definition. Older engines differ |

## References

[MySQL table creation](https://dev.mysql.com/doc/refman/8.4/en/create-table.html) · [Statements causing implicit commits](https://dev.mysql.com/doc/refman/8.4/en/implicit-commit.html) · [MariaDB transactions](https://mariadb.com/docs/server/reference/sql-statements/transactions) · [Database concepts](../../fundamentals/docs/01-dbms-basics.md)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Install MySQL or MariaDB and create a reader](../../mysql/docs/01-install-users.md) · [Next · Trace errors, slow SQL and account activity](../../mysql/docs/02-logs.md)
