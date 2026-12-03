# 00 · Platform plan: the full data platform on real servers (DigitalOcean)

> **Status:** planned. Hadoop is already built as a Docker lab in [`hadoop/`](../hadoop/). This plan moves to **real servers**.

---

## 1. What each tool does

| Tool | Job in the pipeline | Analogy |
|---|---|---|
| **FastAPI** | Receives transactions from "apps" (e.g. a payment request) | The till at a shop |
| **PostgreSQL** (chosen over MySQL) | **Source database (OLTP)** where the app saves transactions; also stores metadata for Hive and Airflow | The shop's sales ledger |
| **Debezium** | **Change Data Capture (CDC)**: reads PostgreSQL's change log and turns every insert/update/delete into an event | A clerk copying every new ledger line, instantly |
| **Kafka** | The **event highway**: carries events reliably to whoever needs them | The loading dock and conveyor belt |
| **Spark / PySpark** | **Processing**: streaming (events → tables) and batch (daily aggregates, reconciliation) | The factory floor |
| **Hadoop (HDFS + YARN)** | **Storage** for the lake + **resource manager** Spark runs on | The warehouse and floor manager |
| **Iceberg + Hive Metastore** | Turn HDFS files into real **tables** with snapshots, MERGE, time travel | Inventory ledger + directory |
| **Trino** | **Fast SQL** across the lake (and PostgreSQL) | The front-desk search terminal |
| **Airflow** | **Schedules and orchestrates** batch jobs as DAGs | The shift planner |
| **Jupyter + Python + DuckDB** | **Exploration and analysis**; DuckDB = tiny fast SQL engine inside Python, no server | The analyst's desk |
| **Prometheus + Grafana + Alertmanager** | **Monitoring**: metrics, dashboards, alerts (e.g. "Kafka lag growing") | CCTV and alarms |
| **Docker** | Packages some tools (our API, Debezium/Kafka Connect, Grafana) | Prefabricated rooms |

**Why PostgreSQL over MySQL:** Debezium supports both, but one PostgreSQL server can also hold the Hive Metastore and Airflow metadata: one database to manage.

**Native vs Docker:** Hadoop, Spark, PostgreSQL, Kafka, Airflow are **installed natively** (real server skills). Docker only where companies also use it: our FastAPI app, Debezium (Kafka Connect), Grafana.

---

## 2. End-to-end data flow

```
[FastAPI] ──insert──► [PostgreSQL: transactions]           (OLTP source)
                              │ change log (WAL)
                              ▼
                        [Debezium] ──► [Kafka topic: transactions]     (CDC events, real time)
                                              │
                                              ▼
                         [Spark Structured Streaming on YARN]  (later also Flink)
                                              │ writes
                                              ▼
                 [Iceberg tables on HDFS]  ◄── catalog: [Hive Metastore]
                      │            ▲
          query ──────┘            └────── [Airflow DAG: daily Spark batch, dbt, quality checks]
          ▼
   [Trino SQL]  ·  [Jupyter + DuckDB + PySpark]  ·  [Superset dashboards]

   [Prometheus + Grafana] watch every server, Kafka lag, HDFS disk, Airflow failures → alerts
```

Same shape as a real mobile-money platform: **source DB → CDC → Kafka → processing → Iceberg → query engine**, with orchestration and monitoring around it.

---

## 3. Servers

| Server | Size (DigitalOcean Basic Regular) | Runs |
|---|---|---|
| **dl-master** | 8 GB / 4 vCPU | HDFS NameNode, YARN ResourceManager, Hive Metastore, Trino |
| **dl-worker1** | 4 GB / 2 vCPU | DataNode, NodeManager (Spark executors) |
| **dl-worker2** | 4 GB / 2 vCPU | DataNode, NodeManager (Spark executors) |
| **dl-stream** | 8 GB / 4 vCPU | Kafka, Kafka Connect + Debezium (later Flink) |
| **dl-apps** | 8 GB / 4 vCPU | PostgreSQL, Airflow, FastAPI, Jupyter + PySpark + DuckDB, Prometheus + Grafana |

```
┌──────────── dl-master (8 GB) ────────────┐     ┌──────── dl-stream (8 GB) ────────┐
│ NameNode  ResourceManager  Hive Metastore│     │ Kafka   Kafka Connect + Debezium │
│ Trino                                    │     └──────────────────────────────────┘
└──────────────────────────────────────────┘     ┌──────── dl-apps (8 GB) ──────────┐
┌──── dl-worker1 (4 GB) ────┐┌──── dl-worker2 (4 GB) ────┐│ PostgreSQL  Airflow  FastAPI     │
│ DataNode   NodeManager    ││ DataNode   NodeManager    ││ Jupyter/DuckDB  Prometheus/Grafana│
└───────────────────────────┘└───────────────────────────┘└──────────────────────────────────┘
        All servers: same region (Frankfurt), private network (VPC), tag "de-lab"
```

### Droplet settings (every server)
| Setting | Choice | Why |
|---|---|---|
| Region | **Frankfurt (FRA1)** | Good speed from Dar es Salaam; **all servers in the same region** to share a private network |
| Image | **Ubuntu 22.04 LTS** | Same OS as the Docker lab, so all notes apply |
| Authentication | **SSH key only** | No passwords to guess |
| Tag | `de-lab` | Find, firewall, destroy all lab servers together |
| Monitoring | On (free) | DigitalOcean CPU/RAM graphs |
| Backups | Off | Costs extra; use snapshots instead |

---

## 4. Costs and budget

**Budget: TSh 50,000 ≈ US$19** (at ~2,640 TSh/USD; card fees extra). No promo credit on this account.

DigitalOcean bills **per second**, capped at the monthly price. Prices below include **~18% VAT** (applies with a Tanzanian billing address; check your invoice).

| What's switched on | Monthly cap (USD, before VAT) | ≈ Per hour incl. VAT | ≈ Hours for TSh 50,000 |
|---|---|---|---|
| Phase 1–2, budget mode: master **4 GB** + 2 workers 4 GB | $72 | ~$0.116 ≈ TSh 305 | **~160 h** |
| Phase 1–5: master 8 GB + 2 workers 4 GB | $96 | ~$0.155 ≈ TSh 410 | **~120 h** |
| Full platform (all 5 servers) | $192 | ~$0.31 ≈ TSh 820 | **~60 h** |

### Rules that protect the budget
1. **Only switch on the servers the current phase needs.**
2. **Destroy, don't power off.** Powered-off droplets are **still billed**. Take a **snapshot** first (~$0.06/GB/month) and recreate from it next session.
3. Start small and **resize up** later (DigitalOcean can resize a droplet's CPU/RAM).
4. **Billing alert** at $5 and $15 (Settings → Billing → Billing alerts).
5. Automate rebuilds with **Ansible** so destroy/recreate costs minutes, not hours.
6. 24/7 pipelines (e.g. always-on Kafka → Spark) don't fit this budget. Run streaming in **sessions**.

---

## 5. Security (real servers on the internet)

| Rule | Why |
|---|---|
| **SSH keys only**, no password login | Bots try passwords on every public server all day |
| **Never open web UIs to the internet** (9870, 8088, Airflow 8080, NiFi, Grafana 3000, Trino 8080, Jupyter 8888) | An open **YARN 8088** is a known attack target: attackers submit jobs that mine cryptocurrency on your servers |
| Reach UIs through **SSH tunnels** | `ssh -L 8088:localhost:8088 user@dl-master` → open `localhost:8088` on your laptop |
| **DigitalOcean Cloud Firewall** (by tag `de-lab`) | Inbound: **SSH 22** from anywhere (or your IP); **all traffic between de-lab servers** (private network). Nothing else. |
| Cluster traffic on **private IPs** (10.x.x.x) | Free, not exposed to the internet |
| A **non-root user** with sudo on each server | Limits damage from mistakes |
| Secrets out of the repo | Passwords in `.env` files (git-ignored) or a secrets tool later |

---

## 6. Build order (each phase works on its own)

| Phase | What | Servers | Module folder |
|---|---|---|---|
| **1** | Linux foundations: users, hostnames, `/etc/hosts`, SSH between servers, firewall, private network | master, workers | `hadoop/docs/02` |
| **2** | **Hadoop**: HDFS + YARN on real servers | master, workers | `hadoop/` |
| **3** | **PostgreSQL**, Hive Metastore, **Iceberg** | + apps | `postgres/`, `hive-iceberg/` |
| **4** | **Spark / PySpark** on YARN: first batch job → Iceberg | master, workers, apps | `spark/` |
| **5** | **Trino**: query the Iceberg tables | master | `trino/` |
| **6** | **Airflow**: schedule the batch pipeline | apps | `airflow/` |
| **7** | **FastAPI** writing into PostgreSQL (Docker) | apps | `api/` |
| **8** | **Kafka + Debezium**: CDC from PostgreSQL to Kafka | + stream | `kafka-debezium/` |
| **9** | **Spark Streaming**: Kafka → Iceberg in real time | all | `spark/` |
| **10** | **Prometheus + Grafana + alerts** | apps | `monitoring/` |
| **11** | **Jupyter + DuckDB**: analysis | apps | `notebooks/` |
| + | Ansible, dbt, data quality, Flink, Superset (see [tools landscape](01-tools-landscape.md)) | | |

---

## 7. Session routine

1. Recreate the phase's droplets **from snapshots** (or fresh + Ansible).
2. Check private IPs and `/etc/hosts`; start services (HDFS, YARN, …).
3. Work (tunnels for UIs).
4. Stop services cleanly → **snapshot** → **destroy** droplets.
5. Commit any config/doc changes to the repo.
