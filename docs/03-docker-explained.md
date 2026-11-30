# Docker for the Hadoop lab, explained simply

This file explains **every Docker command we used** to build the Hadoop cluster:
what it does in plain words, and **what happens if you skip it**.

> Read Part 1 first if Docker feels fuzzy. Parts 2–5 follow the exact order we worked in.

---

## Part 1: Docker in 5 ideas

| Idea | Plain meaning | Data analogy |
|---|---|---|
| **Image** | A frozen, ready-made machine: Ubuntu + Java + Hadoop + our config, saved as one package. It never changes once built. | A **database dump / template** |
| **Container** | An image that has been **started and is running**. You can start many containers from one image. | The **restored, live database** |
| **Dockerfile** | The **recipe** (text file) that tells Docker how to build the image, step by step. | Your **DDL + load script** in Git |
| **Volume** | Storage that lives **outside** the container, so data survives when a container is deleted. | A **permanent schema** (vs a temp schema dropped each session) |
| **Docker Compose** | One file (`docker-compose.yml`) that describes **several containers together** and starts them with one command. | A **DAG file**: all tasks declared once, run with one command |

**The big picture of what we built:**

```
Dockerfile ──(docker build)──► Image: de-lab/hadoop:3.4.3
                                    │
                     docker-compose.yml (docker compose up)
                                    │
              ┌─────────────────────┼─────────────────────┐
              ▼                     ▼                     ▼
         container:            container:            container:
          master                worker1               worker2
     NameNode, SecondaryNN    DataNode              DataNode
     ResourceManager          NodeManager           NodeManager
              └──────────── network: hadoop-net ──────────┘
```

**Where you type commands matters:**

```
Codespace terminal   @rshungu ➜ /workspaces/de-lab $      ← docker commands work HERE
   └── inside a container   root@master:/opt/hadoop#     ← Hadoop commands work HERE (no docker inside)
```

- `docker …` commands **only** work in the Codespace terminal (outside containers). Inside a container you get `docker: command not found`.
- `hdfs`, `start-dfs.sh`, `jps` work **inside** the containers.
- To go **in**: `docker exec -it master bash`. To come **out**: `exit`.

---

## Part 2: Phase 1, experimenting in a test container

We first installed everything **by hand** in a throwaway container (`hadoop-test`), to learn each step, before writing the Dockerfile. Like testing SQL in DBeaver before putting it in a job.

### `docker --version`
- **What it does:** shows whether Docker is installed, and which version.
- **If you skip it:** nothing breaks; it is just a check.

### `docker run hello-world`
- **What it does:** downloads a tiny test image and runs it. Prints "Hello from Docker!".
- **Why:** proves Docker can **download images and start containers**.
- **If you skip it:** nothing breaks; it is just a check.

### `docker run -it --name hadoop-test ubuntu:22.04 bash`
- **What it does:** creates and starts a **new container** from a clean Ubuntu 22.04 image and opens a terminal inside it.

| Part | Meaning |
|---|---|
| `docker run` | Create + start a container |
| `-it` | **i**nteractive + **t**erminal: you can type inside it |
| `--name hadoop-test` | Give it a name so we can find it later |
| `ubuntu:22.04` | The image to start from |
| `bash` | Open a command prompt inside |

- **What you see:** the prompt changes to `root@<id>:/#`. You are now *inside* a fresh, empty Ubuntu.
- **If you skip it:** you would install Java/Hadoop directly in the Codespace instead, and nothing would be reusable as an image.
- **Running it twice with the same name fails** (`name already in use`). Use `docker start -ai hadoop-test` to go back in instead.

### `exit`
- **What it does:** leaves the container and returns to the Codespace terminal. The container **stops but is not deleted**.

### `docker ps -a`
- **What it does:** lists containers. `docker ps` = only running ones; `-a` = **all**, including stopped.
- **Why:** to check `hadoop-test` still exists after a break (status `Exited` = stopped, not deleted).

### `docker start -ai hadoop-test`
- **What it does:** starts the existing (stopped) container again and attaches your terminal to it.
- `-a` = attach your terminal, `-i` = interactive.
- **If you use `docker run` instead:** you get a **brand-new empty** container and lose everything you installed.

### `docker cp hadoop-test:/opt/hadoop/etc/hadoop ./conf`
- **What it does:** **copies files out of** the container into the repo folder. Here: the whole Hadoop config folder → `hadoop/conf`.
- `container:path` = from; `./conf` = to.
- Works even when the container is **stopped**.
- **Why:** the config we edited existed **only inside the container**. Copying it out (1) backs it up and (2) lets the Dockerfile put it into the image.
- **If you skip it:** the image has no config (or old config). This happened to us. See **Case 1** in Part 5.
- **Gotchas we hit:**
  - `directory ".../hadoop" does not exist`: the parent folder must exist first (`mkdir -p hadoop`).
  - `docker: command not found`: you ran it **inside** the container. Run it in the Codespace terminal.

---

## Part 3: Phase 2, building the image

### The Dockerfile (final version)

File: `hadoop/Dockerfile`

```dockerfile
# ---------- Base image ----------
FROM ubuntu:22.04

# Stop apt from asking questions during the build (no one can answer them)
ENV DEBIAN_FRONTEND=noninteractive

# ---------- Java 11 + tools + SSH + sudo ----------
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        openjdk-11-jdk-headless wget ca-certificates nano \
        openssh-server openssh-client sudo && \
    rm -rf /var/lib/apt/lists/*

# ---------- Environment (replaces .bashrc) ----------
ENV HADOOP_VERSION=3.4.3
ENV JAVA_HOME=/usr/lib/jvm/java-11-openjdk-amd64
ENV HADOOP_HOME=/opt/hadoop
ENV HADOOP_CONF_DIR=/opt/hadoop/etc/hadoop
ENV PATH=$PATH:$JAVA_HOME/bin:$HADOOP_HOME/bin:$HADOOP_HOME/sbin

# ---------- Download + extract Hadoop ----------
RUN wget -q https://archive.apache.org/dist/hadoop/common/hadoop-${HADOOP_VERSION}/hadoop-${HADOOP_VERSION}.tar.gz && \
    tar -xzf hadoop-${HADOOP_VERSION}.tar.gz -C /opt && \
    mv /opt/hadoop-${HADOOP_VERSION} ${HADOOP_HOME} && \
    rm hadoop-${HADOOP_VERSION}.tar.gz

# ---------- Data + log folders ----------
RUN mkdir -p ${HADOOP_HOME}/data/namenode \
             ${HADOOP_HOME}/data/datanode \
             ${HADOOP_HOME}/data/tmp \
             ${HADOOP_HOME}/logs

# ---------- Passwordless SSH (lab shortcut: all containers share one key) ----------
RUN mkdir -p /run/sshd /root/.ssh && \
    ssh-keygen -t rsa -P '' -f /root/.ssh/id_rsa && \
    cat /root/.ssh/id_rsa.pub >> /root/.ssh/authorized_keys && \
    printf 'Host *\n  StrictHostKeyChecking no\n  UserKnownHostsFile /dev/null\n  LogLevel ERROR\n' > /root/.ssh/config && \
    chmod 700 /root/.ssh && chmod 600 /root/.ssh/authorized_keys /root/.ssh/config

# ---------- Our configuration ----------
COPY conf/ ${HADOOP_CONF_DIR}/

WORKDIR ${HADOOP_HOME}

# ---------- Start SSH, then keep the container alive ----------
CMD ["/bin/bash", "-c", "service ssh start && tail -f /dev/null"]
```

### What each instruction means, and what breaks without it

| Instruction | Plain meaning | If missing |
|---|---|---|
| `FROM ubuntu:22.04` | Start from a clean Ubuntu | No base system. The build cannot start. |
| `ENV DEBIAN_FRONTEND=noninteractive` | Tell `apt` never to ask questions | Some installs **hang** waiting for an answer nobody can type |
| `RUN apt-get update && apt-get install …` | Install Java 11 and tools | No Java = Hadoop cannot run (`JAVA_HOME` errors) |
| `--no-install-recommends` | Install only what is needed | Bigger image (works, just heavier) |
| `ca-certificates` | Lets `wget` trust https sites | Hadoop download **fails** (https error) |
| `openssh-server` | The program that **answers** SSH on each container | `start-dfs.sh` cannot reach the workers (connection refused) |
| `openssh-client` | The `ssh` command used by master | `start-dfs.sh` cannot connect out |
| `sudo` | Tool Hadoop 3.4.3 uses to launch services as the configured user | `sudo: command not found`, services do not start (**Case 2**) |
| `rm -rf /var/lib/apt/lists/*` | Delete the downloaded software catalog | Bigger image (works, just heavier) |
| `ENV JAVA_HOME … HADOOP_HOME … PATH` | Permanent environment for **everything** in the container | `hdfs: command not found`; Hadoop cannot find Java or itself |
| `ENV HADOOP_VERSION=3.4.3` | Version in one place | Works, but upgrading means editing many lines |
| `RUN wget … tar … mv … rm` | Download, unpack, rename to `/opt/hadoop`, delete the archive | No Hadoop in the image |
| `archive.apache.org` | Permanent download address | `dlcdn` removes old versions, so the build would **break in the future** |
| `RUN mkdir -p …/data/…` | Create the data and log folders | Hadoop usually creates them, but permission surprises are possible |
| `ssh-keygen … authorized_keys … config … chmod` | Passwordless SSH, no yes/no prompt, correct permissions | `start-dfs.sh` asks for passwords or "Are you sure?" and **hangs**; SSH refuses keys with loose permissions |
| `COPY conf/ …` | Put **our** config files into the image | Hadoop runs with **defaults**: local disk, `localhost`, `/tmp` folders, no service users |
| `WORKDIR /opt/hadoop` | Folder you land in | Works, you just land in `/` |
| `CMD … service ssh start && tail -f /dev/null` | On start: run the SSH server, then wait forever | Without SSH: workers unreachable. Without the "wait forever": the container **exits immediately** (a container lives only as long as its main command). |

> **`&&`** = run the next command only if the previous one succeeded (fail fast, like a pipeline task).
> **`\`** at the end of a line = the command continues on the next line.
> **Lab only:** the SSH private key is baked into the image. **Never push this image to a public registry.** On real servers each machine has its own keys and you copy only the master's public key (`ssh-copy-id`).

### `docker build -t de-lab/hadoop:3.4.3 .`
- **What it does:** follows the Dockerfile and creates the **image**.

| Part | Meaning |
|---|---|
| `docker build` | Build an image from a Dockerfile |
| `-t de-lab/hadoop:3.4.3` | **t**ag = the image's name:version |
| `.` | "The Dockerfile and the files it copies are in **this folder**." Run it from `hadoop/` so `conf/` is found. |

- **Layers and cache:** each instruction is saved as a **layer**. On rebuild, Docker **reuses** unchanged layers (`CACHED`) and only redoes steps from the first change onward. That is why the slow download comes **before** `COPY conf/`: editing config does not trigger a new download. Like an incremental pipeline that only reprocesses changed partitions.
- **If you skip it:** there is no image, so Compose has nothing to start.
- **After changing the Dockerfile or `conf/`:** you **must rebuild**, or containers keep using the old image.

### `docker run --rm -it de-lab/hadoop:3.4.3 hadoop version` (and `hadoop conftest`)
- **What it does:** starts a temporary container from the new image, runs one command, then deletes the container (`--rm`).
- **Why:** quick proof that the image has Java + Hadoop (`hadoop version`) and valid config (`hadoop conftest` → `OK`).
- **If you skip it:** nothing breaks; you just find problems later, when it is harder to tell where they come from.

### SSH test
```bash
docker run -d --name ssh-test de-lab/hadoop:3.4.3
docker exec -it ssh-test ssh localhost "hostname && java -version"
docker rm -f ssh-test
```

| Command | Meaning |
|---|---|
| `docker run -d --name ssh-test …` | Start a container in the **background** (`-d` = detached). It runs our CMD (SSH + wait forever). |
| `docker exec -it ssh-test <command>` | Run a command **inside a running** container |
| `ssh localhost "…"` | Inside it, SSH into **itself** with no password. A rehearsal of master → worker. |
| `docker rm -f ssh-test` | Stop and delete the test container (`-f` = force) |

- **Expected:** hostname + Java version, **no password, no yes/no prompt**.
- **If you skip it:** SSH problems show up later inside `start-dfs.sh`, mixed with Hadoop errors.

---

## Part 4: Phase 3, the cluster with Docker Compose

### The compose file

File: `hadoop/docker-compose.yml`

```yaml
name: hadoop-cluster

services:

  # ---------- MASTER: NameNode + SecondaryNameNode + ResourceManager ----------
  master:
    image: de-lab/hadoop:3.4.3
    container_name: master
    hostname: master
    networks:
      - hadoop-net
    ports:
      - "9870:9870"   # NameNode web UI (HDFS)
      - "8088:8088"   # ResourceManager web UI (YARN)
    volumes:
      - namenode-data:/opt/hadoop/data/namenode

  # ---------- WORKER 1: DataNode + NodeManager ----------
  worker1:
    image: de-lab/hadoop:3.4.3
    container_name: worker1
    hostname: worker1
    networks:
      - hadoop-net
    volumes:
      - worker1-data:/opt/hadoop/data/datanode

  # ---------- WORKER 2: DataNode + NodeManager ----------
  worker2:
    image: de-lab/hadoop:3.4.3
    container_name: worker2
    hostname: worker2
    networks:
      - hadoop-net
    volumes:
      - worker2-data:/opt/hadoop/data/datanode

networks:
  hadoop-net:

volumes:
  namenode-data:
  worker1-data:
  worker2-data:
```

| Part | Plain meaning | If missing / wrong |
|---|---|---|
| `image:` | Start all three from **our** image | Nothing to start |
| `container_name:` | Name Docker shows (`docker ps`) and you use in `docker exec master …` | Docker invents names like `hadoop-cluster-master-1` |
| `hostname:` | The name the container **calls itself** | Must match `core-site.xml` (`master`) and `workers` (`worker1`, `worker2`), or Hadoop cannot find the machines |
| `networks: hadoop-net` | Private network; Docker's DNS turns `worker1` into its IP | Containers cannot reach each other by name (`UnknownHostException`) |
| `ports: "9870:9870"` | Codespace port : container port. Opens the web UIs to your browser. | Cluster works, but you cannot see the web pages |
| `volumes:` | Keep the NameNode catalog and DataNode blocks **outside** the containers | Deleting/recreating containers **loses all HDFS data** and you must re-format |

> **YAML rule:** indentation shows what belongs to what. **Spaces only, never tabs.** One wrong space breaks the file.
> `#` starts a comment.

### `docker compose up -d`
- **What it does:** creates the network + volumes, then starts all three containers in the **background**.
- **If you skip it:** no cluster.
- **Re-running it** is safe: it only creates/updates what changed (for example, after rebuilding the image it recreates containers with the new image; volumes keep the data).

### `docker compose ps`
- **What it does:** lists this project's containers and their status. Expect `master`, `worker1`, `worker2` all **Up**.

### `docker exec -it master ssh worker1 hostname` (and `worker2`)
- **What it does:** from master, SSH into each worker by **name** and print its hostname.
- **Why:** proves the three things `start-dfs.sh` needs: **names resolve** (network), **SSH works without a password**, **hostnames match** the `workers` file.
- **Expected:** `worker1`, then `worker2`.

### `docker exec -it master bash`
- **What it does:** opens a terminal **inside** the running master container. The prompt becomes `root@master:/opt/hadoop#`.
- **Then, inside master (Hadoop, not Docker):**
  ```bash
  hdfs namenode -format     # ONCE on a new cluster: create the empty HDFS catalog + clusterID
  start-dfs.sh              # NameNode + SecondaryNameNode on master, DataNodes on workers (via SSH)
  start-yarn.sh             # ResourceManager on master, NodeManagers on workers (via SSH)
  jps                       # list running Java services
  ssh worker1 jps
  ssh worker2 jps
  hdfs dfsadmin -report | grep "Live datanodes"   # expect: Live datanodes (2)
  ```

### `docker compose down -v`
- **What it does:** stops and **deletes** the containers and network. `-v` also deletes the **volumes** (all HDFS data).
- **Why we used it:** to throw away a cluster built with wrong config, before any data existed.
- ⚠️ **Never use `-v` on a cluster with data you care about.** It is like `DROP` on the storage.

### Everyday start/stop (keep your data)

| Command | What happens | HDFS data |
|---|---|---|
| `docker compose stop` | Pause the containers | ✅ kept |
| `docker compose start` | Resume them (then run `start-dfs.sh` / `start-yarn.sh` inside master again) | ✅ kept |
| `docker compose down` | Delete containers + network (volumes stay) | ✅ kept in volumes |
| `docker compose up -d` | Recreate containers; they reattach to the volumes | ✅ kept, **no re-format** |
| `docker compose down -v` | Delete everything **including volumes** | ❌ **gone** |

> Hadoop services do **not** start automatically when containers start. Use `bash scripts/cluster-up.sh` (starts containers, formats only on first run, starts HDFS + YARN), or go into master and run `start-dfs.sh` and `start-yarn.sh` yourself.

---

## Part 5: Troubleshooting cases we hit

### Case 1: the image had old config ("config drift")
**Symptoms after `hdfs namenode -format` and `start-dfs.sh`:**
```
Storage directory /tmp/hadoop-root/dfs/name has been successfully formatted.   ← default folder, not ours
Starting namenodes on [localhost]                                              ← not master
ERROR: ... there is no HDFS_NAMENODE_USER defined                              ← our env block missing
```
**Cause:** `hadoop/conf` was copied out of `hadoop-test` **before** the later edits (core-site → master, hdfs-site, yarn-site, workers, env users). The Dockerfile copied that stale folder.

**Fix:**
```bash
exit                                   # leave master
docker compose down -v                 # safe: no data yet
rm -rf conf
docker cp hadoop-test:/opt/hadoop/etc/hadoop ./conf
grep -A1 "fs.defaultFS" conf/core-site.xml          # check before building!
docker build -t de-lab/hadoop:3.4.3 .
docker compose up -d
```
**Lesson / rule:** `hadoop/conf` in the repo is the **single source of truth**. Edit files **in the repo**, then rebuild. Never edit only inside a container. (Like deploying an old DAG version: the code runs, just not the code you tested.)

### Case 2: `sudo: command not found`
**Symptom:**
```
Starting namenodes on [master]
/opt/hadoop/libexec/hadoop-functions.sh: line 234: sudo: command not found
```
**First guess (wrong):** `$USER` is empty in `docker exec` shells. Setting `export USER=root` changed nothing, so the guess was dropped.

**Real cause, found by reading the source:**
```bash
grep -n "sudo" /opt/hadoop/libexec/hadoop-functions.sh
sed -n '215,245p' /opt/hadoop/libexec/hadoop-functions.sh
```
`hadoop_sudo`: *if running as root and a service user is defined (`HDFS_NAMENODE_USER` …), launch the service with `sudo -u <user>`*. Even when the user is root. Our minimal image had no `sudo`.

| `HDFS_NAMENODE_USER` | Result as root |
|---|---|
| not set | "no HDFS_NAMENODE_USER defined, aborting" |
| set, no sudo | `sudo: command not found` |
| set + sudo installed | ✅ starts |

**Fix:** add `sudo` to the Dockerfile install line, rebuild, `docker compose up -d`. (Quick test before rebuilding: `apt-get install -y sudo` on master and, via `ssh`, on each worker.)

**Lesson:** when the error message is not enough, **read the code at the line number it gives**. On real servers `sudo` is almost always installed, so this is a minimal-container quirk.
