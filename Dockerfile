
FROM kalilinux/kali-rolling

ENV DEBIAN_FRONTEND=noninteractive

# Install dependencies + Fastfetch
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
       locales \
       openssh-server \
       wget \
       ca-certificates \
       curl \
       gnupg \
       fastfetch \
    && localedef -i en_US -c -f UTF-8 en_US.UTF-8 \
    && rm -rf /var/lib/apt/lists/*

# Install Node.js 24
RUN curl -fsSL https://deb.nodesource.com/setup_24.x | bash - \
    && apt-get install -y nodejs \
    && rm -rf /var/lib/apt/lists/*

# Install Cloudflared
RUN wget -q \
    https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64 \
    -O /usr/local/bin/cloudflared \
    && chmod +x /usr/local/bin/cloudflared

# Setup SSH
RUN mkdir -p /run/sshd \
    && ssh-keygen -A \
    && sed -i 's/^#*PermitRootLogin.*/PermitRootLogin yes/' /etc/ssh/sshd_config \
    && sed -i 's/^#*PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config \
    && /usr/sbin/sshd -t

# Setup startup script
RUN printf '%s\n' \
    '#!/bin/bash' \
    'set -Eeuo pipefail' \
    ': "${ROOT_PASSWORD:?Set ROOT_PASSWORD in Railway Variables}"' \
    ': "${CLOUDFLARE_TUNNEL_TOKEN:?Set CLOUDFLARE_TUNNEL_TOKEN in Railway Variables}"' \
    'echo "root:${ROOT_PASSWORD}" | chpasswd' \
    'mkdir -p /run/sshd' \
    'ssh-keygen -A' \
    'cloudflared_supervisor() {' \
    '  while true; do' \
    '    echo "[Cloudflared] Starting tunnel..."' \
    '    cloudflared tunnel --no-autoupdate run --token "$CLOUDFLARE_TUNNEL_TOKEN" || true' \
    '    echo "[Cloudflared] Tunnel stopped. Restarting in 5 seconds..."' \
    '    sleep 5' \
    '  done' \
    '}' \
    'cloudflared_supervisor &' \
    'echo "[SSH] Starting SSHD..."' \
    'exec /usr/sbin/sshd -D -e' \
    > /usr/local/bin/start-vps \
    && chmod +x /usr/local/bin/start-vps

EXPOSE 22

CMD ["/usr/local/bin/start-vps"]
