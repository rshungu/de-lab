# 01 · Tools landscape: open-source / on-prem data engineering

What to add beyond the core platform ([00-platform-plan](00-platform-plan.md)), ranked by **how much it adds**.

> **Depth beats a long tool list.** "I built CDC → Iceberg with tests, monitoring and automation" impresses more than 25 logos. Add tools when their phase comes.

---

## Core platform (already planned)

PostgreSQL · Debezium · Kafka · Spark / PySpark · Hadoop (HDFS + YARN) · Iceberg + Hive Metastore · Trino · Airflow · FastAPI · Jupyter + DuckDB · Prometheus + Grafana · Docker

---

## Tier 1: add these (fill real gaps)

| Tool | What it does | Why it matters | Where it fits | Add after phase |
|---|---|---|---|---|
| **dbt (dbt-core)** | SQL transformations as code: models, tests, docs, lineage (`dbt run`, `dbt test`) | Industry standard for the "T" in ELT; turns daily aggregates into version-controlled, tested SQL; very common in job descriptions | On Trino or Spark; scheduled by Airflow | 5 (Trino) |
| **Ansible** | Automates server setup: one playbook configures all servers identically | Set up by hand once (to learn), then rebuild in minutes. Makes destroy/recreate sessions cheap; ends config drift | Runs from laptop or `dl-apps` | 2 (Hadoop) |
| **Apache Flink** | Event-by-event stream processing with exactly-once state | Widely used for real-time pipelines; compare with Spark Streaming | `dl-stream`: Kafka → Flink → Iceberg | 9 (Spark Streaming) |
| **Soda Core** or **Great Expectations** | Automated data-quality checks: counts, nulls, duplicates, "today's total = source" | **Reconciliation** as reusable tests; bad data caught before dashboards | Airflow task after each load | 6 (Airflow) |
| **Apache Superset** (or **Metabase**, simpler) | BI dashboards for business users | Completes the story: data reaches decision-makers | `dl-apps`, connected to Trino | 5 or 10 |

## Tier 2: worth adding once the core works

| Tool | What it does | Why |
|---|---|---|
| **Schema Registry** (Apicurio, Apache-licensed) | Stores schemas for Kafka messages (Avro/JSON) and enforces compatible changes | With Debezium, a new PostgreSQL column shouldn't silently break consumers: DDL change control for events |
| **Kafka UI** (Kafbat UI or AKHQ) | Web UI: topics, messages, consumer lag | Debugging Kafka without a UI is painful; lightweight |
| **S3-compatible object storage** (SeaweedFS, Garage, Ceph; MinIO: check current license/distribution terms first) | S3-style storage on-prem | Modern lakes often put Iceberg on object storage instead of HDFS: "HDFS vs object storage" is a strong interview topic |
| **Loki + Promtail** | Central logs, searchable in Grafana | Metrics say **something** is wrong; logs say **why**. No SSH into each server to read logs |
| **Iceberg REST catalog** (Apache Polaris, Lakekeeper, Project Nessie) | Modern table catalog behind a standard API; Nessie adds Git-like branches | Where the industry is moving after the Hive Metastore |
| **OpenMetadata** (or **DataHub**) | Data catalog + lineage: what tables exist, owners, where data comes from | Governance: "where does this number come from?" Heavy (needs a search engine) |

## Tier 3: advanced / enterprise (know them, build later)

| Tool | What it does | When it matters |
|---|---|---|
| **Kerberos + Apache Ranger** | Authentication (Kerberos) + fine-grained permissions (who can read which table/column) | Regulated companies (banks, telcos) |
| **OpenBao** (open fork of Vault) | Secrets management (passwords, keys out of config files) | Production security |
| **OpenTofu** (open fork of Terraform) | Creates the servers themselves from code | With Ansible: OpenTofu **creates** droplets, Ansible **configures** them |
| **CI/CD** (GitHub Actions; on-prem: Gitea or GitLab CE) | Automatically test DAGs and dbt models on every push | Nothing broken reaches "production" |
| **lakeFS** | Git for the data lake: branch, test, merge data | Safe experiments on production-like data |

## Alternatives to recognise

| Category | In our plan | Alternatives |
|---|---|---|
| Orchestration | Airflow | Dagster, Prefect |
| Ingestion | Debezium, NiFi | Airbyte, Meltano, Kafka Connect connectors |
| Table format | Iceberg | Delta Lake (Databricks), Apache Hudi (upsert/CDC heavy), Apache Paimon (streaming-first) |
| Catalog | Hive Metastore | Iceberg REST (Polaris, Lakekeeper), Nessie, AWS Glue, Unity Catalog |
| Storage | HDFS | S3-compatible object storage |
| Query engine | Trino | Spark SQL, Hive, Apache Impala, DuckDB (single machine) |
| Real-time analytics DB | — | ClickHouse, Apache Druid, Apache Pinot |
| Stream processing | Spark Structured Streaming | Flink, Kafka Streams |
| BI | Superset | Metabase, Redash |

---

## Layers cheat sheet

```
ENGINES        Spark · Trino · Flink · Hive        ← run the work
CATALOG        Hive Metastore / REST catalog       ← table name → metadata location
TABLE FORMAT   Iceberg (Delta, Hudi, Paimon)       ← which files form a table, snapshots
FILE FORMAT    Parquet · ORC · Avro                ← how rows are packed in one file
STORAGE        HDFS · S3-compatible                ← where bytes live
```

> Interview line: *"Parquet is the file format, Iceberg the table format, the Hive Metastore the catalog. Delta and Hudi are alternative table formats: Delta is common with Databricks, Hudi suits upsert-heavy CDC."*
