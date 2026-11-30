# hadoop/conf: Hadoop configuration (single source of truth)

These files are copied into the image by the Dockerfile (`COPY conf/ ${HADOOP_CONF_DIR}/`).
**Edit them here, then rebuild** (`docker build -t de-lab/hadoop:3.4.3 .`) and recreate (`docker compose up -d`).
Never edit only inside a running container (config drift).

## Comment legend (in the XML files)
| Label | Meaning |
|---|---|
| `CHANGED` | We changed Hadoop's default |
| `DEFAULT` | Default written out on purpose (no effect, documentation) |
| `OPTIONAL` | Commented-out example; uncomment to enable |
| not in file | Hadoop's hidden default applies |

## Files we changed
| File | Type | What we set |
|---|---|---|
| `core-site.xml` | XML | `fs.defaultFS=hdfs://master:9000`, tmp dir, trash, buffer size, security (written out), web UI user |
| `hdfs-site.xml` | XML | replication 2, block size (written out), NameNode/DataNode dirs, permissions off, UI address |
| `yarn-site.xml` | XML | RM hostname `master`, NodeManager 1 GB / 2 cores, min/max allocation, vmem check off, log aggregation |
| `workers` | text | `worker1`, `worker2` |
| `hadoop-env.sh` | shell | **appended at the end** (rest is Hadoop's commented template): see below |

### Our block at the end of hadoop-env.sh
```bash
export JAVA_HOME=/usr/lib/jvm/java-11-openjdk-amd64

# ================= DE-LAB SETTINGS =================
# CHANGED: which user runs each service. Default: not set.
# Hadoop 3 refuses to start services as root without these (and then uses sudo -u <user>).
# Production: use dedicated users (hdfs, yarn), never root.
export HDFS_NAMENODE_USER=root
export HDFS_DATANODE_USER=root
export HDFS_SECONDARYNAMENODE_USER=root
export YARN_RESOURCEMANAGER_USER=root
export YARN_NODEMANAGER_USER=root

# CHANGED: max memory (heap) per Hadoop Java service. Default: not set (Java decides, often ~1/4 of RAM).
export HADOOP_HEAPSIZE_MAX=512m

# DEFAULT: where services write their logs. First place to look when something fails.
export HADOOP_LOG_DIR=${HADOOP_HOME}/logs
```
Lines starting with `#` (including Hadoop's own examples like `# export HDFS_NAMENODE_USER=hdfs`) are comments and ignored.

## Files shipped by Hadoop, not modified
| File | Purpose |
|---|---|
| `capacity-scheduler.xml` | YARN queues (common at companies) |
| `hadoop-policy.xml` | Service-level authorization (with `hadoop.security.authorization=true`) |
| `mapred-site.xml`, `mapred-env.sh` | MapReduce (not used) |
| `yarn-env.sh` | YARN-only environment (hadoop-env.sh covers Java) |
| `kms-site.xml`, `kms-acls.xml` | Key Management Server (HDFS encryption) |
| `hdfs-rbf-site.xml` | Router-based federation |
| `httpfs-site.xml` | HDFS over HTTP/REST |
| `log4j.properties` and others | Logging and misc templates |

## Check what Hadoop reads
```bash
hadoop conftest                       # all XML valid → OK
hdfs getconf -confKey fs.defaultFS    # any setting
hadoop envvars                        # environment
```
