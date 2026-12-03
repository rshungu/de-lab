# 09 · Decisions and changes log

Why the lab looks the way it does. Each entry: **decision → alternatives → why → what it changes**.

| # | Decision | Alternatives considered | Why | What it changes |
|---|---|---|---|---|
| 1 | **GitHub Codespaces** as the lab machine | Oracle Cloud Always Free, DigitalOcean, laptop Docker | Oracle A1 "out of capacity"; micro shape 1 GB too small; DigitalOcean costs money; Codespaces gives 8 GB RAM free | Remember to **stop** the Codespace (free hours) |
| 2 | **Hadoop 3.4.3** | 2.9.2 (from a tutorial video), 3.5.0 | 2.9.2 is old (2018, unmaintained, Java 7/8 only, port 50070, `slaves` file); 3.5 needs Java 17 and is very new; 3.4 = what companies run | Tutorials for Hadoop 2 differ: `slaves` → `workers`, UI 50070 → 9870 |
| 3 | **Java 11** (OpenJDK headless) | Java 8 | Supported by 3.3/3.4, newer than 8 | Hadoop 2.x would need Java 8 |
| 4 | Install under **/opt/hadoop** (renamed, no version) | `/usr/local`, versioned folder | Linux convention for add-on software; stable path for configs | Upgrades change only the folder |
| 5 | **Test container first**, then Dockerfile | Write Dockerfile directly | Learn each step interactively; Dockerfile becomes the notes | Required copying config out with `docker cp` |
| 6 | **3 containers**: master + 2 workers (master manages only) | Single-node; 2 containers (master also DataNode) | Mirrors production design; clearest for interviews | `workers` = worker1, worker2; replication 2 |
| 7 | **HDFS + YARN**, no MapReduce | Full stack incl. MapReduce | Focus on storage + compute used by Spark/Flink | `mapred-site.xml` untouched; `aux-services` commented |
| 8 | **Start via SSH + start-dfs.sh** (like real servers) | Each container starts its own daemon (no SSH) | Practises the real-server workflow and the `workers` file | Image needs openssh-server/client, shared key, sshd in CMD |
| 9 | `fs.defaultFS = hdfs://master:9000` everywhere | `localhost` on master | localhost = "myself"; NameNode would listen only internally | Single test container can't resolve `master` (expected) |
| 10 | Port **9000** | 8020 (official default) | Common in tutorials and at work | Clients use `hdfs://master:9000` |
| 11 | Data dirs in `/opt/hadoop/data/*` + **Docker volumes** | Defaults under `/tmp` | `/tmp` can be wiped; volumes survive container recreation | `docker compose down -v` deletes data (careful) |
| 12 | Extra core-site settings: trash 1 day, 128 KB buffer, security written out | Leave defaults hidden | Production-like template; learning | Deleted files recoverable for 1 day |
| 13 | YARN memory **1024 MB per NodeManager**, vmem check off, log aggregation on | Defaults (8 GB) | Default would over-promise RAM in an 8 GB Codespace | Small jobs only; raise on bigger machines |
| 14 | `HADOOP_HEAPSIZE_MAX=512m` | Java default (~¼ RAM per JVM) | 5 JVMs must fit in ~6 GB | Raise per service in production |
| 15 | Run as **root** with `HDFS_*_USER=root` | Dedicated users | Simplest in containers | Requires `sudo` (Case 2); never in production |
| 16 | **sudo** added to the image | Remove `*_USER` vars | Hadoop 3.4 launches services via `sudo -u` when root | Dockerfile install line |
| 17 | Download from **archive.apache.org** | dlcdn.apache.org | dlcdn removes old versions → future builds would break | Slower download, permanent URL |
| 18 | **conf/ in repo = single source of truth** | Edit inside containers | Config drift (Case 1) | Edit → rebuild → recreate |
| 19 | Comment legend `CHANGED` / `DEFAULT` / `OPTIONAL` | No comments | Files explain themselves at a new job | See [04](04-configuration-reference.md) |
| 20 | Helper scripts (`cluster-up/stop/status`) | Type commands each time | Fewer mistakes; `cluster-up` formats only on first run | Hadoop doesn't auto-start; scripts do it |
| 21 | **HA config in a separate folder** (`hadoop-ha/`) | Replace the working config | Keep the running lab intact; HA needs more machines and RAM | Phase 3 builds from `hadoop-ha/conf` |
| 22 | HA cluster name **`mycluster`**, NameNode port **9000** | 8020 | Consistent with the non-HA lab | `fs.defaultFS=hdfs://mycluster` |
| 23 | JournalNodes + ZooKeeper on **master1, master2, utility** | Dedicated machines each | Common small-cluster pattern; odd number (3) for voting | 6 containers in phase 3 |
| 24 | Fencing **sshfence, then shell(/bin/true)** | sshfence only | sshfence fails if the old active machine is fully dead; the fallback lets failover continue | Needs the SSH key path |
| 25 | **Edge node** next (phase 2) | Skip | How you work at a job: run clients from an edge node, not the master | One extra container, no services |
| 26 | **Repo restructured**: everything Hadoop moved into `hadoop/` (docs → `hadoop/docs/`, `hadoop-ha/` → `hadoop/ha/`); repo root = whole DE lab | Keep Hadoop at the root | de-lab covers many tools (PostgreSQL, Kafka, Spark, Trino, Airflow…); each gets its own folder | Hadoop paths now start with `hadoop/`; root README is the lab overview |
| 27 | Next platform on **DigitalOcean real servers** (not containers) | AWS EC2, Codespaces only | Simpler pricing, per-second billing; real multi-server practice | See `docs/00-platform-plan.md` at repo root |

---

## Change history

| Date | Change |
|---|---|
| 2026-11-26 → 27 | Oracle Cloud attempts (capacity issues); FastAPI idea parked |
| 2026-11-28 | Codespace + repo `de-lab`; test container; Java 11; Hadoop 3.4.3 downloaded and extracted; `.bashrc`; `hadoop-env.sh` JAVA_HOME; `core-site.xml` |
| 2026-11-30 | Layout decided (master + 2 workers + YARN); `core-site` → master + extra settings; `hdfs-site`, `yarn-site`, `workers`, env users/heap; Dockerfile (+ SSH); compose; fixed config drift and missing sudo; cluster running: **Live datanodes (2)**; repo docs |
| 2026-11-30 | HA config (`hadoop-ha/`, later moved to `hadoop/ha/`), docs 10 (HA) and 11 (edge node + roadmap) |
| 2026-12-03 | Repo restructured (Hadoop module in `hadoop/`); lab-wide platform plan and tools landscape added |
