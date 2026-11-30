# 04 · Configuration reference

Every setting we touched (and the important ones we didn't), with **Hadoop's default**, the **lab value**, what to use **on real servers**, and **what changes** when you change it.

---

## How to read the config files: the comment legend

Every setting in `hadoop/conf/` carries one of these labels:

| Label | Meaning | Effect |
|---|---|---|
| `CHANGED` | We changed it from Hadoop's default | Hadoop uses **our** value |
| `DEFAULT` | We wrote the default out **on purpose**, to document it | **No change**: Hadoop would use this value anyway |
| `OPTIONAL` | Commented out; an example you can switch on | **Not active** until uncommented |
| *(not in the file)* | Not mentioned | Hadoop silently uses its **hidden default** from the jars |

> "Not in the file" and "`DEFAULT` written out" behave **identically**. The written-out one is just visible. Like leaving a column out of an INSERT vs writing its DEFAULT value explicitly.

**Where hidden defaults live:** inside the jars, in `core-default.xml`, `hdfs-default.xml`, `yarn-default.xml`, `mapred-default.xml`. Online: the Apache docs for your version (search "hdfs-default.xml 3.4.3").

**Check what Hadoop actually reads:**
```bash
hdfs getconf -confKey <name>     # e.g. hdfs getconf -confKey dfs.replication
hadoop conftest                  # validate all XML files
hadoop envvars                   # environment as Hadoop sees it
```

---

## core-site.xml: global (where HDFS is, + settings for everyone)

| Setting | Default | Lab (Docker cluster) | Single-node | Real servers | What changing it does |
|---|---|---|---|---|---|
| `fs.defaultFS` | `file:///` (local disk) | `hdfs://master:9000` | `hdfs://localhost:9000` | `hdfs://<master-hostname-or-IP>:9000` (same on **all** servers). HA: `hdfs://<nameservice>` | Tells every service and client where the NameNode is. Wrong value → nodes can't join / clients can't connect. Default → Hadoop never uses HDFS. |
| `hadoop.tmp.dir` | `/tmp/hadoop-${user.name}` | `/opt/hadoop/data/tmp` | same | A permanent data disk path | Scratch folder; other dirs default to living inside it. `/tmp` may be wiped on reboot. |
| `fs.trash.interval` | `0` (trash off) | `1440` (1 day) | same | 1440–10080 | `0`: `hdfs dfs -rm` deletes **forever**. >0: deleted files go to `.Trash` and can be restored for that many minutes. |
| `io.file.buffer.size` | `4096` (4 KB) | `131072` (128 KB) | same | 65536–131072 | Bytes per read/write trip. Bigger = fewer trips (like JDBC fetchSize). Too big wastes memory per open file. |
| `hadoop.security.authentication` | `simple` | `simple` (DEFAULT) | same | `kerberos` at most companies | `simple`: trusts whatever username you claim. `kerberos`: you need a ticket (`kinit`) first. Needs a KDC server. |
| `hadoop.security.authorization` | `false` | `false` (DEFAULT) | same | `true` with Kerberos | Turns on service-level permissions (`hadoop-policy.xml`): who may use which service. |
| `hadoop.http.staticuser.user` | `dr.who` | `root` | your hadoop user | your hadoop user | User the web UIs act as; `dr.who` may be blocked from browsing files. |
| `hadoop.proxyuser.<user>.hosts/groups` | not set | not set | — | Set for Hive/Oozie/Livy users | Lets a service (e.g. HiveServer2) act on behalf of end users. |

> **Authentication** = who you are (login). **Authorization** = what you may do (GRANTs).

---

## hdfs-site.xml: storage

| Setting | Default | Lab | Single-node | Real servers | What changing it does |
|---|---|---|---|---|---|
| `dfs.replication` | `3` | `2` (2 DataNodes) | `1` | `3` | Copies of each block. Must be ≤ number of DataNodes, else blocks stay "under-replicated". Higher = safer, but uses more disk (3× raw data). |
| `dfs.blocksize` | `134217728` (128 MB) | DEFAULT | DEFAULT | 128–256 MB | Size of each stored block = unit of storage and parallelism (~1 task per block). Too small → too many blocks → NameNode memory pressure (**small files problem**). |
| `dfs.namenode.name.dir` | `file://${hadoop.tmp.dir}/dfs/name` | `file:///opt/hadoop/data/namenode` | same | Fast, reliable disk; often **2 paths** (comma-separated) incl. a separate disk/NFS for safety | Where the **metadata** (catalog) lives. Lose it = lose HDFS. |
| `dfs.datanode.data.dir` | `file://${hadoop.tmp.dir}/dfs/data` | `file:///opt/hadoop/data/datanode` | same | One path **per data disk**, comma-separated (e.g. `/data1/dfs,/data2/dfs`) | Where the **blocks** live. More disks listed = more capacity and parallel I/O. |
| `dfs.permissions.enabled` | `true` | `false` | `false` | **`true`** | `false` avoids permission errors while learning. Production must keep `true`. |
| `dfs.namenode.http-address` | `0.0.0.0:9870` | DEFAULT | DEFAULT | DEFAULT or restricted | NameNode web UI address. `0.0.0.0` = reachable from outside. |
| `dfs.namenode.rpc-address` | derived from `fs.defaultFS` | not set | — | Set explicitly in HA | Address the NameNode listens on for clients. |
| `dfs.namenode.datanode.registration.ip-hostname-check` | `true` | not set | — | `true` | NameNode checks a DataNode's IP ↔ hostname. Some Docker networks fail this → set `false` only if you see "hostname cannot be resolved". |
| `dfs.datanode.du.reserved` | `0` | not set | — | e.g. 10–20 GB | Disk space per volume HDFS must **leave free** for the OS/logs. |

---

## yarn-site.xml: compute

| Setting | Default | Lab | Single-node | Real servers | What changing it does |
|---|---|---|---|---|---|
| `yarn.resourcemanager.hostname` | `0.0.0.0` | `master` | `localhost` | master hostname | Where NodeManagers report and clients submit jobs. Wrong → NodeManagers never register. |
| `yarn.nodemanager.resource.memory-mb` | `8192` | `1024` | ~50–70% of RAM | RAM − OS (~10%) − DataNode/NM heaps − other services | RAM each worker **offers** to tasks. Too high → YARN promises memory that doesn't exist → crashes. Too low → wasted hardware. |
| `yarn.nodemanager.resource.cpu-vcores` | `8` | `2` | = cores | cores (minus 1–2 for OS/daemons) | CPU each worker offers. |
| `yarn.scheduler.minimum-allocation-mb` | `1024` | `256` | 512 | 1024–2048 | Smallest slice a task gets. Smaller fits more small tasks. |
| `yarn.scheduler.maximum-allocation-mb` | `8192` | `1024` | = memory-mb | ≤ memory-mb | Largest slice one task may request. Requests above it are rejected. |
| `yarn.nodemanager.vmem-check-enabled` | `true` | `false` | `false` | often `false` | Virtual-memory check wrongly kills healthy Java tasks. Physical memory is still checked. |
| `yarn.log-aggregation-enable` | `false` | `true` | `true` | `true` | Collects task logs into HDFS after a job → `yarn logs -applicationId <id>`. |
| `yarn.nodemanager.aux-services` | empty | OPTIONAL (commented) | `mapreduce_shuffle` if MapReduce | `mapreduce_shuffle` (+ `spark_shuffle` for Spark dynamic allocation) | Extra services in each NodeManager. Needed for MapReduce shuffle. |

---

## hadoop-env.sh: environment (shell script, comments start with `#`)

| Variable | Default | Lab | Real servers | What it does |
|---|---|---|---|---|
| `JAVA_HOME` | not set | `/usr/lib/jvm/java-11-openjdk-amd64` | the JDK path | Services find Java even when started over SSH. Missing → `JAVA_HOME is not set`. |
| `HDFS_NAMENODE_USER`, `HDFS_DATANODE_USER`, `HDFS_SECONDARYNAMENODE_USER` | not set | `root` | not needed if you run as the `hdfs` user (or set to `hdfs`) | Required when starting as **root**: Hadoop 3 refuses otherwise, then launches via `sudo -u <user>` (**sudo must be installed**). |
| `YARN_RESOURCEMANAGER_USER`, `YARN_NODEMANAGER_USER` | not set | `root` | `yarn` | Same for YARN. |
| `HADOOP_HEAPSIZE_MAX` | not set (Java decides, often ~¼ RAM per JVM) | `512m` | per service (see sizing) | Max memory per Hadoop JVM. Unset in small machines → several JVMs may exceed RAM. |
| `HDFS_NAMENODE_OPTS` | not set | not set | e.g. `-Xmx8g` | Per-service JVM options (NameNode heap grows with number of files/blocks). |
| `HADOOP_LOG_DIR` | `$HADOOP_HOME/logs` | DEFAULT | a log disk | Where service logs go. First place to look when something fails. |

---

## workers (Hadoop 2: `slaves`)

| | Default | Lab | Single-node | Real servers |
|---|---|---|---|---|
| Content | `localhost` | `worker1`, `worker2` | `localhost` | all worker hostnames, one per line |

Read **only by the start/stop scripts on the master** to know where to SSH to start DataNodes/NodeManagers. DataNodes join the NameNode by themselves.

---

## Other files in conf/ (shipped templates, not modified)

| File | Purpose | Common at companies? |
|---|---|---|
| `capacity-scheduler.xml` | YARN **queues** (e.g. 60% etl, 40% analytics) | ✅ Yes |
| `hadoop-policy.xml` | Service-level authorization (with `hadoop.security.authorization=true`) | ✅ With security |
| `mapred-site.xml`, `mapred-env.sh` | MapReduce | If MapReduce is used |
| `yarn-env.sh` | YARN-only environment | Optional (hadoop-env.sh covers Java) |
| `kms-site.xml`, `kms-acls.xml` | Key Management Server (encrypted HDFS zones) | Sometimes |
| `hdfs-rbf-site.xml` | Router-based federation (several HDFS as one) | Very large orgs |
| `httpfs-site.xml` | HDFS over HTTP/REST | Sometimes |
| `log4j.properties` | Log format/levels | Tweaked sometimes |

---

## What changes between environments (summary)

| Setting | Docker lab | One real server | Real cluster |
|---|---|---|---|
| `fs.defaultFS` | `hdfs://master:9000` | `hdfs://localhost:9000` | `hdfs://<master>:9000` or HA nameservice |
| `dfs.replication` | 2 | 1 | 3 |
| `yarn.resourcemanager.hostname` | `master` | `localhost` | master hostname |
| NodeManager memory | 1 GB | ~half of RAM | sized per worker |
| `workers` | worker1, worker2 | localhost | all workers |
| Run as | root (+ sudo, + `*_USER=root`) | `hadoop` user | `hdfs` / `yarn` users |
| `dfs.permissions.enabled` | false | false (dev) | **true** |
| Security | simple | simple | **kerberos** |
| Config distribution | baked into one image | — | Ansible / cluster manager / scp |
| Data dirs | Docker volumes | local disk | one path per data disk |
