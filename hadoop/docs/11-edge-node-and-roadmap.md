# 11 · Edge node + lab roadmap

---

## Part 1: What is an edge node?

An **edge node** (also called a **gateway** or **client node**) is a machine **inside the cluster's network** that runs **no Hadoop services**. It only has the Hadoop **client** (the same install + the same config files). People and tools work **from** it.

| Machine | Runs services? | Who logs in? |
|---|---|---|
| Masters | NameNode, ResourceManager… | Admins only |
| Workers | DataNode, NodeManager | Nobody (normally) |
| **Edge node** | **None** | **Data engineers, analysts, schedulers** |

**What you do on an edge node at work:**
- `hdfs dfs -put / -get / -ls` (move data in and out of HDFS)
- `spark-submit` jobs to YARN
- `beeline` / Hive / Trino CLI queries
- Airflow workers or cron jobs that launch pipelines
- Landing zone for files arriving from outside (SFTP) before loading into HDFS

**Why not just log into the master?**
- **Protect the master:** a heavy user script or a full disk on the master can crash the NameNode → whole HDFS down.
- **Security:** users get access to the edge node only, not the cluster's core machines.
- **One place for client tools** (Spark, Hive, Python libs) without installing them on every worker.

**Analogy:** the masters are the **database server**; the edge node is the **jump/app server** where you run DBeaver, scripts and ETL jobs that *connect* to the database. You don't run your scripts on the database server itself.

**How it knows where the cluster is:** the same `core-site.xml` (`fs.defaultFS`) and `yarn-site.xml` (`yarn.resourcemanager.hostname`) as everyone else. That's all a client needs.

### Adding an edge node to our lab (phase 2: easy, ~0.5 GB RAM)
Add to `hadoop/docker-compose.yml` under `services:`:
```yaml
  # ---------- EDGE NODE: client only, no Hadoop services ----------
  edge:
    image: de-lab/hadoop:3.4.3
    container_name: edge
    hostname: edge
    networks:
      - hadoop-net
```
- Same image (it already has the client + config). **Not** added to `workers` (no DataNode/NodeManager).
- `docker compose up -d` → `docker exec -it edge bash` → `hdfs dfs -ls /` works from the edge.
- From then on, do your HDFS/Spark work from **edge**, not master (good habit for work).

---

## Part 2: Hadoop lab roadmap

> The **whole platform** plan (PostgreSQL, Debezium, Kafka, Spark, Trino, Airflow, monitoring on DigitalOcean) is in [the lab-wide docs](../../docs/00-platform-plan.md).

| Phase | What | Status | Needs |
|---|---|---|---|
| **1** | HDFS + YARN: master + 2 workers (Docker) | ✅ Done | Codespaces 2-core / 8 GB |
| **2** | **Edge node** (client container) | Next (easy) | +0.5 GB |
| **3** | **HDFS High Availability**: 2 NameNodes, 3 JournalNodes, 3 ZooKeeper, ZKFC; failover test | Config written ([`hadoop/ha/`](../ha/)), build planned | 4-core / 16 GB |
| 4 | **Spark on YARN** from the edge node | Planned | 4-core / 16 GB |
| 5 | **Hive** (metastore + HiveServer2) or **Trino** on HDFS | Planned | 4-core / 16 GB |
| 6 | **Kafka + Flink** streaming into HDFS (checkpoints on HDFS) | Planned | 4-core / 16 GB, maybe more |
| 7 | **Airflow** orchestrating it all | Planned | |
| 8 | Sizing guide worked example ([07](07-sizing-guide.md)) | Starter written | |
| 9 | Security: Kerberos (KDC container), permissions on | Optional | |

**Why this order:** edge node first (light, and it's how you'll work at a job), then HA (the most-asked cluster interview topic), then the tools that run **on** the cluster (Spark, Hive/Trino, Flink, Kafka), then orchestration.
