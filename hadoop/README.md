# de-lab / hadoop: Apache Hadoop module

> Part of **[de-lab](../README.md)**, a data engineering lab. This folder holds **everything Hadoop**: docs, config, Docker lab, scripts and the HA plan.

**Apache Hadoop 3.4.3** (HDFS + YARN): a 3-node cluster (1 master + 2 workers) in Docker,
plus step-by-step guides to do the same on **real Linux servers**.

Every command in this repo is explained: **what it does, why, and what happens if you skip it.**

---

## What's inside

```
de-lab/
├── README.md                             ← the whole lab (all tools, platform plan)
├── docs/                                 ← lab-wide docs (platform plan, tools landscape)
└── hadoop/                               ← THIS module (everything Hadoop lives here)
    ├── README.md                         ← you are here
    ├── docs/
    │   ├── 00-concepts.md                ← Hadoop explained simply (read when lost)
    │   ├── 01-single-node-linux.md       ← install on ONE real Linux server, step by step
    │   ├── 02-multi-node-linux.md        ← install on SEVERAL real servers (1 master + N workers)
    │   ├── 03-docker-explained.md        ← every Docker command we used, explained
    │   ├── 04-configuration-reference.md ← every setting: default vs lab vs production
    │   ├── 05-checklists.md              ← tick-box checklists (single, multi, Phase A, Phase B)
    │   ├── 06-troubleshooting.md         ← real errors we hit, causes and fixes
    │   ├── 07-sizing-guide.md            ← how to size storage and compute (starter)
    │   ├── 08-environments-compared.md   ← Docker vs real servers vs cloud VMs vs managed services
    │   ├── 09-decisions-and-changes.md   ← every decision we made and why
    │   ├── 10-high-availability.md       ← HA: 2 NameNodes, JournalNodes, ZooKeeper (simple + detailed)
    │   └── 11-edge-node-and-roadmap.md   ← edge node explained + Hadoop lab phases
    ├── Dockerfile                        ← recipe for the image (Java + Hadoop + SSH + config)
    ├── docker-compose.yml                ← the 3-container cluster
    ├── conf/                             ← Hadoop config files (SINGLE SOURCE OF TRUTH)
    │   └── README.md                     ← what each file is, which ones we changed
    ├── scripts/
    │   ├── cluster-up.sh                 ← start everything (formats HDFS only on first run)
    │   ├── cluster-stop.sh               ← stop everything, keep data
    │   └── cluster-status.sh             ← what is running where
    └── ha/                               ← HA version of the config (PLANNED)
        ├── README.md
        └── conf/ (core-site.xml, hdfs-site.xml, hadoop-env-ha-additions.sh)
```

---

## Quick start (Docker, e.g. GitHub Codespaces)

> All commands below are run from the **repo root** (`de-lab/`), starting with `cd hadoop`.

**Needs:** Docker, ~6 GB free RAM (Codespaces 2-core/8 GB works for HDFS + small YARN jobs; 4-core/16 GB is comfortable).

```bash
cd hadoop
docker build -t de-lab/hadoop:3.4.3 .     # build the image (first time ~3 min)
bash scripts/cluster-up.sh                # start master + worker1 + worker2, start HDFS and YARN
bash scripts/cluster-status.sh            # check: expect "Live datanodes (2)"
```

Web pages (Codespaces: **PORTS** tab → globe icon):
- **9870**: HDFS NameNode UI (Datanodes tab shows 2)
- **8088**: YARN ResourceManager UI (Nodes shows 2)

Stop without losing data:
```bash
bash scripts/cluster-stop.sh
```

Go inside the master to run Hadoop commands:
```bash
docker exec -it master bash
hdfs dfs -ls /
```

---

## The cluster layout

```
┌──────────── master ────────────┐
│ NameNode          (HDFS boss)  │
│ SecondaryNameNode (helper)     │
│ ResourceManager   (YARN boss)  │
└────────────────────────────────┘
        │ manages                     │ manages
        ▼                             ▼
┌────────── worker1 ──────────┐  ┌────────── worker2 ──────────┐
│ DataNode     (storage)      │  │ DataNode     (storage)      │
│ NodeManager  (compute)      │  │ NodeManager  (compute)      │
└─────────────────────────────┘  └─────────────────────────────┘
```

- **Master manages** (no data, no tasks). **Workers store and compute**, side by side, so tasks run where the data is.
- All three containers come from **one image**. A container's role comes from its **name** (`master`, `worker1`, `worker2`, matching the config) and **which services are started on it**.

---

## Which guide do I follow?

| Situation | Follow |
|---|---|
| Learning / practice on a laptop or Codespaces | Quick start above + [03-docker-explained](docs/03-docker-explained.md) |
| One real Linux server (dev box, interview task) | [01-single-node-linux](docs/01-single-node-linux.md) |
| Several real servers at work | [02-multi-node-linux](docs/02-multi-node-linux.md) + [05-checklists](docs/05-checklists.md) |
| "What does this setting do / what should it be?" | [04-configuration-reference](docs/04-configuration-reference.md) |
| Something broke | [06-troubleshooting](docs/06-troubleshooting.md) |
| Docker vs servers vs cloud: what changes? | [08-environments-compared](docs/08-environments-compared.md) |
| Two NameNodes / failover (HA) | [10-high-availability](docs/10-high-availability.md) |
| Edge node, what's next | [11-edge-node-and-roadmap](docs/11-edge-node-and-roadmap.md) |

---

## Roadmap

| Phase | What | Status |
|---|---|---|
| 1 | HDFS + YARN: master + 2 workers | ✅ Done |
| 2 | Edge node | Next |
| 3 | HDFS High Availability (2 NameNodes, 3 JournalNodes, 3 ZooKeeper) | Config written in `ha/` |
| 4–7 | Spark on YARN, Hive/Trino, Kafka + Flink, Airflow | Planned |

Details: [11-edge-node-and-roadmap](docs/11-edge-node-and-roadmap.md)

---

## Two golden rules

1. **`hadoop/conf/` is the single source of truth.** Edit config **here in the repo**, then rebuild the image. Never edit only inside a running container (see Troubleshooting, Case 1: config drift).
2. **Format the NameNode once.** `hdfs namenode -format` creates the HDFS catalog. Running it again on a cluster with data makes all files unreachable. `scripts/cluster-up.sh` only formats on the very first run.

---

## Versions

| Component | Version | Why |
|---|---|---|
| Ubuntu (base image) | 22.04 | Java 11 readily available |
| Java | OpenJDK 11 (headless) | Hadoop 3.3/3.4 support Java 8 and 11 |
| Hadoop | 3.4.3 | Current 3.4 line; most companies and tutorials use 3.x |

> On ARM machines (Apple M1/M2/M3), the Java folder is `java-11-openjdk-arm64`, not `amd64`. Change `JAVA_HOME` in the Dockerfile and `conf/hadoop-env.sh`.

## Security note (lab only)
The image bakes in an SSH key shared by all containers, runs everything as `root`, and disables HDFS permissions. That is fine for a private lab. **Never push this image to a public registry, and never copy these shortcuts to production.** See [08-environments-compared](docs/08-environments-compared.md) for what production does instead.
