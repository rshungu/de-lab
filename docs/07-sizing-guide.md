# 07 · Sizing guide (starter)

> **Status: starter.** Formulas and questions to ask. To be expanded with worked examples.

Sizing = answering: **how many workers, how much disk, RAM and CPU each, and how big the master must be.**

---

## Step 1: Ask these questions first

| Question | Why it matters |
|---|---|
| How much data today (raw, uncompressed)? | Base for storage |
| How fast does it grow (GB/day, % per year)? | Plan 1–3 years ahead |
| How long must data be kept (retention)? | Old data you can delete reduces need |
| File formats / compression (Parquet/ORC + Snappy/ZSTD)? | Compression often 3–5× smaller than CSV |
| How many files (and average file size)? | Drives **NameNode memory** (small files problem) |
| What workloads: batch Spark, streaming Flink, Hive/Trino queries? | Drives **RAM/CPU** per worker |
| Peak concurrency (jobs/users at once)? | Drives YARN capacity |
| Availability needs (can the cluster go down?) | HA masters, replication, racks |

---

## Step 2: Storage

```
Raw data needed     = current data + (daily growth × retention days)
After compression   = raw ÷ compression ratio            (e.g. ÷ 3 for Parquet/Snappy)
× replication       = × 3                                 (dfs.replication)
+ temp/shuffle      = + 20–25%                            (intermediate job data)
+ free headroom     = ÷ 0.7                               (keep disks ≤ ~70–75% full)
= total HDFS disk
```

**Example:** 50 TB today, +100 GB/day, 1-year retention, Parquet (÷3), replication 3:
```
50 TB + (0.1 TB × 365) = 86.5 TB raw
÷ 3 compression        = 28.8 TB
× 3 replication        = 86.5 TB
× 1.25 temp            = 108 TB
÷ 0.7 headroom         ≈ 155 TB of raw disk across DataNodes
```
**Workers for storage:** total ÷ usable disk per worker. E.g. 12 × 8 TB = 96 TB per worker → 155 ÷ 96 ≈ **2 workers minimum for disk** (but compute and failure tolerance usually push it higher; ≥ replication factor + 1).

---

## Step 3: NameNode memory (master)

Rule of thumb: **~1 GB of NameNode heap per ~1 million blocks/files/directories** (each object ~150 bytes, plus overhead).
```
objects ≈ files + directories + blocks
heap    ≈ objects ÷ 1,000,000 × 1 GB  (+ 50% headroom)
```
Many small files explode this number → **compact small files** (the same reason as Iceberg compaction).

---

## Step 4: Worker RAM and CPU (YARN)

```
yarn.nodemanager.resource.memory-mb = RAM − OS (~10%) − DataNode heap (1–4 GB) − NodeManager heap (1–2 GB) − other services
yarn.nodemanager.resource.cpu-vcores = cores − 1 or 2 (OS + daemons)
```
**Example:** 256 GB, 32 cores → OS 25 GB, DN 4 GB, NM 2 GB → YARN ≈ **225 GB**, ~30 vcores.

Then from workload: e.g. Spark executors of 8 GB/4 cores → ~28 executors per worker (memory-bound) or ~7 (cores-bound) → balance executor size so neither is wasted.

---

## Step 5: Masters and HA

| Cluster size | Typical master setup |
|---|---|
| Lab / dev | 1 master (NameNode + RM) |
| Small production | 2 masters (active/standby NN + RM), 3 ZooKeeper, 3 JournalNodes |
| Large | Dedicated hosts per master role; NameNode heap sized from Step 3 |

---

## Step 6: Network and layout

- 10 Gbps+ between workers for shuffle/replication heavy workloads.
- Rack awareness: replicas across racks.
- Separate disks: OS, logs, HDFS data (JBOD, no RAID for DataNode disks; HDFS replicates).

---

## To do (later)
- [ ] Worked example from a real M-Pesa-style workload (daily CDR/transaction volume)
- [ ] Spreadsheet calculator
- [ ] Spark/Flink executor sizing examples
- [ ] Cost comparison: on-prem vs cloud VMs vs managed (EMR/Dataproc)
