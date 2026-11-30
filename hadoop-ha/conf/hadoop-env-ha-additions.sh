# =====================================================================
# hadoop-env.sh ADDITIONS for the HA lab.  Status: PLANNED (phase 3).
# Append these lines to the end of hadoop-env.sh (on top of the non-HA DE-LAB block).
# =====================================================================

# HA: when started as root, Hadoop 3 also needs a user for the two new HA services
# (same reason as HDFS_NAMENODE_USER: Hadoop refuses to run services as root otherwise).
# JournalNode = keeps the shared change log. ZKFC = ZooKeeper Failover Controller (watches its NameNode).
export HDFS_JOURNALNODE_USER=root
export HDFS_ZKFC_USER=root

# NOT NEEDED in HA: HDFS_SECONDARYNAMENODE_USER (there is no Secondary NameNode; harmless if left in).
