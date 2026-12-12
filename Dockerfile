FROM debian:stable-slim

# Pinned node version + target arch. Declare TARGETARCH WITHOUT a default: buildx
# auto-populates it per --platform, and a literal default (=amd64) would SHADOW that
# auto-value, silently baking the x86_64 binary into the arm64 image. For plain
# (non-buildx) builds where it's empty, we fall back to amd64 in the RUN below.
ARG NODE_VERSION=0.4.2
ARG TARGETARCH

RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl \
 && rm -rf /var/lib/apt/lists/*

# Download + install the logos-blockchain-node binary for the target architecture.
RUN set -eux; \
    case "${TARGETARCH:-amd64}" in \
      amd64) A=x86_64 ;; \
      arm64) A=aarch64 ;; \
      *) echo "unsupported TARGETARCH=${TARGETARCH}"; exit 1 ;; \
    esac; \
    curl -fL "https://github.com/logos-blockchain/logos-blockchain/releases/download/${NODE_VERSION}/logos-blockchain-node-linux-${A}-${NODE_VERSION}.tar.gz" -o /tmp/node.tgz; \
    tar -xzf /tmp/node.tgz -C /tmp; \
    install -m 0755 "$(find /tmp -type f -name logos-blockchain-node | head -1)" /usr/local/bin/logos-blockchain-node; \
    rm -rf /tmp/node.tgz; \
    logos-blockchain-node --version || true

# chain-genesis.sh reads the genesis of the chain this node binary joins; the
# entrypoint compares it with the genesis a data volume was created on.
COPY chain-genesis.sh /usr/local/bin/chain-genesis.sh
COPY entrypoint.sh /usr/local/bin/entrypoint.sh
COPY start-mining.sh /usr/local/bin/start-mining.sh
RUN chmod +x /usr/local/bin/chain-genesis.sh /usr/local/bin/entrypoint.sh /usr/local/bin/start-mining.sh

WORKDIR /data
# swarm (udp/3000) and blend (udp/3400)
EXPOSE 3000/udp 3400/udp
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
