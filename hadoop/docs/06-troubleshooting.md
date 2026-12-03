# 06 · Troubleshooting

Real problems hit while building this lab, plus common ones you will meet. Each: **symptom → cause → fix → lesson**.

> **General method:** read the log/error carefully → check config with `hdfs getconf` / `hadoop envvars` → check logs in `$HADOOP_LOG_DIR` (`/opt/hadoop/logs/*.log`) → if still unclear, read the script/code at the line number in the error.

---

## Cases we hit

### `hadoop --version` → "invalid variable name … --version is not COMMAND"
- **Cause:** Hadoop uses **subcommands without dashes** (like `git status`).
- **Fix:** `hadoop version`
- **Good sign hidden in the error:** `hadoop` was found → `PATH` works.

### `docker cp …` → `invalid output path: directory ".../hadoop" does not exist`
- **Cause:** the parent folder doesn't exist; `docker cp` only creates the last folder.
- **Fix:** `mkdir -p hadoop` first.

### `docker: command not found`
- **Cause:** you are **inside a container** (`root@…#`). Docker lives outside.
- **Fix:** `exit`, then run docker commands in the Codespace terminal.

### Web UI "page isn't working" (e.g. 127.0.0.1:8088)
- **Causes:** (1) the service isn't started yet (no ResourceManager until `start-yarn.sh`); (2) in browser Codespaces, `127.0.0.1` is **your laptop**, not the Codespace.
- **Fix:** start the services; open the URL from the Codespaces **PORTS** tab (globe icon).

### Case 1: Config drift (image built with old config)
```
Storage directory /tmp/hadoop-root/dfs/name has been successfully formatted.
Starting namenodes on [localhost]
ERROR: ... there is no HDFS_NAMENODE_USER defined. Aborting operation.
```
- **Clues:** `/tmp/...` = default folder (our hdfs-site not used); `localhost` = old core-site; missing USER = old hadoop-env.
- **Cause:** `hadoop/conf` was copied out of the test container **before** later edits; the Dockerfile baked in the stale copy.
- **Fix:** re-copy config, verify with `grep`, rebuild, recreate:
  ```bash
  docker compose down -v
  rm -rf conf && docker cp hadoop-test:/opt/hadoop/etc/hadoop ./conf
  grep -A1 "fs.defaultFS" conf/core-site.xml
  docker build -t de-lab/hadoop:3.4.3 .
  docker compose up -d
  ```
- **Lesson:** `hadoop/conf` in the repo is the **single source of truth**. Edit there, then rebuild. (Like deploying an older DAG than the one you tested.)

### Case 2: `sudo: command not found`
```
Starting namenodes on [master]
/opt/hadoop/libexec/hadoop-functions.sh: line 234: sudo: command not found
```
- **Wrong first guess:** `$USER` empty in `docker exec` shells. `export USER=root` changed nothing.
- **Investigation (read the source):**
  ```bash
  grep -n "sudo" /opt/hadoop/libexec/hadoop-functions.sh
  sed -n '215,245p' /opt/hadoop/libexec/hadoop-functions.sh
  ```
  `hadoop_sudo`: *if running as root and a service user is defined, run the service with `sudo -u <user>`*, even if that user is root.
- **Fix:** install `sudo` (it's in the Dockerfile now). Quick test: `apt-get install -y sudo` on master and `ssh workerN "apt-get install -y sudo"`.
- **Lesson:** when an error is unclear, read the code at the reported line. Minimal containers lack tools real servers have.

---

## Common problems you will meet

### `ERROR: Attempting to operate on hdfs namenode as root … no HDFS_NAMENODE_USER defined`
- **Cause:** Hadoop 3 refuses to start services as root unless told which user runs each.
- **Fix:** run as a non-root user (production), or set `HDFS_*_USER` / `YARN_*_USER` in `hadoop-env.sh` (lab) + install `sudo`.

### `ERROR: JAVA_HOME is not set and could not be found.`
- **Cause:** service started over SSH (non-interactive) doesn't read `.bashrc`.
- **Fix:** `export JAVA_HOME=...` in `hadoop-env.sh` on **every** node.

### `hdfs: command not found`
- **Cause:** `PATH` doesn't include `$HADOOP_HOME/bin`.
- **Fix:** add the exports to `~/.bashrc` and `source ~/.bashrc` (Docker: `ENV PATH=...`).

### `java.net.UnknownHostException: master`
- **Cause:** the name `master` can't be translated to an IP (single test container, missing `/etc/hosts` entry, wrong Docker network).
- **Fix:** `/etc/hosts` / DNS on real servers; on Docker, run inside the compose network and check `hostname:` values.

### `Connection refused` to `master:9000`
- **Causes:** NameNode not running (`jps` on master); NameNode listening only on localhost (core-site says `localhost` on the master); firewall.
- **Fix:** start the NameNode; use the same master hostname/IP on all nodes; open port 9000. Check: `ss -tlnp | grep 9000`.

### `Incompatible clusterIDs in /opt/hadoop/data/datanode`
- **Cause:** NameNode was **formatted again**; DataNodes remember the old clusterID.
- **Lab fix:** stop HDFS, clear DataNode dirs (`rm -rf /opt/hadoop/data/datanode/*` on each worker), start again. In Docker: `docker compose down -v`, `up -d`, format once.
- **Production:** never re-format. Restore NameNode metadata from backup.

### `Live datanodes (0)` right after starting
- **Cause:** DataNodes take a few seconds to register; or they failed.
- **Fix:** wait ~10–20 s; check `ssh worker1 jps`; read `/opt/hadoop/logs/hadoop-*-datanode-*.log` on the worker.

### `Datanode denied communication with namenode because hostname cannot be resolved`
- **Cause:** NameNode's reverse DNS check of the DataNode IP fails (some Docker/cloud networks).
- **Fix:** correct DNS/`/etc/hosts`, or (lab) `dfs.namenode.datanode.registration.ip-hostname-check=false` in hdfs-site.xml.

### NameNode stuck in **safe mode**
- **Cause:** on start, the NameNode waits until enough block reports arrive (read-only meanwhile).
- **Check/fix:** `hdfs dfsadmin -safemode get`; usually wait. Force leave (lab): `hdfs dfsadmin -safemode leave`.

### Blocks "under-replicated"
- **Cause:** `dfs.replication` > number of live DataNodes.
- **Fix:** lower replication or add DataNodes. Existing files: `hdfs dfs -setrep -w 2 /path`.

### YARN containers killed: "running beyond virtual memory limits"
- **Fix:** `yarn.nodemanager.vmem-check-enabled=false`.

### Jobs stay ACCEPTED, never RUNNING
- **Cause:** no NodeManager has enough free memory (request > `maximum-allocation-mb`, or memory-mb too small / NodeManagers down).
- **Check:** YARN UI 8088 → Nodes; `yarn node -list`.

### Start script asks for password / "Are you sure you want to continue connecting (yes/no)?"
- **Cause:** passwordless SSH not set, or host key not yet trusted.
- **Fix:** `ssh-copy-id`; connect once manually and type `yes` (lab: `StrictHostKeyChecking no`).

### Codespace says "no codespaces available" in desktop VS Code
- **Fix:** github.com/codespaces in the browser → open; or check VS Code is signed in to the right GitHub account with the **GitHub Codespaces** extension.
