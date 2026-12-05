# de-lab / ansible

Ansible playbooks that build the de-lab Hadoop cluster on Google Cloud.
Ansible runs on **dl-bastion** (the only server with a public door) and reaches the
other servers over the **private network** by their internal names.

```
You (laptop / Codespace)
   │  ssh to the bastion's external IP
   ▼
dl-bastion  ← Ansible lives here (this folder is cloned to ~/de-lab/ansible)
   │  private network, internal names
   ├──► dl-master   10.132.0.2   NameNode, ResourceManager
   ├──► dl-worker1  10.132.0.5   DataNode, NodeManager
   └──► dl-worker2  10.132.0.6   DataNode, NodeManager
```

## Files

| File | Job |
|---|---|
| `ansible.cfg` | Project settings: which inventory, which remote user |
| `inventory.ini` | **WHO**: the servers, grouped by role (`master`, `workers`, `hadoop` = all) |
| `01-base.yml` | **Base** for all Hadoop nodes: update Ubuntu, Java 11, `/etc/hosts` |
| `02-hadoop.yml` | **Install Hadoop 3.4.3** on the workers: download, extract, `/opt/hadoop` link, folders, `.bashrc`, `hadoop-env.sh`, config files |
| `03-master-sync.yml` | **Sync the master**: NameNode folder, `hadoop-env.sh` block, config files (with backup) |
| `files/` | **Single source of truth** for Hadoop config: `core-site.xml`, `hdfs-site.xml`, `yarn-site.xml`, `workers` |

## How to run (on dl-bastion)

```bash
cd ~/de-lab/ansible
ansible hadoop -m ping              # can Ansible reach every server?
ansible-playbook 01-base.yml        # all Hadoop nodes
ansible-playbook 02-hadoop.yml      # workers
ansible-playbook 03-master-sync.yml # master
```

Useful extras:

```bash
ansible-playbook 02-hadoop.yml --check --diff   # dry run: show changes, change nothing
ansible-playbook 02-hadoop.yml --limit dl-worker1   # one server only
ansible workers -a "/opt/hadoop/bin/hadoop version" # run a command on a group
```

## Rules

- **Change config only in `files/`**, then rerun the playbooks. Never edit configs on a server by hand (drift).
- Playbooks are **idempotent**: a second run should show `changed=0`.
- **No secrets in Git.** SSH private keys stay in `~/.ssh` on each machine.
- Every server must run **Ubuntu 22.04 LTS**. Check with `ansible hadoop -a "lsb_release -ds"`.

## Prerequisites (one time, on the bastion)

```bash
sudo apt update
sudo apt install -y software-properties-common git
sudo add-apt-repository --yes --update ppa:ansible/ansible
sudo apt install -y ansible
ssh-keygen -t ed25519 -C rehema -N "" -f ~/.ssh/id_ed25519
# add ~/.ssh/id_ed25519.pub to Google Cloud: Compute Engine → Settings → Metadata → SSH Keys
```

Full step-by-step notes with outputs: `hadoop/docs/Hadoop_Setup_Print.docx`.
