FROM netbirdio/netbird-server:0.85.2@sha256:b23f76820c34ca604f2c940096dacae626b0a5237d02ede671eac1789a6ab736 AS server
FROM netbirdio/dashboard:v2.102.1@sha256:23d194ab330009269f4448fe910e9984fbb7c1f3d4d868abd882a55f4bb9761a AS dashboard
FROM netbirdio/reverse-proxy:0.85.2@sha256:18c335ee67f6bb986efaf0f5d7a11352e58ea01c2af76e5b44ef6936d7a9a8a1 AS proxy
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

# Copy the multi-architecture combined server image published for NetBird v0.85.2.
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
