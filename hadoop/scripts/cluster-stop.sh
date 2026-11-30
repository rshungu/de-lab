#!/usr/bin/env bash
# Stop YARN, HDFS and the containers. HDFS data is KEPT (volumes are not deleted).
set -euo pipefail
cd "$(dirname "$0")/.."

echo "==> Stopping YARN and HDFS (inside master)"
docker exec master bash -c 'stop-yarn.sh; stop-dfs.sh' || echo "(services were not running)"

echo "==> Stopping containers (data kept in volumes)"
docker compose stop

echo "Done. Start again with: bash scripts/cluster-up.sh"
echo "Delete EVERYTHING incl. HDFS data (careful!): docker compose down -v"
