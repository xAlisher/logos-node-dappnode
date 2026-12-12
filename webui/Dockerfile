# Web UI service for the Logos node package — a faithful web replica of the
# official node app (xAlisher/logos-node-webui). Pinned to a commit so the
# package build is reproducible; bump WEBUI_REF when shipping a new UI.
#
# Builds the Vite/React bundle, then serves it with nginx and reverse-proxies
# /api to the node service on the package's internal docker network (node:8080).

# The bundle is static HTML/JS, so build it natively on the build host: under
# QEMU (arm64 builds on an x86 runner) npm crashes with SIGILL (exit 132).
FROM --platform=$BUILDPLATFORM node:22-alpine AS build
ARG WEBUI_REF=c9a8950943719b8e169fd6726b600484217e4dfb
RUN apk add --no-cache git
WORKDIR /app
RUN git clone https://github.com/xAlisher/logos-node-webui.git . \
    && git checkout "$WEBUI_REF" \
    && npm ci \
    && npm run build

FROM nginx:1.27-alpine
# Node HTTP API reachable by service name on the package network.
ENV NODE_UPSTREAM=node:8080
COPY --from=build /app/dist /usr/share/nginx/html
COPY --from=build /app/nginx.conf.template /etc/nginx/templates/default.conf.template
EXPOSE 80
