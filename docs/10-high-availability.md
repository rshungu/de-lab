# 10 · High Availability (HA): two NameNodes

> **Status:** concepts + config written ([`hadoop-ha/`](../hadoop-ha/)). Lab build planned as **phase 3** (needs Codespaces 4-core / 16 GB).

---

## 1. The simple version

**Without HA (our lab today):** one NameNode. Everyone is told its exact address: `hdfs://master:9000`. If `master` dies, **HDFS is down** for everyone.

**With HA (big companies):** **two** NameNodes.
- One is **ACTIVE**: does all the work.
- One is **STANDBY**: waits, fully up to date, ready to take over in seconds.

Because either could be the active one, you can't give everyone one machine's address any more. So:
1. `core-site.xml` uses a **cluster name**: `hdfs://mycluster`
2. `hdfs-site.xml` explains: *mycluster = two NameNodes, master1 and master2*
3. When you or Spark connect, Hadoop tries master1; if it isn't active, it tries master2. You never need to know which one is in charge.

| Helper | Simple job |
|---|---|
| **JournalNodes** (3) | A **shared notebook**: the active writes every change; the standby reads it, so both know the same things |
| **ZooKeeper** (3) | The **referee**: watches the active; if it dies, says "standby, you're in charge now" |
| **ZKFC** (1 per NameNode) | The NameNode's **messenger**: checks its NameNode's health and talks to ZooKeeper |

**Analogy:** a company's **main phone line**. You don't dial one receptionist's personal number; you dial the main number and whoever is on duty answers.
- Main number = `hdfs://mycluster` (core-site.xml)
- The two receptionists = master1, master2 (hdfs-site.xml)
- The shared notebook = JournalNodes
- The supervisor deciding who's on duty = ZooKeeper

**Data analogy:** a connection string with a **database cluster name** (like an Oracle RAC SCAN name, or a JDBC URL listing two hosts) instead of one server's IP.

> **Who's active is never written in a config file.** It's decided at runtime. Check it with:
> `hdfs haadmin -getServiceState nn1` → `active` / `standby`

---

## 2. Settings, file by file

### core-site.xml (2 changes)
| Setting | Non-HA | HA | Meaning |
|---|---|---|---|
| `fs.defaultFS` | `hdfs://master:9000` | `hdfs://mycluster` | Address becomes a **cluster name** (no port: it isn't a machine) |
| `ha.zookeeper.quorum` | — | `master1:2181,master2:2181,utility:2181` | Where the 3 ZooKeeper servers are (port 2181) |

### hdfs-site.xml (new settings)
| Setting | Value (lab plan) | Plain meaning |
|---|---|---|
| `dfs.nameservices` | `mycluster` | "There's a cluster called mycluster" |
| `dfs.ha.namenodes.mycluster` | `nn1,nn2` | "It has two NameNodes: nn1 and nn2" |
| `dfs.namenode.rpc-address.mycluster.nn1` / `nn2` | `master1:9000` / `master2:9000` | Where each listens |
| `dfs.namenode.http-address.mycluster.nn1` / `nn2` | `master1:9870` / `master2:9870` | Each web UI |
| `dfs.namenode.shared.edits.dir` | `qjournal://master1:8485;master2:8485;utility:8485/mycluster` | The shared notebook on 3 JournalNodes (port 8485) |
| `dfs.journalnode.edits.dir` | `/opt/hadoop/data/journal` | Where each JournalNode keeps it on disk |
| `dfs.client.failover.proxy.provider.mycluster` | `ConfiguredFailoverProxyProvider` | How clients find the active one |
| `dfs.ha.automatic-failover.enabled` | `true` | ZooKeeper switches over automatically |
| `dfs.ha.fencing.methods` | `sshfence` then `shell(/bin/true)` | Make sure the old active is really stopped (avoid **split brain**: two bosses writing) |
| `dfs.ha.fencing.ssh.private-key-files` | `/root/.ssh/id_rsa` | Key sshfence uses to log in and stop the old active |

> The `rpc-address.<cluster>.<nn>` naming pattern: the cluster name and nickname are part of the setting's **name**, so one file can describe several clusters.

### hadoop-env.sh (append)
`HDFS_JOURNALNODE_USER=root`, `HDFS_ZKFC_USER=root` (needed when starting as root, like the other `*_USER` lines).

### What disappears
The **Secondary NameNode**. In HA, the **Standby NameNode** does the checkpointing (merging the edits log into fsimage) **and** the failover.

---

## 3. Planned lab layout (phase 3)

```
┌──────── master1 ────────┐  ┌──────── master2 ────────┐  ┌──────── utility ────────┐
│ NameNode nn1 (active)   │  │ NameNode nn2 (standby)  │  │ JournalNode             │
│ ZKFC                    │  │ ZKFC                    │  │ ZooKeeper               │
│ JournalNode             │  │ JournalNode             │  └─────────────────────────┘
│ ZooKeeper               │  │ ZooKeeper               │
│ ResourceManager         │  └─────────────────────────┘
└─────────────────────────┘
┌──────── worker1 ────────┐  ┌──────── worker2 ────────┐  ┌───────── edge ──────────┐
│ DataNode                │  │ DataNode                │  │ (client only: hdfs,     │
│ NodeManager             │  │ NodeManager             │  │  spark-submit, beeline) │
└─────────────────────────┘  └─────────────────────────┘  └─────────────────────────┘
```
- JournalNodes and ZooKeeper need an **odd number (3)** so they can vote (majority = 2 of 3).
- Putting them on the masters + one utility box is a common small-cluster pattern.
- ZooKeeper is a **separate Apache project** (not inside the Hadoop download): use the official `zookeeper` Docker image or install it in the image.
- YARN ResourceManager HA (two RMs) is possible too; we start with HDFS HA only.
- **RAM:** ~10–12 GB → switch Codespaces to **4-core / 16 GB**.

---

## 4. First-time start order (different from non-HA!)

Order matters: the shared notebook and referee must exist before the NameNodes.

| # | Where | Command | Why |
|---|---|---|---|
| 1 | master1, master2, utility | start ZooKeeper | The referee must be up first |
| 2 | master1, master2, utility | `hdfs --daemon start journalnode` | The shared notebook must exist before formatting |
| 3 | master1 | `hdfs namenode -format` | Create the catalog **once** (it is also written to the JournalNodes) |
| 4 | master1 | `hdfs --daemon start namenode` | nn1 must be running for the next step |
| 5 | master2 | `hdfs namenode -bootstrapStandby` | **Copy** nn1's catalog to nn2 (do NOT format nn2: that would create a different clusterID) |
| 6 | master1 | `hdfs zkfc -formatZK` | Create HA's folder (znode) in ZooKeeper, once |
| 7 | master1 | `start-dfs.sh` | Starts both NameNodes, JournalNodes, ZKFCs, DataNodes |
| 8 | master1 | `start-yarn.sh` | As before |

### Verify and test failover
```bash
hdfs haadmin -getServiceState nn1          # active
hdfs haadmin -getServiceState nn2          # standby
hdfs dfs -put /etc/hosts /                 # works via hdfs://mycluster
# Kill the active NameNode (on master1):
hdfs --daemon stop namenode
hdfs haadmin -getServiceState nn2          # → active within seconds
hdfs dfs -ls /                             # still works: clients switched automatically
```

---

## 5. Interview one-liners
- *"In HA, `fs.defaultFS` is a nameservice, not a host. hdfs-site maps it to two NameNodes. Clients use a failover proxy provider to find the active one."*
- *"The active NameNode writes edits to a quorum of JournalNodes; the standby tails them, so it's always ready."*
- *"ZooKeeper + ZKFC do automatic failover; fencing prevents split brain."*
- *"There's no Secondary NameNode in HA; the standby does checkpointing."*
