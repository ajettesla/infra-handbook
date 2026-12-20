# SQL Basics — CREATE, INSERT, UPDATE, SELECT

> **Status:** imported · **Source:** Google Docs — "DBMS" (SQL examples) · **Last tested:** — · **Applies to:** MySQL/MariaDB (examples use AUTO_INCREMENT)
> **Files:** `12-databases/sql/config/01-schema.sql`, `02-seed.sql`, `03-queries.sql`, `12-databases/sql/scripts/load-demo.sh`

## Goal

Create a table, insert rows, update data, and query it with filtering, ordering, and `IN`.

## Prerequisites

- A running MySQL/MariaDB (or adapt syntax to your RDBMS)
- A database/schema selected (`USE demo;`)

## Steps

### 1. Create the table

```sql
DROP TABLE student;

CREATE TABLE student (
  student_id INT AUTO_INCREMENT,
  name VARCHAR(20) NOT NULL,
  major VARCHAR(20) DEFAULT ('not decided'),
  gpa DECIMAL(4,2),
  PRIMARY KEY (student_id)
);
```

### 2. Insert rows

```sql
INSERT INTO student (name, major, gpa)
VALUES ('ajet', 'Physics', 10);

INSERT INTO student (name, major, gpa)
VALUES ('ajet', 'Biology', 8.8);

INSERT INTO student (name, major, gpa)
VALUES ('ajet', 'Chemistry', 9);

INSERT INTO student (name, major, gpa)
VALUES ('winner', 'Biology', 8.6);

INSERT INTO student (name, major, gpa)
VALUES ('winner', 'Chemistry', 8.8);

INSERT INTO student (name, major, gpa)
VALUES ('winner', 'Physics', 8.9);

INSERT INTO student (name, major, gpa)
VALUES ('winner', 'English', 9);

INSERT INTO student (name, major, gpa)
VALUES ('winner', 'Telugu', 10);
```

### 3. Update rows

```sql
UPDATE student
SET major = 'phy'
WHERE major = 'physics';
```

> MySQL's default collation is case-insensitive, so `'physics'` matches `'Physics'`. Without a `WHERE` clause, **every** row is updated.

### 4. Query rows

```sql
SELECT student.name, student.gpa
FROM student
ORDER BY name, gpa DESC;

SELECT *
FROM student
WHERE major = 'phy';

SELECT *
FROM student
WHERE name IN ('winner', 'ajet');
```

- `ORDER BY name, gpa DESC` sorts by name ascending, then GPA descending.
- `IN (...)` is shorthand for multiple `OR` conditions.

## Verify

```sql
SHOW TABLES;
DESCRIBE student;
SELECT COUNT(*) FROM student;
SELECT * FROM student;
```

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `AUTO_INCREMENT` error | Running on PostgreSQL/SQL Server | Use `SERIAL`/`GENERATED` or `IDENTITY` instead |
| `UPDATE` changed every row | Missing `WHERE` | Always test the `WHERE` with a `SELECT` first |
| `Table 'student' doesn't exist` | No database selected | `USE <database>;` |
| Duplicate rows after re-running inserts | No unique constraint on name/major | Truncate/recreate in lab (`TRUNCATE TABLE student;`) |

## References

- MySQL: [Tutorial](https://dev.mysql.com/doc/refman/8.0/en/tutorial.html)
- Related: [DBMS basics](../../fundamentals/docs/01-dbms-basics.md)
