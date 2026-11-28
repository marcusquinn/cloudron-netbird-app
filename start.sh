#!/bin/bash
set -eu

echo "==> Starting NetBird for Cloudron"

# ============================================
# PHASE 0: Validate Required Environment Variables
# ============================================
# Cloudron injects these via addons (postgresql) and platform env.
# If addon injection fails, the app would start with broken/empty config
# silently. Fail fast with a clear error instead.

validate_env() {
    local required_vars=(
        "CLOUDRON_APP_DOMAIN"
        "CLOUDRON_POSTGRESQL_HOST"
        "CLOUDRON_POSTGRESQL_USERNAME"
        "CLOUDRON_POSTGRESQL_PASSWORD"
        "CLOUDRON_POSTGRESQL_DATABASE"
        "CLOUDRON_POSTGRESQL_PORT"
        "NETBIRD_PORT"
    )
    local errors=()
    local cert_file
    local var

    # Collect all missing required variables
    for var in "${required_vars[@]}"; do
        if [[ -z "${!var:-}" ]]; then
            errors+=("Required environment variable '${var}' is not set.")
        fi
    done

    # Validate CLOUDRON_POSTGRESQL_PORT if it is present (PR #23 review:
    # consolidate missing + invalid errors into a single report so the user
    # can fix all configuration issues in one step)
    if [[ -n "${CLOUDRON_POSTGRESQL_PORT:-}" ]]; then
        if ! [[ "${CLOUDRON_POSTGRESQL_PORT}" =~ ^[0-9]+$ ]] ||
            ((CLOUDRON_POSTGRESQL_PORT < 1 || CLOUDRON_POSTGRESQL_PORT > 65535)); then
            errors+=("CLOUDRON_POSTGRESQL_PORT must be an integer between 1 and 65535 (got: '${CLOUDRON_POSTGRESQL_PORT}').")
        fi
    fi

    if [[ -n "${NETBIRD_PORT:-}" ]]; then
        if ! [[ "${NETBIRD_PORT}" =~ ^[0-9]+$ ]] ||
            ((NETBIRD_PORT < 1 || NETBIRD_PORT > 65535)); then
            errors+=("NETBIRD_PORT must be an integer between 1 and 65535 (got: '${NETBIRD_PORT}').")
        fi
    fi

    case "${NETBIRD_TLS_ALLOW_CLASSIC:-false}" in
    true | false) ;;
    *) errors+=("NETBIRD_TLS_ALLOW_CLASSIC must be 'true' or 'false' (got: '${NETBIRD_TLS_ALLOW_CLASSIC}').") ;;
    esac

    case "${NETBIRD_CLIENT_ROSENPASS:-permissive}" in
    permissive | strict | off) ;;
    *) errors+=("NETBIRD_CLIENT_ROSENPASS must be 'permissive', 'strict' or 'off' (got: '${NETBIRD_CLIENT_ROSENPASS}').") ;;
    esac

    for cert_file in /etc/certs/tls_cert.pem /etc/certs/tls_key.pem; do
        if [[ ! -s "${cert_file}" ]]; then
            errors+=("Required TLS addon file '${cert_file}' is missing or empty.")
        fi
    done

    if [[ ${#errors[@]} -gt 0 ]]; then
        echo "ERROR: Environment validation failed with ${#errors[@]} error(s):" >&2
        printf " - %s\n" "${errors[@]}" >&2
        return 1
    fi

    echo "==> Environment validated (${#required_vars[@]} required variables present)"
    return 0
}

validate_env || exit 1

oidc_vars=(
    "CLOUDRON_OIDC_ISSUER"
    "CLOUDRON_OIDC_CLIENT_ID"
    "CLOUDRON_OIDC_CLIENT_SECRET"
)
oidc_vars_present=0
for var in "${oidc_vars[@]}"; do
    if [[ -n "${!var:-}" ]]; then
        oidc_vars_present=$((oidc_vars_present + 1))
    fi
done

SSO_SETUP_BOOTSTRAP=false
if [[ ${oidc_vars_present} -eq 0 ]]; then
    echo "==> Cloudron SSO is not enabled; embedded authentication remains available"
elif [[ ${oidc_vars_present} -eq ${#oidc_vars[@]} ]]; then
    # Startup never registers anything: it has no owner token and must never
    # create connectors, merge identities, or log secrets. Instead the owner's
    # own first POST /api/setup goes through setup-sso-bootstrap.py, which uses
    # a one-day setup token once and deletes it. After setup this is inert.
    SSO_SETUP_BOOTSTRAP=true
    export NB_SETUP_PAT_ENABLED=true
    echo "==> Cloudron SSO credentials are available; first owner setup adds Cloudron as a login option"
else
    echo "WARNING: Cloudron supplied an incomplete optional OIDC environment; embedded authentication remains available" >&2
fi
unset oidc_vars oidc_vars_present var

# Optional NetBird MCP server (docs/MCP-SERVER.md). netbird-server reads the
# NB_MCP_* variables from the app environment itself; report the state so an
# operator can confirm an opt-in took effect. NetBird parses the value with Go's
# strconv.ParseBool and leaves the server off for anything else.
case "${NB_MCP_ENABLED:-}" in
1 | t | T | true | TRUE | True)
    echo "==> MCP server: enabled at https://${CLOUDRON_APP_DOMAIN}/api/mcp${NB_MCP_TOOLS:+ (NB_MCP_TOOLS allowlist set)}"
    ;;
"" | 0 | f | F | false | FALSE | False)
    echo "==> MCP server: off (opt in with NB_MCP_ENABLED=true, see docs/MCP-SERVER.md)"
    ;;
*)
    echo "WARNING: NB_MCP_ENABLED is not a boolean; NetBird leaves the MCP server off" >&2
    ;;
esac

# ============================================
# PHASE 1: First-Run Detection
# ============================================
if [[ ! -f /app/data/.initialized ]]; then
    echo "==> First run detected — will initialize config and secrets"
else
    echo "==> Existing installation detected"
fi

# ============================================
# PHASE 2: Directory Structure
# ============================================
mkdir -p /app/data/config
mkdir -p /app/data/netbird
mkdir -p /run/dashboard
cp -a /app/code/dashboard/. /run/dashboard/
mkdir -p /run/nginx/client_body /run/nginx/proxy /run/nginx/fastcgi /run/nginx/scgi /run/nginx/uwsgi
mkdir -p /run/netbird

# ============================================
# PHASE 3: Generate or Preserve Secrets
# ============================================

# Generate a hex secret file if it doesn't already exist and is non-empty.
# Uses -s (exists AND non-empty) instead of -f (exists only) to handle the
# case where a previous failed run left an empty file (PR #18 review).
# On openssl failure, removes any partial/empty file to prevent the app
# from starting with a blank secret on the next attempt (PR #12 review).
generate_secret() {
    local file_path="$1"
    local key_length="$2"
    local key_name="$3"

    if [[ -s "${file_path}" ]]; then
        return 0
    fi

    if ! openssl rand -hex "${key_length}" >"${file_path}"; then
        echo "ERROR: Failed to generate ${key_name}" >&2
        rm -f "${file_path}"
        exit 1
    fi
    chmod 600 "${file_path}"
    return 0
}

generate_encryption_key() {
    local file_path="$1"

    if [[ -s "${file_path}" ]]; then
        return 0
    fi

    if ! openssl rand -base64 32 >"${file_path}"; then
        echo "ERROR: Failed to generate encryption key" >&2
        rm -f "${file_path}"
        return 1
    fi
    chmod 600 "${file_path}"
    return 0
}

generate_encryption_key "/app/data/config/.encryption_key" || exit 1
ENCRYPTION_KEY=$(cat /app/data/config/.encryption_key)

generate_secret "/app/data/config/.auth_secret" 32 "auth secret"
AUTH_SECRET=$(cat /app/data/config/.auth_secret)

# ============================================
# PHASE 4: Configuration Generation
# ============================================
echo "==> Generating NetBird configuration"

# envsubst reads the process environment, not unexported shell variables.
export NETBIRD_DOMAIN="${CLOUDRON_APP_DOMAIN}"
NETBIRD_NATIVE_PORT="${NETBIRD_PORT}"

# ============================================
# PHASE 4a: config.yaml (Combined Server)
# ============================================
# The combined netbird-server uses config.yaml (not management.json).
# This enables the embedded IdP (Dex) which provides /oauth2/* endpoints
# and the /setup page for first-run onboarding.

# Build store DSN for PostgreSQL
# Use sslmode=prefer (opportunistic TLS): encrypts the connection if the server
# supports it, falls back to unencrypted if not. Cloudron's PostgreSQL addon docs
# don't document SSL support or export a CA certificate path, so verify-full would
# break if no cert is available. prefer is the safe upgrade from disable — it will
# use encryption when possible without requiring a trusted CA cert on the client.
# See: https://docs.cloudron.io/packaging/addons/#postgresql
# shellcheck disable=SC2153 # CLOUDRON_POSTGRESQL_HOST is injected and validated above.
PG_DSN="host=${CLOUDRON_POSTGRESQL_HOST} user=${CLOUDRON_POSTGRESQL_USERNAME} password=${CLOUDRON_POSTGRESQL_PASSWORD} dbname=${CLOUDRON_POSTGRESQL_DATABASE} port=${CLOUDRON_POSTGRESQL_PORT} sslmode=prefer"

# STUN source selection. NetBird's embedded relay does not depend on STUN and
# stays enabled in every mode.
# 1. An operator-bound STUN_PORT keeps the embedded STUN server on that port.
# 2. Otherwise advertise Cloudron's platform STUN service (TURN addon). STUN
#    Binding requests need no TURN credentials, so CLOUDRON_TURN_SECRET is
#    never read. Setting server.stuns disables NetBird's local STUN listener.
# 3. Without either, NetBird keeps its unexposed default listener; NAT discovery
#    may fail and peers may fall back to the relay.
is_valid_port() {
    local value="$1"
    [[ "${value}" =~ ^[1-9][0-9]{0,4}$ ]] && ((value <= 65535)) && return 0
    return 1
}

select_stun_config() {
    if [[ -n "${STUN_PORT:-}" ]]; then
        if ! is_valid_port "${STUN_PORT}"; then
            echo "ERROR: STUN_PORT must be an integer between 1 and 65535 (got: '${STUN_PORT}')." >&2
            return 1
        fi
        STUN_CONFIG="  stunPorts:
    - ${STUN_PORT}"
        echo "==> STUN: embedded NetBird server on selected UDP port ${STUN_PORT}"
        return 0
    fi

    if [[ -n "${CLOUDRON_TURN_SERVER:-}" && -n "${CLOUDRON_TURN_PORT:-}" ]] &&
        ! { [[ "${CLOUDRON_TURN_SERVER}" =~ ^[A-Za-z0-9.-]+$ ]] && is_valid_port "${CLOUDRON_TURN_PORT}"; }; then
        echo "WARNING: Ignoring an invalid Cloudron TURN server or port." >&2
    elif [[ -n "${CLOUDRON_TURN_SERVER:-}" && -n "${CLOUDRON_TURN_PORT:-}" ]]; then
        STUN_CONFIG="  stuns:
    - uri: \"stun:${CLOUDRON_TURN_SERVER}:${CLOUDRON_TURN_PORT}\"
      proto: \"udp\""
        echo "==> STUN: Cloudron platform service stun:${CLOUDRON_TURN_SERVER}:${CLOUDRON_TURN_PORT}"
        return 0
    fi

    STUN_CONFIG=""
    echo "WARNING: Neither Cloudron TURN nor the optional STUN port is available; NAT discovery may fail and peers may fall back to the relay. Check the Cloudron TURN service or bind the STUN port." >&2
    return 0
}

select_stun_config || exit 1

# Only the in-container nginx frontends and bundled proxy connect to the
# combined server, always over loopback. Trust forwarded client addresses from
# those peers only, so other containers cannot forge X-Forwarded-For.
cat >/app/data/config/config.yaml <<CONFIG_EOF
server:
  listenAddress: ":80"
  exposedAddress: "https://${NETBIRD_DOMAIN}:${NETBIRD_NATIVE_PORT}"
${STUN_CONFIG}
  metricsPort: 9090
  healthcheckAddress: ":9000"
  logLevel: "info"
  logFile: "console"

  authSecret: "${AUTH_SECRET}"
  dataDir: "/app/data/netbird"

  auth:
    issuer: "https://${NETBIRD_DOMAIN}/oauth2"
    signKeyRefreshEnabled: true
    dashboardRedirectURIs:
      - "https://${NETBIRD_DOMAIN}/nb-auth"
      - "https://${NETBIRD_DOMAIN}/nb-silent-auth"
    cliRedirectURIs:
      - "http://localhost:53000/"

  store:
    engine: "postgres"
    dsn: "${PG_DSN}"
    encryptionKey: "${ENCRYPTION_KEY}"

  reverseProxy:
    trustedPeers:
      - "127.0.0.1/32"
      - "::1/128"
CONFIG_EOF

# Also export DSN as env var (the server checks both config.yaml and env)
export NETBIRD_STORE_ENGINE_POSTGRES_DSN="postgres://${CLOUDRON_POSTGRESQL_USERNAME}:${CLOUDRON_POSTGRESQL_PASSWORD}@${CLOUDRON_POSTGRESQL_HOST}:${CLOUDRON_POSTGRESQL_PORT}/${CLOUDRON_POSTGRESQL_DATABASE}?sslmode=prefer"

# ============================================
# PHASE 4b: Dashboard Runtime Configuration
# ============================================
# The exported dashboard embeds placeholders in config.json and generated
# assets. Mirror the pinned upstream dashboard init script: replace only the
# supported runtime variables in an ephemeral copy, leaving /app/code readonly.

export USE_AUTH0="false"
export AUTH_AUDIENCE="netbird-dashboard"
export AUTH_AUTHORITY="https://${NETBIRD_DOMAIN}/oauth2"
export AUTH_CLIENT_ID="netbird-dashboard"
export AUTH_CLIENT_SECRET=""
export AUTH_SUPPORTED_SCOPES="openid profile email groups"
export NETBIRD_MGMT_API_ENDPOINT="https://${NETBIRD_DOMAIN}"
export NETBIRD_MGMT_GRPC_API_ENDPOINT="https://${NETBIRD_DOMAIN}:${NETBIRD_NATIVE_PORT}"
export AUTH_REDIRECT_URI="/nb-auth"
export AUTH_SILENT_REDIRECT_URI="/nb-silent-auth"
export NETBIRD_TOKEN_SOURCE="accessToken"
export NETBIRD_DRAG_QUERY_PARAMS="false"
export NETBIRD_AUTH_SERVICE_URL=""
export NETBIRD_WASM_PATH=""
export NETBIRD_LICENSED="false"
export NETBIRD_CLOUD="false"
export NETBIRD_AGENT_NETWORK_ONLY="false"
export NETBIRD_AGENT_NETWORK_ENABLED="false"
# Analytics, marketing, assistant and banner settings are NetBird Cloud features.
# Substitute them empty: a placeholder left in the bundle is a non-empty string,
# so the dashboard would initialise Google Analytics, GTM and Hotjar with it,
# treat the assistant as configured and show "$NETBIRD_ANNOUNCEMENT" as a
# permanent banner.
export NETBIRD_HOTJAR_TRACK_ID=""
export NETBIRD_GOOGLE_ANALYTICS_ID=""
export NETBIRD_GOOGLE_TAG_MANAGER_ID=""
export NETBIRD_HUBSPOT_PORTAL_ID=""
export NETBIRD_HUBSPOT_SIGNUP_FORM_ID=""
export NETBIRD_HUBSPOT_ONBOARDING_FORM_ID=""
export NETBIRD_HUBSPOT_SURVEY_FORM_ID=""
export NETBIRD_MATOMO_URL=""
export NETBIRD_MATOMO_SITE_ID=""
export NETBIRD_ANALYTICS_EXCLUDED_EMAILS=""
export NETBIRD_ASSISTANT_API_ENDPOINT=""
export NETBIRD_ANNOUNCEMENT=""

# Keep these placeholders literal for the envsubst allowlist. The list must
# contain every variable in ENV_STR of the pinned dashboard image's
# docker/init_react_envs.sh; recheck it on every dashboard bump.
# shellcheck disable=SC2016
DASHBOARD_ENV_VARS='${USE_AUTH0} ${AUTH_AUDIENCE} ${AUTH_AUTHORITY} ${AUTH_CLIENT_ID} ${AUTH_CLIENT_SECRET} ${AUTH_SUPPORTED_SCOPES} ${NETBIRD_MGMT_API_ENDPOINT} ${NETBIRD_MGMT_GRPC_API_ENDPOINT} ${NETBIRD_HOTJAR_TRACK_ID} ${NETBIRD_GOOGLE_ANALYTICS_ID} ${NETBIRD_GOOGLE_TAG_MANAGER_ID} ${AUTH_REDIRECT_URI} ${AUTH_SILENT_REDIRECT_URI} ${NETBIRD_TOKEN_SOURCE} ${NETBIRD_DRAG_QUERY_PARAMS} ${NETBIRD_AUTH_SERVICE_URL} ${NETBIRD_WASM_PATH} ${NETBIRD_LICENSED} ${NETBIRD_CLOUD} ${NETBIRD_AGENT_NETWORK_ONLY} ${NETBIRD_AGENT_NETWORK_ENABLED} ${NETBIRD_HUBSPOT_PORTAL_ID} ${NETBIRD_HUBSPOT_SIGNUP_FORM_ID} ${NETBIRD_HUBSPOT_ONBOARDING_FORM_ID} ${NETBIRD_HUBSPOT_SURVEY_FORM_ID} ${NETBIRD_MATOMO_URL} ${NETBIRD_MATOMO_SITE_ID} ${NETBIRD_ANALYTICS_EXCLUDED_EMAILS} ${NETBIRD_ASSISTANT_API_ENDPOINT} ${NETBIRD_ANNOUNCEMENT}'
dashboard_files=()
while IFS= read -r -d '' dashboard_file; do
    dashboard_files+=("${dashboard_file}")
done < <(grep -RIlZ -- "AUTH_SUPPORTED_SCOPES" /run/dashboard)
if [[ ${#dashboard_files[@]} -eq 0 ]]; then
    echo "ERROR: Dashboard runtime configuration placeholders were not found" >&2
    exit 1
fi
for dashboard_file in "${dashboard_files[@]}"; do
    envsubst "${DASHBOARD_ENV_VARS}" <"${dashboard_file}" >"${dashboard_file}.tmp"
    mv "${dashboard_file}.tmp" "${dashboard_file}"
done
# A newer dashboard may add variables; report any the allowlist missed.
# shellcheck disable=SC2016 # Match literal placeholders.
leftover_placeholders="$(grep -RhoE -- '\$(USE_AUTH0|AUTH_[A-Z_]+|NETBIRD_[A-Z_]+)' "${dashboard_files[@]}" | sort -u | tr '\n' ' ' || true)"
if [[ -n "${leftover_placeholders}" ]]; then
    echo "WARNING: Dashboard placeholders left unsubstituted: ${leftover_placeholders}" >&2
fi

# PHASE 4c: Rosenpass in the dashboard's connect command
# ============================================
# Rosenpass is a device-local setting; NetBird has no server-side switch. The
# dashboard's copyable command is built by getNetBirdUpCommand() from the
# literal "netbird up" plus --management-url. Add the selected flags to that
# literal only. grpcApiOrigin must stay a bare URL: the dashboard also shows it
# as the server URL for mobile and desktop apps and in Docker/proxy commands.
case "${NETBIRD_CLIENT_ROSENPASS:-permissive}" in
permissive) client_rosenpass_flags=" --enable-rosenpass --rosenpass-permissive" ;;
strict) client_rosenpass_flags=" --enable-rosenpass" ;;
*) client_rosenpass_flags="" ;;
esac
if [[ -n "${client_rosenpass_flags}" ]]; then
    # Minified form: let e="netbird up";return r&&(e+=" --management-url "+r),e
    up_command_pattern='="netbird up";return ([A-Za-z_$][A-Za-z0-9_$]*)&&\('
    up_command_files=()
    while IFS= read -r -d '' dashboard_file; do
        up_command_files+=("${dashboard_file}")
    done < <(grep -RlZE --include='*.js' -- "${up_command_pattern}" /run/dashboard || true)
    for dashboard_file in "${up_command_files[@]}"; do
        sed -E -i "s/${up_command_pattern}/=\"netbird up${client_rosenpass_flags}\";return \\1\\&\\&(/" "${dashboard_file}"
    done
    if [[ ${#up_command_files[@]} -gt 0 ]]; then
        echo "==> Dashboard connect command: netbird up${client_rosenpass_flags}"
    else
        echo "WARNING: Could not add Rosenpass flags to the dashboard connect command; add them manually (docs/POST-QUANTUM.md)" >&2
    fi
else
    echo "==> Dashboard connect command: Rosenpass flags off (NETBIRD_CLIENT_ROSENPASS=off)"
fi

# PHASE 4d: nginx Configuration
# ============================================
# This nginx exposes two frontends for the server listening on port 80:
# - port 8080 receives dashboard/API HTTP from Cloudron's HTTPS proxy
# - port 33074 terminates TLS directly for native HTTP/2 gRPC and relay traffic
# The fixed container port must match tcpPorts.NETBIRD_PORT.containerPort.
#
# Key routing from upstream docs:
# - gRPC paths need grpc_pass (nginx handles h2c natively with grpc_pass)
# - WebSocket paths need proxy_pass with Upgrade headers
# - /api and /oauth2 are standard HTTP
# - Dashboard is the catch-all on the web listener. Browser navigation to the
#   native listener is redirected to the configured canonical HTTPS origin.

# Optional unattended-install protection: initialize via an app terminal before
# any internet caller can claim the first administrator account.
: >/run/nginx/setup-guard.conf
if [[ "${SSO_SETUP_BOOTSTRAP}" == true ]]; then
    # Exact match wins over the regex locations, so repeat the local-only guard.
    {
        echo 'location = /api/setup {'
        if [[ "${NETBIRD_SETUP_LOCAL_ONLY:-false}" == true ]]; then
            echo '    allow 127.0.0.1;'
            echo '    deny all;'
        fi
        echo '    proxy_pass http://127.0.0.1:8081;'
        echo '    proxy_read_timeout 90s;'
        echo '}'
    } >>/run/nginx/setup-guard.conf
fi
if [[ "${NETBIRD_SETUP_LOCAL_ONLY:-false}" == true ]]; then
    cat >>/run/nginx/setup-guard.conf <<'SETUP_GUARD'
location ~ ^/api/setup(/|$) {
    allow 127.0.0.1;
    deny all;
    proxy_pass http://netbird_server;
}
SETUP_GUARD
fi

# Docker publishes NETBIRD_PORT over IPv6 when the Cloudron network has IPv6,
# so the native listener must accept it too. Bind [::] only when the container
# has IPv6: nginx refuses to start on an unsupported address family.
# procfs reports size 0, so test for content (one line per IPv6 address).
: >/run/nginx/listen-ipv6.conf
if grep -qs . /proc/net/if_inet6; then
    echo 'listen [::]:33074 ssl http2;' >/run/nginx/listen-ipv6.conf
    echo "==> Native transport: IPv4 and IPv6"
else
    echo "==> Native transport: IPv4 only (container has no IPv6)"
fi

# Post-quantum key exchange on the native listener (docs/POST-QUANTUM.md).
# Default: TLS 1.3 with hybrid X25519MLKEM768 only, so recorded management,
# signal and relay traffic cannot be decrypted later with a quantum computer.
# NetBird clients 0.61.0+ (Go 1.24+) offer it by default. Classic groups are
# an explicit operator opt-in for older clients.
if [[ "${NETBIRD_TLS_ALLOW_CLASSIC:-false}" == true ]]; then
    export NETBIRD_TLS_PROTOCOLS="TLSv1.2 TLSv1.3"
    export NETBIRD_TLS_GROUPS="X25519MLKEM768:X25519:prime256v1:secp384r1"
    echo "==> Native transport TLS: classic key exchange allowed (NETBIRD_TLS_ALLOW_CLASSIC=true)"
else
    export NETBIRD_TLS_PROTOCOLS="TLSv1.3"
    export NETBIRD_TLS_GROUPS="X25519MLKEM768"
    echo "==> Native transport TLS: TLS 1.3 with post-quantum X25519MLKEM768 only"
fi

cat >/app/data/config/nginx.conf.template <<'NGINX_EOF'
worker_processes auto;
pid /run/nginx/nginx.pid;
error_log /run/nginx/error.log;

events {
    worker_connections 1024;
}

http {
    include /etc/nginx/mime.types;
    default_type application/octet-stream;
    access_log /run/nginx/access.log;

    client_body_temp_path /run/nginx/client_body;
    proxy_temp_path /run/nginx/proxy;
    fastcgi_temp_path /run/nginx/fastcgi;
    scgi_temp_path /run/nginx/scgi;
    uwsgi_temp_path /run/nginx/uwsgi;

    # Required for long-lived gRPC and WebSocket connections
    client_header_timeout 1d;
    client_body_timeout 1d;

    map $http_upgrade $connection_upgrade {
        default upgrade;
        '' close;
    }

    # The direct-TLS listener is only for native transport. Redirect browser
    # navigation without trusting the incoming Host header or affecting native
    # gRPC, relay, WebSocket, API, or OAuth locations declared below.
    map "$server_port:$request_method" $native_dashboard_redirect {
        default "";
        ~^33074:(GET|HEAD)$ "https://${NETBIRD_DOMAIN}";
    }

    upstream netbird_server {
        server 127.0.0.1:80;
    }

    server {
        listen 8080;
        listen 33074 ssl http2;
        include /run/nginx/listen-ipv6.conf;
        server_name _;

        ssl_certificate /etc/certs/tls_cert.pem;
        ssl_certificate_key /etc/certs/tls_key.pem;
        ssl_protocols ${NETBIRD_TLS_PROTOCOLS};
        ssl_ecdh_curve ${NETBIRD_TLS_GROUPS};

        # Security headers
        add_header X-Frame-Options "SAMEORIGIN" always;
        add_header X-Content-Type-Options "nosniff" always;
        add_header X-XSS-Protection "0" always;
        add_header Referrer-Policy "strict-origin-when-cross-origin" always;
        add_header Permissions-Policy "interest-cohort=()" always;

        # Common proxy headers
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto https;
        proxy_set_header X-Forwarded-Host $host;

        # ---- gRPC: Signal + Management ----
        # These need grpc_pass which handles h2c (HTTP/2 cleartext) natively
        location ~ ^/(signalexchange\.SignalExchange|management\.(ManagementService|ProxyService))/ {
            grpc_pass grpc://netbird_server;
            grpc_read_timeout 1d;
            grpc_send_timeout 1d;
            grpc_socket_keepalive on;
            grpc_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        }

        # ---- WebSocket: Relay + Signal WS + Management WS ----
        location ~ ^/(relay|ws-proxy/) {
            proxy_pass http://netbird_server;
            proxy_http_version 1.1;
            proxy_set_header Upgrade $http_upgrade;
            proxy_set_header Connection $connection_upgrade;
            proxy_set_header Host $host;
            proxy_read_timeout 1d;
        }

        include /run/nginx/setup-guard.conf;

        # ---- HTTP: API + OAuth2 (embedded IdP) ----
        location ~ ^/(api|oauth2)/ {
            proxy_pass http://netbird_server;
            proxy_set_header Host $host;
        }

        # ---- MCP OAuth discovery (docs/MCP-SERVER.md) ----
        # MCP clients fetch these root documents before the /api copies. The
        # dashboard fallback would answer 200 with HTML, which stops some
        # clients, so management answers them: JSON when NB_MCP_ENABLED is on,
        # 404 otherwise.
        location ~ ^/\.well-known/(oauth-protected-resource/api/mcp|oauth-authorization-server/api/mcp/auth|openid-configuration/api/mcp/auth)$ {
            proxy_pass http://netbird_server;
            proxy_set_header Host $host;
        }

        # ---- Dashboard (catch-all, lowest priority) ----
        location / {
            if ($native_dashboard_redirect != "") {
                return 308 $native_dashboard_redirect$request_uri;
            }
            root /run/dashboard;
            # Next.js exports page.html beside page/ metadata directories.
            rewrite ^(.+)/$ $1 last;
            try_files $uri.html $uri $uri/ /index.html;
        }
    }
}
NGINX_EOF
# shellcheck disable=SC2016 # Expand only this trusted configuration placeholder.
envsubst '${NETBIRD_DOMAIN} ${NETBIRD_TLS_PROTOCOLS} ${NETBIRD_TLS_GROUPS}' </app/data/config/nginx.conf.template >/app/data/config/nginx.conf
rm /app/data/config/nginx.conf.template

# ============================================
# PHASE 5: Permissions
# ============================================
chown -R cloudron:cloudron /app/data /run/dashboard /run/nginx /run/netbird

# Mark initialized
touch /app/data/.initialized

# ============================================
# PHASE 6: Process Launch (supervisord)
# ============================================
echo "==> Launching NetBird services"
# Supervisor needs root to open container log pipes and write its /run PID file.
# Both managed services drop to cloudron via their supervisord.conf user settings.
exec /usr/bin/supervisord --configuration /app/code/supervisord.conf --nodaemon
