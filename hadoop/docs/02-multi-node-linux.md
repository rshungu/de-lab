# 02 · Multi-node Hadoop on real Linux servers

**Example:** you are given 5 servers. You choose 1 master + 4 workers.

| Role | Hostname (example) | IP (example) | Runs |
|---|---|---|---|
| Master | `master` (or `nn01`) | 10.10.23.41 | NameNode, SecondaryNameNode, ResourceManager |
| Worker | `worker1` | 10.10.23.42 | DataNode, NodeManager |
| Worker | `worker2` | 10.10.23.43 | DataNode, NodeManager |
| Worker | `worker3` | 10.10.23.44 | DataNode, NodeManager |
| Worker | `worker4` | 10.10.23.45 | DataNode, NodeManager |

> Do [01-single-node-linux](01-single-node-linux.md) Phase 0–1 (Java, Hadoop in `/opt/hadoop`, environment) on **every** server first, or automate it (Ansible).

---

## Phase A1: Make the servers know each other

### Name resolution (`/etc/hosts` on ALL servers, or company DNS)
```bash
sudo tee -a /etc/hosts << 'EOF'
10.10.23.41 master
10.10.23.42 worker1
10.10.23.43 worker2
10.10.23.44 worker3
10.10.23.45 worker4
EOF
ping -c 1 worker1
```
- `/etc/hosts` is a lookup table: **name → IP**. Docker Compose does this automatically with its DNS.
- **If skipped:** `UnknownHostException: master` / workers can't find the master.
- Each server's own hostname should match: `hostnamectl set-hostname worker1`.

### Passwordless SSH: master → every worker
On the **master**, as the hadoop user:
```bash
ssh-keygen -t rsa -P '' -f ~/.ssh/id_rsa
for h in master worker1 worker2 worker3 worker4; do ssh-copy-id hadoop@$h; done
ssh worker1 hostname       # must print worker1 with no password
```
- `ssh-copy-id` puts the master's **public** key into each server's `authorized_keys`. The private key never leaves the master.
- **Docker difference:** our image shares one key between all containers (lab shortcut only).

### Firewall: open ports between cluster servers
`9000` (NameNode), `9866` (DataNode data), `9864`, `9870`, `9868`, and for YARN `8032`, `8030`, `8031`, `8088`, `8042` and NodeManager ports. Simplest in a private network: allow all traffic **between** cluster IPs; expose web UIs only to admins.

---

## Phase A2: One identical config for every server

| File | Value for this cluster |
|---|---|
| `core-site.xml` | `fs.defaultFS` = `hdfs://master:9000` (**same on all 5 servers, master included**) |
| `hdfs-site.xml` | `dfs.replication` = `3` (≤ 4 DataNodes); name dir + data dir paths |
| `yarn-site.xml` | `yarn.resourcemanager.hostname` = `master`; NodeManager memory/cores **sized to each worker** |
| `hadoop-env.sh` | `JAVA_HOME`, heap sizes, log dir |
| `workers` (master) | `worker1` … `worker4`, one per line (master **not** listed: it doesn't store/compute) |

Why **not** `localhost` on the master: the NameNode would listen only on 127.0.0.1 and no worker could reach it. A server is "the master" because the NameNode **runs** there.

### Copy the config to everyone
Edit once on the master (or in Git), then push:
```bash
for h in worker1 worker2 worker3 worker4; do
  scp $HADOOP_CONF_DIR/*.xml $HADOOP_CONF_DIR/hadoop-env.sh $HADOOP_CONF_DIR/workers hadoop@$h:$HADOOP_CONF_DIR/
done
```
At scale companies use **Ansible** (one playbook pushes the same files to all hosts) or a **cluster manager** (Cloudera Manager, Ambari).
```yaml
# Ansible idea (sketch)
- hosts: hadoop
  tasks:
    - copy: { src: conf/, dest: /opt/hadoop/etc/hadoop/ }
```
- **If config differs:** e.g. a worker with an old `localhost` core-site never joins the cluster.
- **After any config change:** restart the affected services (they read config only at start).

---

## Phase A3: Start the cluster (from the master only)

```bash
hdfs namenode -format      # master only, ONCE
start-dfs.sh               # NameNode here; DataNodes on workers via SSH
start-yarn.sh              # ResourceManager here; NodeManagers on workers via SSH
```

### Verify
```bash
jps                                      # master: NameNode, SecondaryNameNode, ResourceManager
for h in worker1 worker2 worker3 worker4; do echo "== $h"; ssh $h jps; done   # DataNode, NodeManager
hdfs dfsadmin -report | grep "Live datanodes"    # Live datanodes (4)
yarn node -list                          # 4 RUNNING NodeManagers
```
Web: `http://master:9870` (Datanodes: 4) and `http://master:8088` (Nodes: 4).

### Smoke test
```bash
hdfs dfs -mkdir -p /test
hdfs dfs -put /etc/hosts /test/
hdfs fsck /test/hosts -files -blocks -locations    # 3 locations (replication 3)
```

---

## Phase B: Make it useful (the data engineer's part)

| # | Step | Example |
|---|---|---|
| 9 | Folder layout for data layers | `/data/raw`, `/data/staging`, `/data/curated` (like raw → staging → core schemas) |
| 10 | Users and permissions | `dfs.permissions.enabled=true`; `hdfs dfs -chown`, `-chmod` per team folder |
| 11 | Connect tools | Give Spark/Hive/Flink/Trino the config (`HADOOP_CONF_DIR`) or full paths `hdfs://master:9000/...` |
| 12 | Load data, run pipelines | Ingest files, Spark on YARN, schedule with Airflow |
| 13 | Monitor | Web UIs, `hdfs dfs -du -h /`, `hdfs dfsadmin -report`, logs in `$HADOOP_LOG_DIR` |
| 14 | Protect NameNode metadata | Back up `dfs.namenode.name.dir`; consider HA (2 NameNodes) |

---

## Production extras (not needed in the lab)
- **Dedicated users** `hdfs` and `yarn` (Hadoop's own templates use these), never root.
- **High availability:** 2 NameNodes + 3 JournalNodes + 3 ZooKeeper (see concepts §10).
- **Security:** Kerberos (`hadoop.security.authentication=kerberos`), service authorization, TLS.
- **Time sync:** NTP/chrony on all servers (clock drift causes odd failures, especially with Kerberos).
- **Services as systemd units** so they restart after reboot.
- **Rack awareness** so replicas are spread across racks.
- Size disks, RAM, cores with [07-sizing-guide](07-sizing-guide.md).
