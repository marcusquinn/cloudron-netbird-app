FROM netbirdio/netbird-server:0.85.1@sha256:8d678300c3fce70c627a86e44b3878bfc1ed491be21cc2cfb397aaae231fb6d8 AS server
FROM netbirdio/dashboard:v2.101.0@sha256:4ffc76afda0c0d8cf4de9cea50a293b4760e139d59c43f8a8080920eea307bd1 AS dashboard
FROM netbirdio/reverse-proxy:0.85.1@sha256:c5682f83eab080e0cc6f3119569ad4cb6b97a395a2752c0c4e3da02f8d8a8317 AS proxy
FROM cloudron/base:6.0.1@sha256:7b1e729960c3ca312d26e886917ba89483241bba0219ff292858e10d9d5768ee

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

# Copy the multi-architecture combined server image published for NetBird v0.85.1.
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
