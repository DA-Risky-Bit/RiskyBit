FROM debian:bookworm-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
      openssh-server sudo procps python3 \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /run/sshd /opt/service

# placeholder service: replace with the real one later
RUN echo "it works" > /opt/service/index.html

# account on the server (the credentials you hand the player, or hide somewhere on the client)
RUN useradd -m -s /bin/bash svcuser
RUN printf 'PermitRootLogin prohibit-password\nMatch User root\n    AuthorizedKeysFile /etc/ssh/admin_authorized_keys\n    PasswordAuthentication no\n' \
    > /etc/ssh/sshd_config.d/admin.conf

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh
CMD ["/entrypoint.sh"]
