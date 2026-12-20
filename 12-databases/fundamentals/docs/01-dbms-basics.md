# DBMS Basics

> **Status:** imported · **Source:** Google Docs — "DBMS" · **Last tested:** — · **Applies to:** general database concepts

## Goal

Understand what a database management system (DBMS) is, the difference between relational (SQL) and non-relational (NoSQL) databases, and the four categories of SQL statements.

## Prerequisites

- None — conceptual guide

## Steps

### 1. What a DBMS does

A **DBMS** maintains a database. Any DBMS supports **CRUD**: Create, Read, Update, Delete. It stores data in a structured way and provides a language/interface to query and administer it.

### 2. Two main types of databases

| Type | Examples | Data model |
|---|---|---|
| **Relational (SQL)** | MySQL, PostgreSQL, MariaDB, SQL Server, Oracle | Tables with rows/columns, fixed schema, managed by an RDBMS |
| **Non-relational (NoSQL)** | MongoDB, DynamoDB, Apache Cassandra, Redis (varies) | Documents (JSON/XML), key-value, wide-column, graph — schema-flexible |

Queries for specific information are sent to the DBMS in whatever query language it supports (SQL for RDBMS, a driver/API or query language for NoSQL).

### 3. RDBMS and SQL

An **RDBMS** (relational database management system) uses **SQL** (Structured Query Language):

- standard language for interacting with RDBMS
- performs CRUD operations and administrative tasks (user management, security, backups)
- defines tables and structures
- **portability warning:** SQL written for one RDBMS is not always portable to another without modification (dialects differ)

### 4. SQL is a hybrid language — 4 in 1

| Category | Full name | What it covers |
|---|---|---|
| DQL | Data Query Language | Retrieving data — `SELECT` |
| DDL | Data Definition Language | Defining structures — `CREATE`, `ALTER`, `DROP` |
| DML | Data Manipulation Language | Changing data — `INSERT`, `UPDATE`, `DELETE` |
| DCL | Data Control Language | Permissions — `GRANT`, `REVOKE` |

A **query** is a set of instructions telling the RDBMS what information to return.

## Verify

```sql
SELECT version();
SHOW DATABASES;
```

(Exact syntax varies by RDBMS — e.g., `SELECT @@version;` on MySQL/SQL Server.)

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| SQL from another database fails | Dialect differences | Check your RDBMS documentation for syntax |
| Table already exists on `CREATE` | Re-running a script | Use `IF NOT EXISTS` or drop first in lab |

## References

- [W3Schools SQL Tutorial](https://www.w3schools.com/sql/)
- Related: [SQL basics](../../sql/docs/02-sql-basics.md)
