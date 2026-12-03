# Deltas: how a schema or API change is shown

The one owner of this shape. A sketch, the `spec.md` "Changes" section, a breaking-contract warning and a ticket all
show a change this way. Deltas only: an unchanged table, column or endpoint is never shown.

## Schema

- **New column:** one line in a `sql` block, `<table>.<column>  <type>  <null | not null default x>  -- <why>`, then
  one line on what existing rows get: null (and what null means), a default, or a backfill and its source.
- **New table:** one `sql` block with each column's type and nullability, the primary key, foreign keys, unique and
  check constraints, and indexes. A `--` comment only where the why is not obvious; an index names the query it
  serves. One line after the block: what one row is, who writes it, how long rows live.
- **Changed column** (type, nullability, rename, meaning): `before → after` in one line, then the migration order
  (add, backfill, switch readers, drop the old) with the release each step ships in, then every reader.
- **Dropped column or table:** its last reader, and the release order that removes the readers first.
- **New enum or status value:** every consumer that switches on it; an exhaustive `when`/`switch` makes it breaking.
- **Index alone:** the query it serves and the table's row count.

## API

One `jsonc` block per endpoint; endpoints with the same bodies share a block, one `METHOD /path` line each:

```jsonc
POST /api/v1/orders?dryRun=true
{
  "itemId": "b3f1c2d4-0000-4000-8000-000000000001",
  "quantity": 2
}
201 Created
{
  "orderId": "7a9e5b10-0000-4000-8000-000000000002",
  "status": "PENDING"
}
```

- No base URL. `GET` and `DELETE` have no request body; query parameters sit on the path line. Bodies are
  pretty-printed with a 2-space indent, never one line.
- **New endpoint:** full bodies with example values derived from the rules, never `"string"` placeholders.
- **Changed endpoint:** only the touched part, `...` for the rest; each touched field ends with `// new`,
  `// was: <old>` or `// removed`.
- **New error:** its own status line and body, per [`rules/api-errors.md`](../../../../rules/api-errors.md).
- **Above each block, one line:** `additive` or `breaking`, and the consumer that must act or can use it.
- **Event or message payload:** the same shape with `TOPIC <name>` on line 1 instead of the path.

A tracker that breaks code blocks (splits on a blank line, strips comments) follows its own quirk rule on top of this
shape; the shape itself does not change.
