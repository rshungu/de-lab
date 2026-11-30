# 08 · Environments compared: where can Hadoop run, and what changes?

The **Hadoop concepts and config files are the same everywhere.** What changes is *how machines are created, named, connected, and secured*.

---

## The options

| Environment | What it is | Good for | Cost |
|---|---|---|---|
| **Docker on one machine** (this repo; laptop or GitHub Codespaces) | Several containers on one host, each acting as a server | Learning, practising cluster behaviour, reproducible demos | Free (Codespaces: ~60 h/month on 2-core) |
| **One real Linux server** (single-node) | Everything on one VM/box | Dev box, interview tasks | Cheap / free tier |
| **Several real servers / VMs** (on-prem or cloud VMs: Oracle Cloud, DigitalOcean, AWS EC2…) | Real multi-node cluster | Production-like practice, real jobs | Per server; destroy cloud VMs when not used |
| **Kubernetes** | Hadoop services as pods | Companies standardised on K8s | Infra team |
| **Managed services** (AWS EMR, Google Dataproc, Azure HDInsight, Cloudera) | Provider builds/operates the cluster | Production without managing servers | Pay per use |

> Notes from building this lab: Oracle Cloud Always Free A1 capacity is often unavailable ("Out of capacity"); E2.1.Micro (1 GB RAM) is too small for Hadoop. DigitalOcean bills droplets by time up to a monthly cap, and only **destroying** a droplet stops billing. Codespaces (free, 8 GB RAM) worked best for learning.

---

## What changes, item by item

| Item | Docker lab (this repo) | Real servers / VMs | Why it differs |
|---|---|---|---|
| **Creating machines** | `docker compose up -d` from one image | Provision VMs/servers (by hand, Terraform, cloud console) | Containers are cheap copies; servers are real hosts |
| **Installing Java + Hadoop** | Once, in the **Dockerfile** | On **every** server (script/Ansible), or a golden VM image | Image = install once, copy everywhere |
| **Environment variables** | Dockerfile `ENV` | `~/.bashrc` of the hadoop user or `/etc/profile.d/hadoop.sh`, **plus** `hadoop-env.sh` | `.bashrc` only for interactive logins |
| **Name resolution** | Compose network DNS (`master`, `worker1`…) | `/etc/hosts` on all servers or company DNS | No built-in DNS between plain servers |
| **SSH keys** | One shared key baked into the image (lab shortcut) | Master's key copied to workers (`ssh-copy-id`); each server keeps its own | Shared baked keys are insecure |
| **Users** | `root` + `HDFS_*_USER=root` + `sudo` | Dedicated `hdfs` / `yarn` users | Least privilege |
| **Config distribution** | Baked into the image (`COPY conf/`) → identical by design | scp / Ansible / Cloudera Manager / Ambari | Must keep files identical |
| **Changing config** | Edit `conf/` → rebuild image → `docker compose up -d` → restart services | Edit → push to all nodes → restart services | Services read config only at start |
| **Data storage** | Docker **volumes** | Local data disks (one path per disk in `dfs.datanode.data.dir`) | Containers are disposable; volumes persist |
| **Ports / firewall** | Compose publishes 9870/8088; containers talk freely on the network | Open ports between cluster IPs; restrict UIs | Real networks have firewalls |
| **Starting after reboot** | `scripts/cluster-up.sh` | systemd services or cluster manager | Production must self-heal |
| **Security** | simple auth, permissions off | Kerberos, permissions on, TLS | Real data needs protection |
| **Scaling out** | Add `worker3` to compose + `workers` file, rebuild | New server: install, config, hosts, SSH, add to `workers`, start DataNode/NodeManager | Same idea, more manual work |
| **Losing a node** | `docker stop worker2` (try it!) | Hardware/VM failure | HDFS re-replicates; YARN reschedules |

---

## Moving from this lab to a job

1. **Read** [01-single-node-linux](01-single-node-linux.md) / [02-multi-node-linux](02-multi-node-linux.md): same steps, server style.
2. **Reuse** `hadoop/conf/`: change hostnames, replication, memory, paths, users ([04-configuration-reference](04-configuration-reference.md) → "What changes between environments").
3. **Drop** the lab shortcuts: shared SSH key, root, permissions off, simple auth.
4. **Size** with [07-sizing-guide](07-sizing-guide.md).
5. **Automate** with Ansible (the Dockerfile steps translate almost 1:1 into Ansible tasks).

### Dockerfile → server equivalents

| Dockerfile line | On a real server |
|---|---|
| `FROM ubuntu:22.04` | The server's OS |
| `RUN apt-get install …` | `sudo apt-get install …` |
| `ENV JAVA_HOME=…` | `~/.bashrc` / `/etc/profile.d/hadoop.sh` + `hadoop-env.sh` |
| `RUN wget … tar … mv` | Same commands |
| `RUN ssh-keygen …` | `ssh-keygen` on master + `ssh-copy-id` to workers |
| `COPY conf/` | scp / Ansible `copy` |
| `CMD service ssh start …` | sshd is already a system service |
| compose `hostname:` / network | `hostnamectl` + `/etc/hosts` / DNS |
| compose `volumes:` | Mounted data disks |
