# Use Redis keys, expiry and persistence

Redis stores values by key. Strings can hold a cached result or counter. Hashes group related fields, sets track unique members and sorted sets order members by a score. A cache can rebuild a missing value from another system. A queue or primary datastore has a stricter recovery requirement. Decide which use applies before configuring eviction [removal of entries under memory pressure].

## Work in a disposable instance

Use an authenticated redis-cli session on an isolated instance. Limit the practice account to the relevant commands and key prefix. Use an unused suffix for each run. A shared logical database number is insufficient separation for administrative work.

```text
EXISTS handbook:run42:summary
SET handbook:run42:summary 9 NX EX 60
GET handbook:run42:summary
SET handbook:run42:summary 100 NX EX 60
GET handbook:run42:summary
TTL handbook:run42:summary
```

Continue past EXISTS only when it returns zero. NX creates the value only when the key is absent. EX assigns an expiry in seconds as part of the same operation. The first write returns OK. The second write should return nil before expiry. Both reads should show 9. After more than a minute run GET and TTL again. Missing keys return nil and TTL returns −2. A value of −1 means the key exists with no expiry.

A missing key alone cannot distinguish expiry, eviction, explicit deletion, another server or an earlier failed write. If an application refreshes the cache with a plain SET, an old expiry can be lost. Set an explicit expiry on replacement. Compare a cache miss with a real source lookup and bound concurrent refreshes when a popular key expires.

## Check operational signals

From a separately authorized monitoring connection examine these read-only reports. Avoid collecting raw command arguments outside the protected lab.

```text
INFO memory
INFO stats
INFO persistence
INFO replication
SLOWLOG LEN
```

Track changes in expired_keys, evicted_keys, keyspace_hits and keyspace_misses over an interval. Inspect memory limits and policy, status of the last save or rewrite and replica state. SLOWLOG measures command execution and excludes client communication. Application latency can be high while the slow log stays empty. A slow-command record can expose values, and it cannot provide a full account history.

RDB snapshots capture a point in time. AOF [append-only file] records write operations with a configured flush policy. Review the tolerated loss window and test rebuilding from a protected copy in an isolated service. A replica can copy an accidental deletion. For a pure cache, test the load on the source after an empty restart. Let the lab key expire. A database-wide flush is unnecessary.

## References

[Redis SET](https://redis.io/docs/latest/commands/set/) · [TTL](https://redis.io/docs/latest/commands/ttl/) · [Persistence](https://redis.io/docs/latest/operate/oss_and_stack/management/persistence/) · [Slow log](https://redis.io/docs/latest/commands/slowlog-get/)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Model documents and inspect a MongoDB query](01-mongodb.md) · [Next · From operational tables to log analytics](../../analytics/docs/01-warehouse.md)
