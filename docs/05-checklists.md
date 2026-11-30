# 05 · Checklists

Copy into a ticket or notebook and tick as you go.

---

## Single-node (one machine)

- [ ] 1. Machine has enough RAM (≥ 4 GB, 8 GB comfortable): `free -h`, `nproc`
- [ ] 2. Java compatible with the Hadoop version: `java -version`
- [ ] 3. Hadoop extracted to `/opt/hadoop`
- [ ] 4. `JAVA_HOME`, `HADOOP_HOME`, `HADOOP_CONF_DIR`, `PATH` in `~/.bashrc` → `source ~/.bashrc` → `hadoop version`
- [ ] 5. `JAVA_HOME` in `hadoop-env.sh`
- [ ] 6. If running as root: `HDFS_*_USER` / `YARN_*_USER` in `hadoop-env.sh` **and** `sudo` installed
- [ ] 7. `core-site.xml`: `fs.defaultFS = hdfs://localhost:9000`
- [ ] 8. `core-site.xml`: `hadoop.tmp.dir` off `/tmp`
- [ ] 9. `hdfs-site.xml`: replication 1, NameNode dir, DataNode dir
- [ ] 10. (YARN) `yarn-site.xml`: RM hostname, NodeManager memory/cores
- [ ] 11. `hadoop conftest` → OK
- [ ] 12. Passwordless SSH to localhost (or use `hdfs --daemon start …`)
- [ ] 13. `hdfs namenode -format` **once**
- [ ] 14. `start-dfs.sh` (+ `start-yarn.sh`)
- [ ] 15. `jps`: NameNode, DataNode, SecondaryNameNode (+ ResourceManager, NodeManager)
- [ ] 16. Web UI 9870 (and 8088)
- [ ] 17. Smoke test: `hdfs dfs -mkdir`, `-put`, `-ls`, `-cat`

---

## Multi-node: extra items

- [ ] 1. Same Java + Hadoop version on **every** node
- [ ] 2. Every node reaches the others **by name** (`/etc/hosts` or DNS; Docker: compose network). Test: `ping worker1`
- [ ] 3. `fs.defaultFS` points to the master **by name/IP**, same on all nodes (not localhost)
- [ ] 4. Replication ≤ number of DataNodes
- [ ] 5. `workers` file on master lists the workers
- [ ] 6. Passwordless SSH master → every worker (`ssh worker1 hostname`)
- [ ] 7. **Identical** config files on all nodes
- [ ] 8. Ports open between nodes (9000, 9866, 9864, 9870, 8032, 8030, 8031, 8088, 8042)
- [ ] 9. Format the NameNode **only on the master**, once
- [ ] 10. Start from the master: `start-dfs.sh`, `start-yarn.sh`
- [ ] 11. Verify: `jps` on each node; `Live datanodes (N)`; `yarn node -list`
- [ ] 12. Real servers: dedicated users (`hdfs`, `yarn`), clocks synced (NTP), services as systemd units

---

## Phase A: Get the cluster running (often the platform/infra team)

- [ ] 1. Same Hadoop + config on every server (scp / Ansible / image)
- [ ] 2. Servers find each other by name (`/etc/hosts`, DNS)
- [ ] 3. Passwordless SSH master → workers
- [ ] 4. Format the NameNode **once** (master)
- [ ] 5. `start-dfs.sh`, then `start-yarn.sh` from the master
- [ ] 6. `jps` on each server shows the right services
- [ ] 7. `hdfs dfsadmin -report` shows all DataNodes live; web UIs 9870 / 8088
- [ ] 8. Smoke test: mkdir, put, ls, cat, `fsck -files -blocks -locations`

## Phase B: Make it useful (the data engineer's part)

- [ ] 9. Folder layout for data layers: `/data/raw`, `/data/staging`, `/data/curated`
- [ ] 10. Users and permissions per team/folder (permissions **on** in production)
- [ ] 11. Connect tools: Spark, Hive, Flink, Trino (via `HADOOP_CONF_DIR` or full `hdfs://` paths)
- [ ] 12. Load data, run pipelines (Spark on YARN, Airflow scheduling)
- [ ] 13. Monitor: web UIs, `hdfs dfs -du -h /`, DataNode health, `$HADOOP_LOG_DIR`
- [ ] 14. Protect NameNode metadata: back up `dfs.namenode.name.dir`; plan HA

---

## Docker lab: daily routine

- [ ] Resume Codespace (github.com/codespaces)
- [ ] `cd /workspaces/de-lab/hadoop`
- [ ] Changed `conf/` or Dockerfile? → `docker build -t de-lab/hadoop:3.4.3 .`
- [ ] `bash scripts/cluster-up.sh`
- [ ] `bash scripts/cluster-status.sh` → `Live datanodes (2)`
- [ ] Work: `docker exec -it master bash`
- [ ] Done: `bash scripts/cluster-stop.sh`, then stop the Codespace
- [ ] Commit changes: `git add -A && git commit -m "..." && git push`
