#!/usr/bin/env bash
# Start the whole lab cluster: containers + HDFS + YARN.
# Formats the NameNode ONLY on the very first run (when no catalog exists yet).
# Run from anywhere:  bash hadoop/scripts/cluster-up.sh
set -euo pipefail
cd "$(dirname "$0")/.."            # go to the hadoop/ folder (where docker-compose.yml is)

echo "==> Starting containers (master, worker1, worker2)"
docker compose up -d

echo "==> Waiting a few seconds for SSH to start in every container"
sleep 5

echo "==> Formatting HDFS if this is the first run, then starting HDFS and YARN"
docker exec master bash -c '
  if [ ! -d /opt/hadoop/data/namenode/current ]; then
    echo "First run: formatting the NameNode (creates the empty HDFS catalog + clusterID)"
    hdfs namenode -format -nonInteractive
  else
    echo "HDFS catalog already exists: NOT formatting (data is kept)"
  fi
  start-dfs.sh
  start-yarn.sh
'

echo "==> Waiting for DataNodes to register"
sleep 15
bash "$(dirname "$0")/cluster-status.sh"
