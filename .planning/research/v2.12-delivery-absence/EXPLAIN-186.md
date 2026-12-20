# EXPLAIN-186: delivery absence read model cost

server_version: 14.17 (Homebrew)
date: 2026-12-11
requested tenant-a rows: 1000000; runs per query: 5
as_of: 2026-12-10T12:00:00.000000Z

V07 decision: skip (rule: add if candidate p50 > 250 ms or filter removes > 0.5 of fetched rows; candidate p50 117.11 ms <= 250 ms and removal ratio 0.23 <= 0.5; stuck-queued ratio 1.00 (informational only))

## Measurements

### Scenario A (spread over 365 days)

- tenant-a rows: 1000040
- total rows: 1200040
- read_tenant/1 end to end (ms): 142.55, 154.27, 149.72, 142.25, 142.50

#### dispatched_unconfirmed_count

- runs (ms): 31.11, 12.04, 10.47, 12.30, 11.05
- cold first run (ms): 31.11
- warm p50 (ms): 11.54
- rows removed by filter vs returned: 4464 vs 14900

```
Aggregate  (cost=27814.72..27814.73 rows=1 width=16) (actual time=62.163..62.164 rows=1 loops=1)
  ->  Bitmap Heap Scan on mailglass_deliveries m0  (cost=652.13..27814.66 rows=12 width=24) (actual time=2.623..61.649 rows=14900 loops=1)
        Recheck Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-03 12:00:00'::timestamp without time zone))
        Filter: ((dispatched_at IS NOT NULL) AND (delivered_at IS NULL) AND (NOT terminal) AND ((status)::text = ANY ('{sent,dispatched}'::text[])) AND (dispatched_at >= '2026-12-03 12:00:00'::timestamp without time zone) AND (dispatched_at <= '2026-12-09 12:00:00'::timestamp without time zone) AND (last_event_type <> ALL ('{bounced,rejected,complained,unsubscribed,failed,opened,clicked}'::text[])))
        Rows Removed by Filter: 4464
        Heap Blocks: exact=13271
        ->  Bitmap Index Scan on mailglass_deliveries_tenant_recent_idx  (cost=0.00..652.13 rows=18370 width=0) (actual time=1.625..1.626 rows=19364 loops=1)
              Index Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-03 12:00:00'::timestamp without time zone))
Planning Time: 0.620 ms
Execution Time: 62.205 ms
```

#### dispatched_unconfirmed_sample

- runs (ms): 12.62, 10.34, 10.41, 10.66, 10.31
- cold first run (ms): 12.62
- warm p50 (ms): 10.38
- rows removed by filter vs returned: 4464 vs 14900

```
Limit  (cost=27814.88..27814.91 rows=12 width=24) (actual time=10.074..10.075 rows=20 loops=1)
  ->  Sort  (cost=27814.88..27814.91 rows=12 width=24) (actual time=10.073..10.074 rows=20 loops=1)
        Sort Key: dispatched_at, id
        Sort Method: top-N heapsort  Memory: 27kB
        ->  Bitmap Heap Scan on mailglass_deliveries m0  (cost=652.13..27814.66 rows=12 width=24) (actual time=2.208..9.499 rows=14900 loops=1)
              Recheck Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-03 12:00:00'::timestamp without time zone))
              Filter: ((dispatched_at IS NOT NULL) AND (delivered_at IS NULL) AND (NOT terminal) AND ((status)::text = ANY ('{sent,dispatched}'::text[])) AND (dispatched_at >= '2026-12-03 12:00:00'::timestamp without time zone) AND (dispatched_at <= '2026-12-09 12:00:00'::timestamp without time zone) AND (last_event_type <> ALL ('{bounced,rejected,complained,unsubscribed,failed,opened,clicked}'::text[])))
              Rows Removed by Filter: 4464
              Heap Blocks: exact=13271
              ->  Bitmap Index Scan on mailglass_deliveries_tenant_recent_idx  (cost=0.00..652.13 rows=18370 width=0) (actual time=1.183..1.183 rows=19364 loops=1)
                    Index Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-03 12:00:00'::timestamp without time zone))
Planning Time: 0.134 ms
Execution Time: 10.112 ms
```

#### stuck_queued_count

- runs (ms): 46.74, 56.21, 51.02, 53.80, 48.21
- cold first run (ms): 46.74
- warm p50 (ms): 52.41
- rows removed by filter vs returned: 82328 vs 40

```
Aggregate  (cost=33131.20..33131.21 rows=1 width=16) (actual time=54.529..54.530 rows=1 loops=1)
  ->  Bitmap Heap Scan on mailglass_deliveries m0  (cost=2835.35..33131.19 rows=3 width=24) (actual time=54.521..54.525 rows=40 loops=1)
        Recheck Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-11-10 12:00:00'::timestamp without time zone))
        Filter: ((inserted_at <= '2026-12-10 11:45:00'::timestamp without time zone) AND ((status)::text = 'queued'::text))
        Rows Removed by Filter: 82328
        Heap Blocks: exact=23209
        ->  Bitmap Index Scan on mailglass_deliveries_tenant_recent_idx  (cost=0.00..2835.35 rows=80292 width=0) (actual time=5.544..5.544 rows=82368 loops=1)
              Index Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-11-10 12:00:00'::timestamp without time zone))
Planning Time: 0.064 ms
Execution Time: 54.543 ms
```

#### stuck_queued_sample

- runs (ms): 53.07, 46.40, 49.61, 48.59, 52.84
- cold first run (ms): 53.07
- warm p50 (ms): 49.10
- rows removed by filter vs returned: 82328 vs 40

```
Limit  (cost=33131.21..33131.22 rows=3 width=24) (actual time=55.467..55.469 rows=20 loops=1)
  ->  Sort  (cost=33131.21..33131.22 rows=3 width=24) (actual time=55.466..55.467 rows=20 loops=1)
        Sort Key: inserted_at, id
        Sort Method: quicksort  Memory: 28kB
        ->  Bitmap Heap Scan on mailglass_deliveries m0  (cost=2835.35..33131.19 rows=3 width=24) (actual time=55.454..55.458 rows=40 loops=1)
              Recheck Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-11-10 12:00:00'::timestamp without time zone))
              Filter: ((inserted_at <= '2026-12-10 11:45:00'::timestamp without time zone) AND ((status)::text = 'queued'::text))
              Rows Removed by Filter: 82328
              Heap Blocks: exact=23209
              ->  Bitmap Index Scan on mailglass_deliveries_tenant_recent_idx  (cost=0.00..2835.35 rows=80292 width=0) (actual time=5.169..5.169 rows=82368 loops=1)
                    Index Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-11-10 12:00:00'::timestamp without time zone))
Planning Time: 0.069 ms
Execution Time: 55.486 ms
```


### Scenario B (spread over 30 days)

- tenant-a rows: 1000040
- total rows: 1200040
- read_tenant/1 end to end (ms): 382.42, 372.53, 368.50, 371.66, 395.18

#### dispatched_unconfirmed_count

- runs (ms): 143.97, 126.87, 104.15, 107.35, 282.07
- cold first run (ms): 143.97
- warm p50 (ms): 117.11
- rows removed by filter vs returned: 17816 vs 60107

```
Finalize Aggregate  (cost=41046.29..41046.30 rows=1 width=16) (actual time=278.252..280.431 rows=1 loops=1)
  ->  Gather  (cost=41046.07..41046.28 rows=2 width=16) (actual time=278.105..280.426 rows=3 loops=1)
        Workers Planned: 2
        Workers Launched: 2
        ->  Partial Aggregate  (cost=40046.07..40046.08 rows=1 width=16) (actual time=275.521..275.522 rows=1 loops=3)
              ->  Parallel Bitmap Heap Scan on mailglass_deliveries m0  (cost=8384.40..40014.07 rows=6401 width=24) (actual time=92.042..272.719 rows=60107 loops=3)
                    Recheck Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-03 12:00:00'::timestamp without time zone))
                    Filter: ((dispatched_at IS NOT NULL) AND (delivered_at IS NULL) AND (NOT terminal) AND ((status)::text = ANY ('{sent,dispatched}'::text[])) AND (dispatched_at >= '2026-12-03 12:00:00'::timestamp without time zone) AND (dispatched_at <= '2026-12-09 12:00:00'::timestamp without time zone) AND (last_event_type <> ALL ('{bounced,rejected,complained,unsubscribed,failed,opened,clicked}'::text[])))
                    Rows Removed by Filter: 17816
                    Heap Blocks: exact=8392
                    ->  Bitmap Index Scan on mailglass_deliveries_tenant_recent_idx  (cost=0.00..8380.56 rows=235213 width=0) (actual time=92.019..92.022 rows=233769 loops=1)
                          Index Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-03 12:00:00'::timestamp without time zone))
Planning Time: 0.346 ms
Execution Time: 280.471 ms
```

#### dispatched_unconfirmed_sample

- runs (ms): 115.29, 155.67, 161.80, 152.98, 186.90
- cold first run (ms): 115.29
- warm p50 (ms): 158.74
- rows removed by filter vs returned: 17816 vs 60107

```
Limit  (cost=41184.42..41186.75 rows=20 width=24) (actual time=111.321..113.771 rows=20 loops=1)
  ->  Gather Merge  (cost=41184.42..42678.09 rows=12802 width=24) (actual time=111.320..113.769 rows=20 loops=1)
        Workers Planned: 2
        Workers Launched: 2
        ->  Sort  (cost=40184.40..40200.40 rows=6401 width=24) (actual time=108.894..108.896 rows=17 loops=3)
              Sort Key: dispatched_at, id
              Sort Method: top-N heapsort  Memory: 27kB
              Worker 0:  Sort Method: top-N heapsort  Memory: 27kB
              Worker 1:  Sort Method: top-N heapsort  Memory: 27kB
              ->  Parallel Bitmap Heap Scan on mailglass_deliveries m0  (cost=8384.40..40014.07 rows=6401 width=24) (actual time=22.571..105.059 rows=60107 loops=3)
                    Recheck Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-03 12:00:00'::timestamp without time zone))
                    Filter: ((dispatched_at IS NOT NULL) AND (delivered_at IS NULL) AND (NOT terminal) AND ((status)::text = ANY ('{sent,dispatched}'::text[])) AND (dispatched_at >= '2026-12-03 12:00:00'::timestamp without time zone) AND (dispatched_at <= '2026-12-09 12:00:00'::timestamp without time zone) AND (last_event_type <> ALL ('{bounced,rejected,complained,unsubscribed,failed,opened,clicked}'::text[])))
                    Rows Removed by Filter: 17816
                    Heap Blocks: exact=8682
                    ->  Bitmap Index Scan on mailglass_deliveries_tenant_recent_idx  (cost=0.00..8380.56 rows=235213 width=0) (actual time=22.409..22.412 rows=233769 loops=1)
                          Index Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-03 12:00:00'::timestamp without time zone))
Planning Time: 0.132 ms
Execution Time: 113.791 ms
```

#### stuck_queued_count

- runs (ms): 66.80, 53.13, 73.91, 56.15, 63.44
- cold first run (ms): 66.80
- warm p50 (ms): 59.80
- rows removed by filter vs returned: 400000 vs 13

```
Finalize Aggregate  (cost=39567.76..39567.77 rows=1 width=16) (actual time=60.230..62.300 rows=1 loops=1)
  ->  Gather  (cost=39567.54..39567.75 rows=2 width=16) (actual time=60.166..62.298 rows=3 loops=1)
        Workers Planned: 2
        Workers Launched: 2
        ->  Partial Aggregate  (cost=38567.54..38567.55 rows=1 width=16) (actual time=57.770..57.771 rows=1 loops=3)
              ->  Parallel Seq Scan on mailglass_deliveries m0  (cost=0.00..38567.33 rows=42 width=24) (actual time=57.766..57.767 rows=13 loops=3)
                    Filter: ((inserted_at <= '2026-12-10 11:45:00'::timestamp without time zone) AND (last_event_at >= '2026-11-10 12:00:00'::timestamp without time zone) AND (tenant_id = 'tenant-a'::text) AND ((status)::text = 'queued'::text))
                    Rows Removed by Filter: 400000
Planning Time: 0.107 ms
Execution Time: 62.318 ms
```

#### stuck_queued_sample

- runs (ms): 59.49, 54.78, 66.05, 64.06, 61.19
- cold first run (ms): 59.49
- warm p50 (ms): 62.63
- rows removed by filter vs returned: 400000 vs 13

```
Limit  (cost=39568.47..39570.81 rows=20 width=24) (actual time=60.420..62.382 rows=20 loops=1)
  ->  Gather Merge  (cost=39568.47..39578.28 rows=84 width=24) (actual time=60.419..62.380 rows=20 loops=1)
        Workers Planned: 2
        Workers Launched: 2
        ->  Sort  (cost=38568.45..38568.56 rows=42 width=24) (actual time=58.388..58.389 rows=11 loops=3)
              Sort Key: inserted_at, id
              Sort Method: quicksort  Memory: 25kB
              Worker 0:  Sort Method: quicksort  Memory: 26kB
              Worker 1:  Sort Method: quicksort  Memory: 27kB
              ->  Parallel Seq Scan on mailglass_deliveries m0  (cost=0.00..38567.33 rows=42 width=24) (actual time=58.317..58.319 rows=13 loops=3)
                    Filter: ((inserted_at <= '2026-12-10 11:45:00'::timestamp without time zone) AND (last_event_at >= '2026-11-10 12:00:00'::timestamp without time zone) AND (tenant_id = 'tenant-a'::text) AND ((status)::text = 'queued'::text))
                    Rows Removed by Filter: 400000
Planning Time: 0.077 ms
Execution Time: 62.397 ms
```


## Caveats

- Single local server, warm cache, no concurrent write load.
- Numbers are indicative: local Postgres version above; CI uses Postgres 16.
- Rows removed and rows are per-loop figures from EXPLAIN ANALYZE; parallel plans report per-worker averages.
- The decision uses the scenario with the higher candidate p50. The stuck-queued ratio is informational; a partial index on status queued is a later option and is not shipped.
- The Cleanup line below is local self-attested evidence (the task that dropped the database also wrote it); it is not CI-attested.

Cleanup: dropped mailglass_test_explain_186; pg_database count after drop: 0
