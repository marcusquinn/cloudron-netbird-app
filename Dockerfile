FROM netbirdio/netbird-server:0.86.0@sha256:b79f759fa7043cd7e8397468299e68413a04b6f784096a290d35cc08e63bdb14 AS server
FROM netbirdio/dashboard:v2.103.1@sha256:ce099074c41c54e79bb60f46f34f711c588cabf42f8b56b3e10b5e8f38826319 AS dashboard
FROM netbirdio/reverse-proxy:0.86.0@sha256:6c4e82e79883db66459c1c9885bf535536befc95d779d0ebbec1b4e05e45e410 AS proxy
FROM cloudron/base:6.0.2@sha256:3b2c72e405f6e04abd52d22fc285e08710df9e6bdaef3c1850b0c27f00d5bc7b

LABEL org.opencontainers.image.source="https://github.com/marcusquinn/cloudron-netbird-app"

# The base image ships a packages.redis.io apt source whose signing key is not
# installed (NO_PUBKEY), which fails apt-get update. This app installs nothing
# from it, so drop the source; signature verification stays enabled.
# Install dependencies
RUN rm -f /etc/apt/sources.list.d/redis.list && apt-get update && apt-get install -y --no-install-recommends \
    nginx \
    supervisor \
    jq \
    gettext-base \
    ca-certificates \
    iproute2 \
    && rm -rf /var/lib/apt/lists/*

# Copy the multi-architecture combined server image published for NetBird v0.86.0.
RUN mkdir -p /app/code/bin
COPY --from=server /go/bin/netbird-server /app/code/bin/netbird-server
RUN chmod +x /app/code/bin/netbird-server

COPY --from=proxy /go/bin/netbird-proxy /app/code/bin/netbird-proxy
COPY scripts/start-proxy.sh /app/code/start-proxy.sh
COPY scripts/setup-sso-bootstrap.py /app/code/setup-sso-bootstrap.py
RUN chmod +x /app/code/bin/netbird-proxy /app/code/start-proxy.sh /app/code/setup-sso-bootstrap.py

# Copy the independently pinned dashboard release.
COPY --from=dashboard /usr/share/nginx/html/ /app/code/dashboard/

# Copy supervisord config
COPY supervisord.conf /app/code/supervisord.conf

# Copy start script
COPY start.sh /app/code/start.sh
RUN chmod +x /app/code/start.sh

# Expose dashboard/API HTTP plus the dedicated native TLS transport.
EXPOSE 8080 33074 8443

# STUN defaults to Cloudron's platform service. The optional embedded STUN
# server listens on the operator-selected UDP port, so no fixed port is exposed.

CMD ["/app/code/start.sh"]
