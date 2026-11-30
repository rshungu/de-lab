# =====================================================================
# de-lab Hadoop image: Ubuntu 22.04 + Java 11 + Hadoop 3.4.3 + SSH + our config
# Build (from this folder):  docker build -t de-lab/hadoop:3.4.3 .
# Explained line by line:   docs/03-docker-explained.md
# =====================================================================

# ---------- Base image ----------
FROM ubuntu:22.04

# Stop apt from asking questions during the build (no one can answer them)
ENV DEBIAN_FRONTEND=noninteractive

# ---------- Java 11 + tools + SSH + sudo ----------
# sudo: Hadoop 3.4 launches services with "sudo -u <user>" when started as root (troubleshooting Case 2)
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        openjdk-11-jdk-headless wget ca-certificates nano \
        openssh-server openssh-client sudo && \
    rm -rf /var/lib/apt/lists/*

# ---------- Environment (replaces .bashrc) ----------
# ARM machines (Apple M1/M2/M3): use java-11-openjdk-arm64
ENV HADOOP_VERSION=3.4.3
ENV JAVA_HOME=/usr/lib/jvm/java-11-openjdk-amd64
ENV HADOOP_HOME=/opt/hadoop
ENV HADOOP_CONF_DIR=/opt/hadoop/etc/hadoop
ENV PATH=$PATH:$JAVA_HOME/bin:$HADOOP_HOME/bin:$HADOOP_HOME/sbin

# ---------- Download + extract Hadoop ----------
# archive.apache.org keeps every version forever (dlcdn removes old ones)
RUN wget -q https://archive.apache.org/dist/hadoop/common/hadoop-${HADOOP_VERSION}/hadoop-${HADOOP_VERSION}.tar.gz && \
    tar -xzf hadoop-${HADOOP_VERSION}.tar.gz -C /opt && \
    mv /opt/hadoop-${HADOOP_VERSION} ${HADOOP_HOME} && \
    rm hadoop-${HADOOP_VERSION}.tar.gz

# ---------- Data + log folders ----------
RUN mkdir -p ${HADOOP_HOME}/data/namenode \
             ${HADOOP_HOME}/data/datanode \
             ${HADOOP_HOME}/data/tmp \
             ${HADOOP_HOME}/logs

# ---------- Passwordless SSH (LAB SHORTCUT: all containers share one key) ----------
# Never push this image to a public registry. Real servers: ssh-copy-id from master instead.
RUN mkdir -p /run/sshd /root/.ssh && \
    ssh-keygen -t rsa -P '' -f /root/.ssh/id_rsa && \
    cat /root/.ssh/id_rsa.pub >> /root/.ssh/authorized_keys && \
    printf 'Host *\n  StrictHostKeyChecking no\n  UserKnownHostsFile /dev/null\n  LogLevel ERROR\n' > /root/.ssh/config && \
    chmod 700 /root/.ssh && chmod 600 /root/.ssh/authorized_keys /root/.ssh/config

# ---------- Our configuration (conf/ in the repo = single source of truth) ----------
COPY conf/ ${HADOOP_CONF_DIR}/

WORKDIR ${HADOOP_HOME}

# ---------- Start SSH, then keep the container alive ----------
CMD ["/bin/bash", "-c", "service ssh start && tail -f /dev/null"]
