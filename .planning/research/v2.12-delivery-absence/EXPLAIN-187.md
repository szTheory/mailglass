# EXPLAIN-187: delivery absence verdict query cost

server_version: 14.17 (Homebrew)
date: 2026-12-11
requested tenant-a rows: 1000000; runs per query: 5
as_of: 2026-12-10T12:00:00.000000Z

V07 decision: skip (rule: add if worst probe p50 > 250 ms (delivered_at index) or worst baseline p50 > 1000 ms (dispatched_at index); worst probe p50 35.80 ms <= 250 ms and worst baseline p50 270.52 ms <= 1000 ms)

## Measurements

### Scenario A (spread over 365 days)

- tenant-a rows: 1000040
- tenant-a delivered rows: 950518
- total rows: 1200040
- verdict/2 end to end (ms): 80.97, 89.02, 88.95, 96.65, 93.89

#### confirmation_probe_horizon

- runs (ms): 0.94, 0.25, 0.20, 0.21, 0.15
- cold first run (ms): 0.94
- warm p50 (ms): 0.21
- rows removed by filter vs returned: 8 vs 1

```
Limit  (cost=0.00..11.98 rows=1 width=1) (actual time=0.006..0.006 rows=1 loops=1)
  ->  Seq Scan on mailglass_deliveries m0  (cost=0.00..49690.70 rows=4149 width=1) (actual time=0.006..0.006 rows=1 loops=1)
        Filter: ((last_event_at >= '2026-11-10 12:00:00'::timestamp without time zone) AND (delivered_at >= '2026-11-10 12:00:00'::timestamp without time zone) AND (tenant_id = 'tenant-a'::text))
        Rows Removed by Filter: 8
Planning Time: 0.188 ms
Execution Time: 0.011 ms
```

#### confirmation_probe_recent

- runs (ms): 1.14, 1.05, 1.08, 1.09, 1.07
- cold first run (ms): 1.14
- warm p50 (ms): 1.08
- rows removed by filter vs returned: 20 vs 1

```
Limit  (cost=333.41..1480.04 rows=1 width=1) (actual time=1.263..1.263 rows=1 loops=1)
  ->  Bitmap Heap Scan on mailglass_deliveries m0  (cost=333.41..19826.04 rows=17 width=1) (actual time=1.263..1.263 rows=1 loops=1)
        Recheck Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-07 12:00:00'::timestamp without time zone))
        Filter: (delivered_at >= '2026-12-07 12:00:00'::timestamp without time zone)
        Rows Removed by Filter: 20
        Heap Blocks: exact=18
        ->  Bitmap Index Scan on mailglass_deliveries_tenant_recent_idx  (cost=0.00..333.41 rows=9298 width=0) (actual time=0.765..0.765 rows=8265 loops=1)
              Index Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-07 12:00:00'::timestamp without time zone))
Planning Time: 0.014 ms
Execution Time: 1.270 ms
```

#### dispatch_baseline

- runs (ms): 71.86, 63.70, 63.22, 69.10, 64.90
- cold first run (ms): 71.86
- warm p50 (ms): 64.30
- rows removed by filter vs returned: 40 vs 163449

```
GroupAggregate  (cost=39947.16..40490.48 rows=27166 width=12) (actual time=83.274..91.419 rows=60 loops=1)
  Group Key: ((dispatched_at)::date)
  ->  Sort  (cost=39947.16..40015.08 rows=27166 width=20) (actual time=83.132..87.537 rows=163449 loops=1)
        Sort Key: ((dispatched_at)::date)
        Sort Method: external merge  Disk: 4800kB
        ->  Bitmap Heap Scan on mailglass_deliveries m0  (cost=5891.66..37946.45 rows=27166 width=20) (actual time=10.883..70.666 rows=163449 loops=1)
              Recheck Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-10-12 00:00:00'::timestamp without time zone))
              Filter: ((dispatched_at IS NOT NULL) AND (dispatched_at >= '2026-10-12 00:00:00'::timestamp without time zone) AND (dispatched_at <= '2026-12-10 12:00:00'::timestamp without time zone))
              Rows Removed by Filter: 40
              Heap Blocks: exact=23876
              ->  Bitmap Index Scan on mailglass_deliveries_tenant_recent_idx  (cost=0.00..5884.87 rows=164844 width=0) (actual time=9.338..9.338 rows=163489 loops=1)
                    Index Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-10-12 00:00:00'::timestamp without time zone))
Planning Time: 0.094 ms
Execution Time: 92.157 ms
```

#### recent_dispatches

- runs (ms): 3.73, 3.01, 3.01, 2.92, 2.52
- cold first run (ms): 3.73
- warm p50 (ms): 2.96
- rows removed by filter vs returned: 40 vs 8225

```
Aggregate  (cost=19849.94..19849.95 rows=1 width=16) (actual time=6.535..6.535 rows=1 loops=1)
  ->  Bitmap Heap Scan on mailglass_deliveries m0  (cost=333.43..19849.30 rows=85 width=24) (actual time=0.964..6.371 rows=8225 loops=1)
        Recheck Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-07 12:00:00'::timestamp without time zone))
        Filter: ((dispatched_at IS NOT NULL) AND (dispatched_at >= '2026-12-07 12:00:00'::timestamp without time zone) AND (dispatched_at <= '2026-12-10 12:00:00'::timestamp without time zone))
        Rows Removed by Filter: 40
        Heap Blocks: exact=6913
        ->  Bitmap Index Scan on mailglass_deliveries_tenant_recent_idx  (cost=0.00..333.41 rows=9298 width=0) (actual time=0.550..0.550 rows=8265 loops=1)
              Index Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-07 12:00:00'::timestamp without time zone))
Planning Time: 0.064 ms
Execution Time: 6.549 ms
```

#### judged_dispatches

- runs (ms): 6.27, 5.67, 5.35, 6.08, 5.40
- cold first run (ms): 6.27
- warm p50 (ms): 5.54
- rows removed by filter vs returned: 2754 vs 16368

```
Aggregate  (cost=28086.62..28086.63 rows=1 width=8) (actual time=10.714..10.714 rows=1 loops=1)
  ->  Bitmap Heap Scan on mailglass_deliveries m0  (cost=689.12..28085.84 rows=311 width=16) (actual time=1.750..10.436 rows=16368 loops=1)
        Recheck Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-03 12:00:00'::timestamp without time zone))
        Filter: ((dispatched_at IS NOT NULL) AND (dispatched_at >= '2026-12-03 12:00:00'::timestamp without time zone) AND (dispatched_at <= '2026-12-09 12:00:00'::timestamp without time zone))
        Rows Removed by Filter: 2754
        Heap Blocks: exact=13173
        ->  Bitmap Index Scan on mailglass_deliveries_tenant_recent_idx  (cost=0.00..689.04 rows=19261 width=0) (actual time=0.963..0.963 rows=19122 loops=1)
              Index Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-03 12:00:00'::timestamp without time zone))
Planning Time: 0.023 ms
Execution Time: 10.721 ms
```

#### unconfirmed_count

- runs (ms): 6.99, 6.52, 6.79, 6.37, 6.60
- cold first run (ms): 6.99
- warm p50 (ms): 6.56
- rows removed by filter vs returned: 4420 vs 14702

```
Aggregate  (cost=28398.79..28398.80 rows=1 width=8) (actual time=7.313..7.314 rows=1 loops=1)
  ->  Bitmap Heap Scan on mailglass_deliveries m0  (cost=689.04..28398.76 rows=13 width=16) (actual time=1.654..7.067 rows=14702 loops=1)
        Recheck Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-03 12:00:00'::timestamp without time zone))
        Filter: ((dispatched_at IS NOT NULL) AND (delivered_at IS NULL) AND (NOT terminal) AND (dispatched_at >= '2026-12-03 12:00:00'::timestamp without time zone) AND (dispatched_at <= '2026-12-09 12:00:00'::timestamp without time zone) AND ((status)::text = ANY ('{sent,dispatched}'::text[])) AND ((last_event_type <> 'deferred'::text) OR (dispatched_at <= '2026-12-07 12:00:00'::timestamp without time zone)) AND (last_event_type <> ALL ('{bounced,rejected,complained,unsubscribed,failed,opened,clicked}'::text[])))
        Rows Removed by Filter: 4420
        Heap Blocks: exact=13173
        ->  Bitmap Index Scan on mailglass_deliveries_tenant_recent_idx  (cost=0.00..689.04 rows=19261 width=0) (actual time=0.913..0.913 rows=19122 loops=1)
              Index Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-03 12:00:00'::timestamp without time zone))
Planning Time: 0.097 ms
Execution Time: 7.322 ms
```


### Scenario B (spread over 30 days)

- tenant-a rows: 1000040
- tenant-a delivered rows: 620474
- total rows: 1200040
- verdict/2 end to end (ms): 414.55, 381.82, 440.92, 417.14, 410.07

#### confirmation_probe_horizon

- runs (ms): 0.33, 0.20, 0.18, 0.22, 0.17
- cold first run (ms): 0.33
- warm p50 (ms): 0.19
- rows removed by filter vs returned: 1 vs 1

```
Limit  (cost=0.00..0.08 rows=1 width=1) (actual time=0.009..0.009 rows=1 loops=1)
  ->  Seq Scan on mailglass_deliveries m0  (cost=0.00..49567.70 rows=621116 width=1) (actual time=0.009..0.009 rows=1 loops=1)
        Filter: ((last_event_at >= '2026-11-10 12:00:00'::timestamp without time zone) AND (delivered_at >= '2026-11-10 12:00:00'::timestamp without time zone) AND (tenant_id = 'tenant-a'::text))
        Rows Removed by Filter: 1
Planning Time: 0.164 ms
Execution Time: 0.014 ms
```

#### confirmation_probe_recent

- runs (ms): 0.28, 0.20, 0.23, 0.18, 0.18
- cold first run (ms): 0.28
- warm p50 (ms): 0.19
- rows removed by filter vs returned: 79 vs 1

```
Limit  (cost=0.00..63.47 rows=1 width=1) (actual time=0.009..0.010 rows=1 loops=1)
  ->  Seq Scan on mailglass_deliveries m0  (cost=0.00..49567.70 rows=781 width=1) (actual time=0.009..0.009 rows=1 loops=1)
        Filter: ((last_event_at >= '2026-12-07 12:00:00'::timestamp without time zone) AND (delivered_at >= '2026-12-07 12:00:00'::timestamp without time zone) AND (tenant_id = 'tenant-a'::text))
        Rows Removed by Filter: 79
Planning Time: 0.013 ms
Execution Time: 0.011 ms
```

#### dispatch_baseline

- runs (ms): 249.03, 248.24, 262.14, 265.46, 252.46
- cold first run (ms): 249.03
- warm p50 (ms): 257.30
- rows removed by filter vs returned: 200040 vs 1000000

```
GroupAggregate  (cost=175064.81..195038.69 rows=998694 width=12) (actual time=207.309..256.648 rows=31 loops=1)
  Group Key: ((dispatched_at)::date)
  ->  Sort  (cost=175064.81..177561.55 rows=998694 width=20) (actual time=206.523..233.246 rows=1000000 loops=1)
        Sort Key: ((dispatched_at)::date)
        Sort Method: external merge  Disk: 29360kB
        ->  Seq Scan on mailglass_deliveries m0  (cost=0.00..55064.54 rows=998694 width=20) (actual time=0.002..113.342 rows=1000000 loops=1)
              Filter: ((dispatched_at IS NOT NULL) AND (dispatched_at >= '2026-10-12 00:00:00'::timestamp without time zone) AND (dispatched_at <= '2026-12-10 12:00:00'::timestamp without time zone) AND (last_event_at >= '2026-10-12 00:00:00'::timestamp without time zone) AND (tenant_id = 'tenant-a'::text))
              Rows Removed by Filter: 200040
Planning Time: 0.034 ms
Execution Time: 269.389 ms
```

#### recent_dispatches

- runs (ms): 41.56, 40.34, 38.00, 37.92, 39.11
- cold first run (ms): 41.56
- warm p50 (ms): 38.55
- rows removed by filter vs returned: 43 vs 100064

```
Aggregate  (cost=34192.30..34192.31 rows=1 width=16) (actual time=63.339..63.340 rows=1 loops=1)
  ->  Bitmap Heap Scan on mailglass_deliveries m0  (cost=3548.00..34117.14 rows=10021 width=24) (actual time=7.642..61.268 rows=100064 loops=1)
        Recheck Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-07 12:00:00'::timestamp without time zone))
        Filter: ((dispatched_at IS NOT NULL) AND (dispatched_at >= '2026-12-07 12:00:00'::timestamp without time zone) AND (dispatched_at <= '2026-12-10 12:00:00'::timestamp without time zone))
        Rows Removed by Filter: 43
        Heap Blocks: exact=23527
        ->  Bitmap Index Scan on mailglass_deliveries_tenant_recent_idx  (cost=0.00..3545.50 rows=100107 width=0) (actual time=6.141..6.142 rows=100107 loops=1)
              Index Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-07 12:00:00'::timestamp without time zone))
Planning Time: 0.061 ms
Execution Time: 63.352 ms
```

#### judged_dispatches

- runs (ms): 31.15, 31.68, 38.42, 31.51, 31.99
- cold first run (ms): 31.15
- warm p50 (ms): 31.84
- rows removed by filter vs returned: 333554 vs 66460

```
Finalize Aggregate  (cost=39617.48..39617.49 rows=1 width=8) (actual time=31.143..32.452 rows=1 loops=1)
  ->  Gather  (cost=39617.27..39617.48 rows=2 width=8) (actual time=31.104..32.450 rows=3 loops=1)
        Workers Planned: 2
        Workers Launched: 2
        ->  Partial Aggregate  (cost=38617.27..38617.28 rows=1 width=8) (actual time=28.844..28.844 rows=1 loops=3)
              ->  Parallel Seq Scan on mailglass_deliveries m0  (cost=0.00..38567.33 rows=19973 width=16) (actual time=0.013..27.723 rows=66460 loops=3)
                    Filter: ((dispatched_at IS NOT NULL) AND (dispatched_at >= '2026-12-03 12:00:00'::timestamp without time zone) AND (dispatched_at <= '2026-12-09 12:00:00'::timestamp without time zone) AND (last_event_at >= '2026-12-03 12:00:00'::timestamp without time zone) AND (tenant_id = 'tenant-a'::text))
                    Rows Removed by Filter: 333554
Planning Time: 0.058 ms
Execution Time: 32.463 ms
```

#### unconfirmed_count

- runs (ms): 66.54, 57.07, 63.36, 56.87, 54.63
- cold first run (ms): 66.54
- warm p50 (ms): 56.97
- rows removed by filter vs returned: 17840 vs 59733

```
Finalize Aggregate  (cost=41470.14..41470.15 rows=1 width=8) (actual time=69.200..71.417 rows=1 loops=1)
  ->  Gather  (cost=41469.93..41470.14 rows=2 width=8) (actual time=69.132..71.413 rows=3 loops=1)
        Workers Planned: 2
        Workers Launched: 2
        ->  Partial Aggregate  (cost=40469.93..40469.94 rows=1 width=8) (actual time=66.502..66.503 rows=1 loops=3)
              ->  Parallel Bitmap Heap Scan on mailglass_deliveries m0  (cost=8333.00..40453.42 rows=6602 width=16) (actual time=10.171..65.342 rows=59733 loops=3)
                    Recheck Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-03 12:00:00'::timestamp without time zone))
                    Filter: ((dispatched_at IS NOT NULL) AND (delivered_at IS NULL) AND (NOT terminal) AND (dispatched_at >= '2026-12-03 12:00:00'::timestamp without time zone) AND (dispatched_at <= '2026-12-09 12:00:00'::timestamp without time zone) AND ((status)::text = ANY ('{sent,dispatched}'::text[])) AND ((last_event_type <> 'deferred'::text) OR (dispatched_at <= '2026-12-07 12:00:00'::timestamp without time zone)) AND (last_event_type <> ALL ('{bounced,rejected,complained,unsubscribed,failed,opened,clicked}'::text[])))
                    Rows Removed by Filter: 17840
                    Heap Blocks: exact=8382
                    ->  Bitmap Index Scan on mailglass_deliveries_tenant_recent_idx  (cost=0.00..8329.04 rows=235261 width=0) (actual time=11.042..11.042 rows=232719 loops=1)
                          Index Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-03 12:00:00'::timestamp without time zone))
Planning Time: 0.161 ms
Execution Time: 71.429 ms
```


### Scenario C (packed into 30 days, zero delivered rows)

- tenant-a rows: 1000040
- tenant-a delivered rows: 0
- total rows: 1200040
- verdict/2 end to end (ms): 588.36, 580.57, 595.68, 596.07, 611.00

#### confirmation_probe_horizon

- runs (ms): 34.04, 34.30, 34.19, 34.91, 42.20
- cold first run (ms): 34.04
- warm p50 (ms): 34.60
- rows removed by filter vs returned: 400013 vs 0

```
Limit  (cost=1000.00..37657.39 rows=1 width=1) (actual time=32.082..33.105 rows=0 loops=1)
  ->  Gather  (cost=1000.00..37657.39 rows=1 width=1) (actual time=32.081..33.104 rows=0 loops=1)
        Workers Planned: 2
        Workers Launched: 2
        ->  Parallel Seq Scan on mailglass_deliveries m0  (cost=0.00..36657.29 rows=1 width=1) (actual time=30.109..30.109 rows=0 loops=3)
              Filter: ((last_event_at >= '2026-11-10 12:00:00'::timestamp without time zone) AND (delivered_at >= '2026-11-10 12:00:00'::timestamp without time zone) AND (tenant_id = 'tenant-a'::text))
              Rows Removed by Filter: 400013
Planning Time: 0.157 ms
Execution Time: 33.112 ms
```

#### confirmation_probe_recent

- runs (ms): 41.87, 37.02, 35.90, 35.70, 34.65
- cold first run (ms): 41.87
- warm p50 (ms): 35.80
- rows removed by filter vs returned: 99531 vs 0

```
Limit  (cost=3468.45..33097.48 rows=1 width=1) (actual time=61.769..61.769 rows=0 loops=1)
  ->  Bitmap Heap Scan on mailglass_deliveries m0  (cost=3468.45..33097.48 rows=1 width=1) (actual time=61.768..61.768 rows=0 loops=1)
        Recheck Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-07 12:00:00'::timestamp without time zone))
        Filter: (delivered_at >= '2026-12-07 12:00:00'::timestamp without time zone)
        Rows Removed by Filter: 99531
        Heap Blocks: exact=23010
        ->  Bitmap Index Scan on mailglass_deliveries_tenant_recent_idx  (cost=0.00..3468.45 rows=98402 width=0) (actual time=6.010..6.010 rows=99531 loops=1)
              Index Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-07 12:00:00'::timestamp without time zone))
Planning Time: 0.049 ms
Execution Time: 61.780 ms
```

#### dispatch_baseline

- runs (ms): 297.04, 256.19, 298.84, 269.12, 271.93
- cold first run (ms): 297.04
- warm p50 (ms): 270.52
- rows removed by filter vs returned: 200040 vs 1000000

```
GroupAggregate  (cost=174547.32..194542.78 rows=999773 width=12) (actual time=223.099..278.334 rows=31 loops=1)
  Group Key: ((dispatched_at)::date)
  ->  Sort  (cost=174547.32..177046.75 rows=999773 width=20) (actual time=221.369..251.886 rows=1000000 loops=1)
        Sort Key: ((dispatched_at)::date)
        Sort Method: external merge  Disk: 29360kB
        ->  Seq Scan on mailglass_deliveries m0  (cost=0.00..54407.23 rows=999773 width=20) (actual time=0.005..114.813 rows=1000000 loops=1)
              Filter: ((dispatched_at IS NOT NULL) AND (dispatched_at >= '2026-10-12 00:00:00'::timestamp without time zone) AND (dispatched_at <= '2026-12-10 12:00:00'::timestamp without time zone) AND (last_event_at >= '2026-10-12 00:00:00'::timestamp without time zone) AND (tenant_id = 'tenant-a'::text))
              Rows Removed by Filter: 200040
Planning Time: 0.085 ms
Execution Time: 290.139 ms
```

#### recent_dispatches

- runs (ms): 37.08, 36.94, 55.65, 38.41, 38.88
- cold first run (ms): 37.08
- warm p50 (ms): 38.64
- rows removed by filter vs returned: 41 vs 99490

```
Aggregate  (cost=33418.45..33418.46 rows=1 width=16) (actual time=58.437..58.438 rows=1 loops=1)
  ->  Bitmap Heap Scan on mailglass_deliveries m0  (cost=3470.87..33345.91 rows=9672 width=24) (actual time=11.737..55.454 rows=99490 loops=1)
        Recheck Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-07 12:00:00'::timestamp without time zone))
        Filter: ((dispatched_at IS NOT NULL) AND (dispatched_at >= '2026-12-07 12:00:00'::timestamp without time zone) AND (dispatched_at <= '2026-12-10 12:00:00'::timestamp without time zone))
        Rows Removed by Filter: 41
        Heap Blocks: exact=23010
        ->  Bitmap Index Scan on mailglass_deliveries_tenant_recent_idx  (cost=0.00..3468.45 rows=98402 width=0) (actual time=9.116..9.117 rows=99531 loops=1)
              Index Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-07 12:00:00'::timestamp without time zone))
Planning Time: 0.086 ms
Execution Time: 58.458 ms
```

#### judged_dispatches

- runs (ms): 50.25, 56.20, 37.91, 35.69, 55.59
- cold first run (ms): 50.25
- warm p50 (ms): 46.75
- rows removed by filter vs returned: 333343 vs 66670

```
Finalize Aggregate  (cost=38955.92..38955.93 rows=1 width=8) (actual time=43.023..44.590 rows=1 loops=1)
  ->  Gather  (cost=38955.71..38955.92 rows=2 width=8) (actual time=42.968..44.585 rows=3 loops=1)
        Workers Planned: 2
        Workers Launched: 2
        ->  Partial Aggregate  (cost=37955.71..37955.72 rows=1 width=8) (actual time=40.452..40.453 rows=1 loops=3)
              ->  Parallel Seq Scan on mailglass_deliveries m0  (cost=0.00..37907.33 rows=19350 width=16) (actual time=0.023..38.996 rows=66670 loops=3)
                    Filter: ((dispatched_at IS NOT NULL) AND (dispatched_at >= '2026-12-03 12:00:00'::timestamp without time zone) AND (dispatched_at <= '2026-12-09 12:00:00'::timestamp without time zone) AND (last_event_at >= '2026-12-03 12:00:00'::timestamp without time zone) AND (tenant_id = 'tenant-a'::text))
                    Rows Removed by Filter: 333343
Planning Time: 0.065 ms
Execution Time: 44.603 ms
```

#### unconfirmed_count

- runs (ms): 85.12, 79.23, 100.44, 80.06, 107.61
- cold first run (ms): 85.12
- warm p50 (ms): 90.25
- rows removed by filter vs returned: 11046 vs 66670

```
Finalize Aggregate  (cost=40625.15..40625.16 rows=1 width=8) (actual time=106.631..109.598 rows=1 loops=1)
  ->  Gather  (cost=40624.94..40625.15 rows=2 width=8) (actual time=106.502..109.594 rows=3 loops=1)
        Workers Planned: 2
        Workers Launched: 2
        ->  Partial Aggregate  (cost=39624.94..39624.95 rows=1 width=8) (actual time=103.078..103.079 rows=1 loops=3)
              ->  Parallel Bitmap Heap Scan on mailglass_deliveries m0  (cost=8171.80..39576.56 rows=19350 width=16) (actual time=20.343..100.999 rows=66670 loops=3)
                    Recheck Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-03 12:00:00'::timestamp without time zone))
                    Filter: ((dispatched_at IS NOT NULL) AND (delivered_at IS NULL) AND (NOT terminal) AND (dispatched_at >= '2026-12-03 12:00:00'::timestamp without time zone) AND (dispatched_at <= '2026-12-09 12:00:00'::timestamp without time zone) AND ((status)::text = ANY ('{sent,dispatched}'::text[])) AND ((last_event_type <> 'deferred'::text) OR (dispatched_at <= '2026-12-07 12:00:00'::timestamp without time zone)) AND (last_event_type <> ALL ('{bounced,rejected,complained,unsubscribed,failed,opened,clicked}'::text[])))
                    Rows Removed by Filter: 11046
                    Heap Blocks: exact=7751
                    ->  Bitmap Index Scan on mailglass_deliveries_tenant_recent_idx  (cost=0.00..8160.19 rows=231576 width=0) (actual time=20.852..20.852 rows=233149 loops=1)
                          Index Cond: ((tenant_id = 'tenant-a'::text) AND (last_event_at >= '2026-12-03 12:00:00'::timestamp without time zone))
Planning Time: 0.267 ms
Execution Time: 109.618 ms
```


## Caveats

- Single local server, warm cache, no concurrent write load.
- Numbers are indicative: local Postgres version above; CI uses Postgres 16.
- Rows removed and rows are per-loop figures from EXPLAIN ANALYZE; parallel plans report per-worker averages.
- Scenario C has no delivered rows, the never-confirmed worst case for the probe; the decision takes the highest p50 per query across A, B and C.
- The recent counts, judged and unconfirmed queries are reported and never change the decision.
- No migration ships from this phase under either outcome; an add is recorded as a todo.
- The Cleanup line below is local self-attested evidence (the task that dropped the database also wrote it); it is not CI-attested.

Cleanup: dropped mailglass_test_explain_187; pg_database count after drop: 0
