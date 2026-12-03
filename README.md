# de-lab: Data Engineering Lab

A hands-on lab for building, understanding and **reusing** a complete open-source / on-prem data platform:
ingestion, storage, processing, querying, orchestration and monitoring.

Every command is explained: **what it does, why, and what happens if you skip it.**
The goal: anything built here can be rebuilt at a new job, on real servers, from these notes.

---

## Repository layout

```
de-lab/
├── README.md                     ← you are here (the whole lab)
├── docs/                         ← lab-wide docs
│   ├── 00-platform-plan.md       ← the target platform: servers, tools, data flow, phases, costs, security
│   └── 01-tools-landscape.md     ← recommended open-source tools (tiers), alternatives, and why
├── hadoop/                       ← MODULE: Apache Hadoop (HDFS + YARN) ✅ built
│   ├── README.md                 ← start here for Hadoop
│   ├── docs/                     ← 12 Hadoop guides (concepts, single/multi-node, config, HA…)
│   ├── conf/  Dockerfile  docker-compose.yml  scripts/
│   └── ha/                       ← High Availability config (planned)
├── LICENSE
└── .gitignore
```

**Rule:** each tool gets **its own folder** with its own README, docs, config and scripts, the same way as `hadoop/`.
Planned folders: `postgres/`, `hive-iceberg/`, `spark/`, `trino/`, `airflow/`, `api/`, `kafka-debezium/`, `monitoring/`, `notebooks/`, `ansible/`.

---

## The target platform

```
[FastAPI] ──► [PostgreSQL: transactions]                         (source / OLTP)
                      │ change log
                      ▼
                [Debezium] ──► [Kafka]                            (CDC events, real time)
                                  │
                                  ▼
                  [Spark Streaming / Flink on YARN]
                                  │
                                  ▼
          [Iceberg tables on HDFS] ◄── catalog: [Hive Metastore]
              │            ▲
   [Trino SQL] [Superset]  └── [Airflow: daily Spark batch, dbt models, data-quality checks]
   [Jupyter + DuckDB + PySpark]

   [Prometheus + Grafana + alerts] watching every server and service
```

Full plan (servers, sizing, costs, security, build order): **[docs/00-platform-plan.md](docs/00-platform-plan.md)**

---

## Modules and status

| Module | What | Status |
|---|---|---|
| [`hadoop/`](hadoop/) | HDFS + YARN cluster (Docker lab + real-server guides), HA plan | ✅ Built (Docker); real servers next |
| `postgres/` | Source database (OLTP) + metadata DB for Hive/Airflow | Planned |
| `hive-iceberg/` | Hive Metastore + Iceberg tables | Planned |
| `spark/` | Spark / PySpark on YARN (batch + streaming) | Planned |
| `trino/` | SQL query engine over the lake | Planned |
| `airflow/` | Orchestration (DAGs) | Planned |
| `api/` | FastAPI app writing transactions (Docker) | Planned |
| `kafka-debezium/` | Kafka + Kafka Connect + Debezium (CDC) | Planned |
| `monitoring/` | Prometheus + Grafana + Alertmanager | Planned |
| `notebooks/` | Jupyter + DuckDB + PySpark | Planned |
| `ansible/` | Automate server setup | Planned |

---

## Where it runs

| Environment | Use | Status |
|---|---|---|
| GitHub Codespaces + Docker | Free practice (Hadoop module) | ✅ |
| **DigitalOcean droplets (real servers)** | The full platform, in sessions | Next ([plan](docs/00-platform-plan.md)) |

## Golden rules
1. **Config in the repo is the single source of truth.** Edit here, then deploy. Never edit only on a server or in a container.
2. **Explain everything.** Every new command goes into the module's docs with what/why/what-if-skipped.
3. **Destroy what you don't use.** Cloud servers cost money every second they exist (powered off still counts on DigitalOcean).
4. **Never expose admin UIs to the internet.** Use SSH tunnels (see the platform plan).
