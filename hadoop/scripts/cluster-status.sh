#!/usr/bin/env bash
# Show which Hadoop services run on which container, and HDFS/YARN health.
set -uo pipefail
cd "$(dirname "$0")/.."

echo "==> Containers"
docker compose ps

for h in master worker1 worker2; do
  echo "==> Java services on $h (jps)"
  docker exec "$h" jps | grep -v Jps || echo "   (none)"
done

echo "==> HDFS"
docker exec master hdfs dfsadmin -report 2>/dev/null | grep -E "Live datanodes|Dead datanodes|DFS Remaining" || echo "   HDFS not reachable"

echo "==> YARN"
docker exec master yarn node -list 2>/dev/null | grep -E "Total Nodes|RUNNING" || echo "   YARN not reachable"

echo "Expected: master = NameNode, SecondaryNameNode, ResourceManager | workers = DataNode, NodeManager | Live datanodes (2)"
