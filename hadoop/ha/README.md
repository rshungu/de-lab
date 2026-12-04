# hadoop/ha: High Availability version of the Hadoop lab (PLANNED)

> **Status:** config written and explained, **not yet run**. The working (non-HA) lab is one level up, in `hadoop/`.
> Full explanation: [docs/10-high-availability.md](../docs/10-high-availability.md)

## What changes compared with `hadoop/`

| | Non-HA lab (`hadoop/`) | HA lab (`hadoop/ha/`) |
|---|---|---|
| NameNodes | 1 (master) | **2**: master1 (nn1), master2 (nn2); one ACTIVE, one STANDBY |
| Secondary NameNode | yes | **no** (the standby does the checkpoints) |
| `fs.defaultFS` | `hdfs://master:9000` | `hdfs://mycluster` (a cluster name) |
| JournalNodes | none | **3** (master1, master2, utility) |
| ZooKeeper | none | **3** (master1, master2, utility) |
| ZKFC | none | **1 per NameNode** (master1, master2) |
| DataNodes / NodeManagers | worker1, worker2 | same |
| Edge node | optional | edge (client only) |
| RAM needed | ~6 GB | ~10–12 GB → Codespaces **4-core / 16 GB** |

## Files here

| File | What it is |
|---|---|
| `conf/core-site.xml` | `fs.defaultFS=hdfs://mycluster` + `ha.zookeeper.quorum` (rest same as lab) |
| `conf/hdfs-site.xml` | nameservice, nn1/nn2 addresses, JournalNodes, failover, fencing (rest same as lab) |
| `conf/hadoop-env-ha-additions.sh` | 2 extra service users (JournalNode, ZKFC) to append to `hadoop-env.sh` |

Still to do in phase 3: Dockerfile/compose for 6 machines, ZooKeeper containers, `workers` file, start script, failover test.
