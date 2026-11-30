# 00 · Hadoop concepts, explained simply

Read this whenever the words *NameNode*, *NodeManager*, *core-site.xml* or *.bashrc* start to blur.

---

## 1. Hadoop is a team of programs

Hadoop is not one program. It is several programs (**services**, also called **daemons**) that run in the background and talk to each other.

| Half | Job | Its programs |
|---|---|---|
| **HDFS** (storage) | Stores files, split into blocks, across machines | **NameNode** + **DataNode** |
| **YARN** (compute) | Hands out CPU and memory to jobs (Spark, Flink, MapReduce) | **ResourceManager** + **NodeManager** |

| Service | Job | Analogy | How many |
|---|---|---|---|
| **NameNode** | The **catalog**: which file is split into which blocks, and which machine holds each block. Never stores data itself. | A Hive metastore, but for files / a reception desk | 1 per cluster (master) |
| **DataNode** | The **shelves**: stores the actual blocks on the machine's disk | Storage | 1 per worker |
| **ResourceManager** | The **decider**: knows free CPU/RAM on every machine, decides which machine runs which task. Never runs work itself. | A taxi app's central system | 1 per cluster (master) |
| **NodeManager** | The **doer**: reports "I'm alive, this much is free", starts tasks when told | A taxi driver's phone | 1 per worker |
| **SecondaryNameNode** | A **helper** that periodically merges the NameNode's change log into a fresh catalog snapshot, so restarts are fast. **Not a backup.** | Housekeeping job | 1 (master) |

> **Memory aid:** NameNode = **WHERE** the data is. DataNode = the data itself. ResourceManager **DECIDES**. NodeManager **DOES**.

**Example (YARN):** you submit a job → the ResourceManager checks who has free memory → tells NodeManager A "run this task" → the task runs on machine A → NodeManager A reports "done, memory free again".

---

## 2. Single-node vs multi-node

| | Single-node (pseudo-distributed) | Multi-node |
|---|---|---|
| Machines | 1 | 1 master + 2 or more workers |
| What runs where | **All** services on one machine | Master: NameNode + ResourceManager. Workers: DataNode + NodeManager |
| `fs.defaultFS` | `hdfs://localhost:9000` | `hdfs://master:9000` (or the master's IP/hostname) |
| Replication | 1 (only one DataNode) | ≤ number of DataNodes (we use 2) |
| Good for | Learning commands and how pieces connect | Learning replication, failure, real cluster admin |

**Rules:**
- **One DataNode per machine.** Want 2 DataNodes → 2 machines (containers).
- **NodeManager belongs to YARN**, not HDFS. It comes paired with a ResourceManager.
- On every worker, DataNode and NodeManager sit **side by side**: *bring the compute to the data* (like running a query inside the database instead of exporting the table).

---

## 3. Why every service needs memory (Java and the JVM)

Hadoop is written in **Java**. Each service runs in its **own JVM** (Java Virtual Machine) with its own memory (the **heap**, set with e.g. `-Xmx512m` or `HADOOP_HEAPSIZE_MAX`).

```
NameNode         -> own JVM -> ~512 MB
DataNode         -> own JVM -> ~512 MB
ResourceManager  -> own JVM -> ~512 MB
NodeManager      -> own JVM -> ~512 MB
------------------------------------------
                    ~2 GB before any job runs
```
Jobs then start **more** JVMs (like Spark driver + executors). That is why a 1–2 GB machine is too small and 8 GB is comfortable.

- `jps` lists running Java programs (one line per service).
- **Java version must match the Hadoop version:** Hadoop 2.x → Java 7/8. Hadoop 3.3/3.4 → Java 8/11. Hadoop 3.5 → Java 17 (server side).

---

## 4. Ports: "the NameNode listens on 9000"

A **port** is the numbered door a program waits behind. **"Listens"** = running and waiting at that door.

```
Oracle DB   -> 1521
PostgreSQL  -> 5432
SSH         -> 22
NameNode    -> 9000
```

Who knocks on the NameNode's door? You (`hdfs dfs -ls /`), the DataNodes ("I'm alive"), and Spark/Hive/Flink when they read or write HDFS. At work you have seen paths like `hdfs://10.10.25.11:9000/warehouse/`: that host:port **is** the NameNode's address.

**The NameNode gives directions, not data:**
```
Spark --knock on 9000--> NameNode: "I want to write part-0001.parquet"
NameNode --answers-->     "Write to the DataNodes on worker1 and worker2"
Spark --sends data-->     DataNodes directly (port 9866)
```
Like a reception desk: it tells you the room; the boxes go straight to the room.

| Port | Who | Used for |
|---|---|---|
| 9000 / 8020 | NameNode | Clients and DataNodes talk to it |
| 9870 | NameNode | Web UI |
| 9866 | DataNode | Block data transfer |
| 9864 | DataNode | Web UI |
| 9868 | SecondaryNameNode | Web UI |
| 8088 | ResourceManager | YARN web UI |
| 8032 | ResourceManager | Job submission |
| 8042 | NodeManager | Web UI |

---

## 5. localhost vs master vs an IP

| Value | Means |
|---|---|
| `localhost` | **"Myself"**: different on every machine |
| `master` | **That specific machine** (same for everyone); a name translated to an IP by Docker DNS or `/etc/hosts`/company DNS |
| `10.10.23.41` | The machine's IP address |

- If a worker's config says `localhost:9000`, it looks for the NameNode **on itself** → connection refused. (Like sharing a DBeaver profile with host `localhost`: on a colleague's laptop it points to *their* laptop.)
- **Use the same value on every server, master included.** If the master's own config said `localhost`, the NameNode would listen only internally (127.0.0.1) and no worker could reach it (like PostgreSQL with `listen_addresses='localhost'`).
- A server becomes "the master" because of **which services run on it**, not because its config says localhost.
- Prefer **hostnames** over IPs (IPs change; names can be re-pointed). On HA clusters the value is a **cluster name** like `hdfs://mycluster`.
- `0.0.0.0` (e.g. web UI addresses) = "listen on every network door" (reachable from outside).

---

## 6. Environment: .bashrc vs hadoop-env.sh vs Dockerfile ENV

### Why environment variables at all
- `JAVA_HOME`: where Java is. `HADOOP_HOME`: where Hadoop is. `HADOOP_CONF_DIR`: where config is.
- `PATH`: the **list of folders the terminal searches** for commands (like `search_path` in PostgreSQL). Adding Hadoop's `bin`/`sbin` lets you type `hdfs` from anywhere.
- `export` makes a variable visible to programs you start.

### The story
1. `hdfs: command not found` → Linux doesn't know where Hadoop is.
2. You `export PATH=...` → works.
3. Log out, come back → broken again (exports only live for that session; like `SET search_path` in one DBeaver session).
4. Put the exports in `~/.bashrc` → they run at **every login**. Permanent.

### Why hadoop-env.sh too
- `.bashrc` runs for **a person opening a terminal (interactive)**.
- `start-dfs.sh` on the master starts DataNodes on workers by sending **one command over SSH (non-interactive)**. Ubuntu's `.bashrc` begins with *"If not running interactively, don't do anything"*, so the exports at the bottom are **never reached** → `JAVA_HOME is not set`.
- `hadoop-env.sh` is read by **every Hadoop service whenever it starts**, however it was started. So `JAVA_HOME` must be there.

| Where | Lasts | Used by |
|---|---|---|
| Typed in terminal | Until logout | That session |
| `~/.bashrc` | Every login | That user, typing |
| `/etc/profile.d/hadoop.sh` | Every login | **All** users |
| `hadoop-env.sh` | Always | **Hadoop's services**, however started |
| Dockerfile `ENV` | Always | Everything in the container |

> Analogy: `.bashrc` = settings in **your DBeaver profile**. `hadoop-env.sh` = settings **inside the job's own config** (a 2 a.m. job with nobody logged in only sees these).

---

## 7. The configuration files

All in `$HADOOP_CONF_DIR` (`/opt/hadoop/etc/hadoop/`).

| File | Scope | Answers | Analogy |
|---|---|---|---|
| `core-site.xml` | **Global**: everything and everyone (incl. Spark/Flink/Hive) | **Where is HDFS?** (`fs.defaultFS`), temp folder, trash, security mode | The connection string |
| `hdfs-site.xml` | **Storage** | How many copies, block size, where metadata and blocks live on disk | Table storage settings |
| `yarn-site.xml` | **Compute** | Where the ResourceManager is, how much RAM/CPU each worker offers | A resource pool |
| `mapred-site.xml` | MapReduce | Only if you run MapReduce | — |
| `hadoop-env.sh` | **Environment** for all services | Java location, service users, heap size, log folder | A job's run settings (account, memory, log path) |
| `workers` (Hadoop 2: `slaves`) | Start scripts | Which machines to start DataNodes/NodeManagers on | The shift manager's contact list |

- `*-site.xml` = **what Hadoop should do**. `*-env.sh` = **the environment it runs in**.
- **Defaults and overrides:** every setting already has a default inside Hadoop's jars (`core-default.xml`, `hdfs-default.xml`, `yarn-default.xml`). The `*-site.xml` files **override** what you want to change. Like a column `DEFAULT`: leave it out and the default applies.
- **XML shape:** each `<property>` is a row with `<name>` (key) and `<value>`; `<configuration>` holds the rows; `<!-- -->` is a comment.

### Metadata vs data
| Setting (hdfs-site.xml) | Holds | Analogy |
|---|---|---|
| `dfs.namenode.name.dir` | **Metadata**: the catalog (fsimage, edits, VERSION) | The metastore |
| `dfs.datanode.data.dir` | **The blocks** (files named `blk_1073741825`…) | The data files |

Files you see in HDFS (`/data/raw/transactions.csv`) are a **logical view**. On disk they are block files you cannot recognise by name. Lose the NameNode folder and the blocks still exist, but nobody knows what they belong to (like dropping the metastore but keeping the Parquet files).

### Block size vs buffer size
| | `dfs.blocksize` (128 MB) | `io.file.buffer.size` (128 KB in our config) |
|---|---|---|
| Answers | How big each **stored piece** of a file is | How much data **travels per trip** while reading/writing |
| Lives | On disk, permanently | In memory, briefly |
| Analogy | How a table is split into files/partitions (≈ 1 Spark task per block) | JDBC `fetchSize` (rows per round trip) |

---

## 8. Formatting the NameNode

`hdfs namenode -format` does **not** wipe disks. It **creates a brand-new, empty catalog** in `dfs.namenode.name.dir`:
```
current/VERSION      ← cluster ID card (clusterID, namespaceID)
current/fsimage_...  ← empty catalog (just "/")
current/seen_txid    ← change counter
```
Like `CREATE DATABASE` / `schematool -initSchema` for a Hive metastore.

Each DataNode records the **clusterID** the first time it joins. Format again → new clusterID → DataNodes refuse to join (`Incompatible clusterIDs`) and the old catalog is gone → **data effectively lost**.

> **Rule:** format **once, on the master, on a new cluster**. Never again on a cluster with data.

---

## 9. What start-dfs.sh actually does

You log into **the master only** and run `start-dfs.sh`:
```
1. Starts the NameNode on master itself (and the SecondaryNameNode)
2. Opens the `workers` file: worker1, worker2
3. For each: ssh worker1 "start a DataNode", ssh worker2 "start a DataNode"
4. Each DataNode reads core-site.xml on ITS OWN machine, sees master:9000, reports in
```
`start-yarn.sh` does the same for ResourceManager (master) + NodeManagers (workers).

- Needs **passwordless SSH** master → workers (scripts can't type passwords).
- The `workers` file is only a **convenience list for the start scripts**. The NameNode learns about DataNodes because they **report in themselves**.
- **Every server needs identical config files.** Each reads its own local copy; each service uses only the lines it needs.

---

## 10. Production-style cluster (for later)

| Machine | Runs |
|---|---|
| Master 1 | NameNode (**ACTIVE**), ResourceManager (ACTIVE), ZooKeeper, JournalNode |
| Master 2 | NameNode (**STANDBY**), ResourceManager (STANDBY), ZooKeeper, JournalNode |
| Workers 1–N | DataNode + NodeManager |

- Two masters = no single point of failure. **JournalNodes** keep a shared change log so the standby stays in sync. **ZooKeeper** is the referee that promotes the standby (both need an odd number, usually 3).
- Files are split into **128 MB blocks**, each stored on **3 workers** (replication 3).

**Flink streaming on YARN:** job submitted → ResourceManager starts Flink's **JobManager** in a container → JobManager asks for **TaskManager** containers on workers → TaskManagers read Kafka partitions in parallel → write to HDFS (NameNode says where; data pipelines DataNode → DataNode → DataNode) → periodic **checkpoints** (state + Kafka offsets) to HDFS.

| Layer | Boss | Workers |
|---|---|---|
| YARN (cluster) | ResourceManager | NodeManagers |
| Flink (one job) | JobManager | TaskManagers |

**Failures:** a worker dies → NameNode re-replicates its blocks; Flink restarts from the last checkpoint elsewhere. Active master dies → ZooKeeper promotes the standby within seconds.
