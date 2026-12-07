FROM debian:bookworm-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
      openssh-server openssh-client sudo procps curl netcat-openbsd iputils-ping \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /run/sshd

RUN useradd -m -s /bin/bash player
RUN printf 'PermitRootLogin prohibit-password\nMatch User root\n    AuthorizedKeysFile /etc/ssh/admin_authorized_keys\n    PasswordAuthentication no\n' \
    > /etc/ssh/sshd_config.d/admin.conf

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh
CMD ["/entrypoint.sh"]
