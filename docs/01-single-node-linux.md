# 01 · Single-node Hadoop on one real Linux server

**Goal:** NameNode, DataNode, SecondaryNameNode (+ optionally ResourceManager, NodeManager) all on **one** Ubuntu server.
**Use for:** a dev box, an interview task, learning commands.

> Same steps we did in the Docker test container, written for a normal server. Where Docker differs, it's noted.

---

## Phase 0: Before you start

| Check | Command | Need |
|---|---|---|
| RAM | `free -h` | ≥ 4 GB (8 GB comfortable) |
| CPUs | `nproc` | ≥ 2 |
| Disk | `df -h /` | ≥ 20 GB free |
| OS | `cat /etc/os-release` | Ubuntu 22.04 assumed (others: replace `apt-get`) |
| Sudo rights | `sudo -v` | Needed to install packages |

**Recommended on real servers:** a **dedicated user** to run Hadoop (not root):
```bash
sudo adduser hadoop          # create user "hadoop"
sudo usermod -aG sudo hadoop # optional: let it use sudo
su - hadoop                  # switch to it; do the rest as this user
```
*Why:* running services as root is risky (a bug or mistake can damage the whole system). Each user also has their own `.bashrc`, so the environment goes in **this** user's `.bashrc`.

---

## Phase 1: Install

### Step 1: Java (must match the Hadoop version)
```bash
sudo apt-get update
sudo apt-get install -y openjdk-11-jdk-headless
java -version
ls /usr/lib/jvm          # find the exact folder, e.g. java-11-openjdk-amd64
```
- `apt-get update` refreshes the software list; `-y` answers yes; `headless` = no graphics parts (servers have no screen).
- `java-1.11.0-openjdk-amd64` next to `java-11-openjdk-amd64` is just a **shortcut (symlink)** to the same Java.
- **If skipped:** Hadoop cannot run at all.

### Step 2: Download and extract Hadoop into /opt
```bash
cd /opt
sudo wget https://archive.apache.org/dist/hadoop/common/hadoop-3.4.3/hadoop-3.4.3.tar.gz
sudo tar -xzf hadoop-3.4.3.tar.gz
sudo mv hadoop-3.4.3 hadoop
sudo rm hadoop-3.4.3.tar.gz
sudo chown -R hadoop:hadoop /opt/hadoop      # give the hadoop user ownership
ls /opt/hadoop
```
| Part | Why |
|---|---|
| `/opt` | Linux convention for add-on software (`/usr` = apt-managed, `/etc` = system config, `/home` = users). Like a "tools" schema. |
| `tar -xzf` | x = extract, z = gzip, f = file |
| `mv … hadoop` | Stable path `/opt/hadoop`; upgrades only change the folder (like a view with a stable name) |
| `rm` the tarball | Saves ~700 MB |
| `chown` | The `hadoop` user must own the folder to write logs/data |
| `archive.apache.org` | Permanent URL (the `dlcdn` mirror drops old versions) |

Folders: `bin/` commands you type · `sbin/` start/stop scripts · `etc/hadoop/` config · `share/` the jars.

### Step 3: Environment variables in ~/.bashrc
```bash
cat >> ~/.bashrc << 'EOF'
export JAVA_HOME=/usr/lib/jvm/java-11-openjdk-amd64
export HADOOP_HOME=/opt/hadoop
export HADOOP_CONF_DIR=$HADOOP_HOME/etc/hadoop
export PATH=$PATH:$JAVA_HOME/bin:$HADOOP_HOME/bin:$HADOOP_HOME/sbin
EOF
source ~/.bashrc
echo $JAVA_HOME
hadoop version          # NOT "hadoop --version" (Hadoop uses subcommands)
```
- `>>` **appends**. A single `>` would **wipe** `.bashrc`. Be careful.
- `source` loads the file into the current terminal.
- For **all users** instead: put the same lines in `/etc/profile.d/hadoop.sh`.
- **Docker difference:** use `ENV` lines in the Dockerfile instead (see the Dockerfile).

---

## Phase 2: Configure

All files in `$HADOOP_CONF_DIR`. See [04-configuration-reference](04-configuration-reference.md) for every option.

### Step 4: hadoop-env.sh (environment for the services)
```bash
cat >> $HADOOP_CONF_DIR/hadoop-env.sh << 'EOF'
export JAVA_HOME=/usr/lib/jvm/java-11-openjdk-amd64
export HADOOP_HEAPSIZE_MAX=1g
export HADOOP_LOG_DIR=${HADOOP_HOME}/logs
EOF
tail -n 5 $HADOOP_CONF_DIR/hadoop-env.sh
```
- `JAVA_HOME` here because services started by scripts don't read `.bashrc` (see concepts §6).
- **Only if you run as root** (not recommended on servers), also add:
  ```bash
  export HDFS_NAMENODE_USER=root HDFS_DATANODE_USER=root HDFS_SECONDARYNAMENODE_USER=root
  export YARN_RESOURCEMANAGER_USER=root YARN_NODEMANAGER_USER=root
  ```
  and make sure `sudo` is installed (Hadoop 3.4 launches services with `sudo -u <user>` when root).

### Step 5: core-site.xml (where HDFS is)
```bash
mkdir -p /opt/hadoop/data/tmp
cat > $HADOOP_CONF_DIR/core-site.xml << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<configuration>
  <property><name>fs.defaultFS</name><value>hdfs://localhost:9000</value></property>
  <property><name>hadoop.tmp.dir</name><value>/opt/hadoop/data/tmp</value></property>
  <property><name>fs.trash.interval</name><value>1440</value></property>
</configuration>
EOF
hdfs getconf -confKey fs.defaultFS
```
- Single-node: `localhost` is fine (NameNode is on this machine).
- `>` here on purpose: the shipped file is an empty template.

### Step 6: hdfs-site.xml (how HDFS stores data)
```bash
mkdir -p /opt/hadoop/data/namenode /opt/hadoop/data/datanode
cat > $HADOOP_CONF_DIR/hdfs-site.xml << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<configuration>
  <property><name>dfs.replication</name><value>1</value></property>
  <property><name>dfs.namenode.name.dir</name><value>file:///opt/hadoop/data/namenode</value></property>
  <property><name>dfs.datanode.data.dir</name><value>file:///opt/hadoop/data/datanode</value></property>
</configuration>
EOF
```
- **Replication 1** (only one DataNode). Default 3 would leave every block "under-replicated".

### Step 7 (optional): yarn-site.xml
```bash
cat > $HADOOP_CONF_DIR/yarn-site.xml << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<configuration>
  <property><name>yarn.resourcemanager.hostname</name><value>localhost</value></property>
  <property><name>yarn.nodemanager.resource.memory-mb</name><value>2048</value></property>
  <property><name>yarn.nodemanager.vmem-check-enabled</name><value>false</value></property>
</configuration>
EOF
hadoop conftest          # validates every XML file → "OK"
```
`workers` stays as the default `localhost`.

---

## Phase 3: Passwordless SSH to localhost

`start-dfs.sh` starts services **over SSH**, even on one machine.
```bash
sudo apt-get install -y openssh-server
ssh-keygen -t rsa -P '' -f ~/.ssh/id_rsa
cat ~/.ssh/id_rsa.pub >> ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys
ssh localhost exit        # first time: type "yes"; after that, no password
```
- `-P ''` = no passphrase (scripts can't type one).
- **If skipped:** `start-dfs.sh` fails with "Permission denied" or waits for a password.
- **Alternative without SSH:** start each service directly: `hdfs --daemon start namenode`, `hdfs --daemon start datanode`, `yarn --daemon start resourcemanager`, `yarn --daemon start nodemanager`.

---

## Phase 4: Start and verify

```bash
hdfs namenode -format     # ONCE ONLY, on a new cluster
start-dfs.sh
start-yarn.sh             # if you configured YARN
jps                       # NameNode, DataNode, SecondaryNameNode (+ ResourceManager, NodeManager)
hdfs dfsadmin -report | grep "Live datanodes"    # Live datanodes (1)
```
Web UIs: `http://<server>:9870` (HDFS), `http://<server>:8088` (YARN). On a remote server, reach them with an SSH tunnel: `ssh -L 9870:localhost:9870 user@server`.

### Smoke test
```bash
hdfs dfs -mkdir -p /data/raw
echo "id,amount" > /tmp/t.csv
hdfs dfs -put /tmp/t.csv /data/raw/
hdfs dfs -ls /data/raw
hdfs dfs -cat /data/raw/t.csv
hdfs fsck /data/raw/t.csv -files -blocks -locations   # where the block lives
```

### Stop
```bash
stop-yarn.sh
stop-dfs.sh
```

> Services do **not** start automatically after a reboot. Run the start scripts again (production uses systemd services or a cluster manager for this).

---

Next: [02-multi-node-linux](02-multi-node-linux.md)
