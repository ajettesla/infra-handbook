# Model documents and inspect a MongoDB query

A MongoDB collection holds BSON documents [typed records that can contain arrays and nested objects]. A flexible document structure still needs rules. Store fields used together and bounded in size in one document. Keep growing histories or independently updated objects in separate collections. An array of every sign-in on a host grows indefinitely. One document per sign-in gives an independent identity and a useful retention unit.

## Practice using mongosh

Use an authenticated connection to an isolated MongoDB deployment with permission to create a collection and indexes only in a fresh practice database. Confirm the current host and database before running a statement. In mongosh select `use hb_events_lab`. If the collection already exists choose a new lab database. The sample times use actual dates.

```javascript
db.getName()
db.getCollectionNames()
db.createCollection("signins")
db.signins.insertMany([
  { _id: 101, host: "dc01", actor: "alex", result: "FAIL",
    occurred: ISODate("2025-01-01T00:00:00Z"), source: { record: 1 } },
  { _id: 102, host: "dc01", actor: "alex", result: "FAIL",
    occurred: ISODate("2025-01-01T00:00:10Z"), source: { record: 2 } },
  { _id: 104, host: "dc01", actor: "alex", result: "OK",
    occurred: ISODate("2025-01-01T00:00:45Z"), source: { record: 4 } }
])
db.signins.createIndex({host: 1, "source.record": 1}, {unique: true})
db.signins.createIndex({host: 1, occurred: -1})
db.signins.find({host: "dc01"}, {actor: 1, result: 1}).sort({occurred: -1}).limit(2)
db.signins.aggregate([
  {$match: {host: "dc01"}},
  {$group: {_id: "$result", events: {$sum: 1}}},
  {$sort: {_id: 1}}
])
db.signins.find({host:"dc01"}).sort({occurred:-1}).explain("executionStats")
```

Expect IDs 104 and 102, then two failures and one success. This is a three-document subset. Compare nReturned with totalDocsExamined and totalKeysExamined. A small collection can favor a collection scan. The uniqueness rule models only the simplified source identity. Before applying it to existing data, check missing fields and duplicates. Use validation rules to enforce required fields and types.

## Operate the collection

A write to one document is atomic. Consider the cost of transactions for cross-document requirements. Replica sets, write concern [the acknowledgement a write requests] and read preference [where the driver reads] affect durability and freshness. Prove behavior during a practice election before depending on a secondary for a recent write.

Diagnostic logs can explain connection and query issues. Check audit feature availability for the actual edition and deployment. On a supported installation configure an approved destination and filter before testing a login and read. Verify authorization-success coverage explicitly. Review sensitive fields and replay after rollover. For backups use the supported consistent snapshot or backup procedure for your topology and restore to a separate deployment. Validate the indexes as well as counts. Retire only the dedicated lab data.

## References

[Data modeling](https://www.mongodb.com/docs/manual/data-modeling/) · [Indexes](https://www.mongodb.com/docs/manual/core/indexes/) · [Explain](https://www.mongodb.com/docs/manual/reference/method/db.collection.explain/) · [Auditing](https://www.mongodb.com/docs/manual/core/auditing/)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Replication, failover and disaster recovery](../../operations/docs/02-availability.md) · [Next · Use Redis keys, expiry and persistence](02-redis.md)
