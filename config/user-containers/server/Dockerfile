FROM debian:bookworm-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
      openssh-server sudo procps python3 python3-setproctitle \
    && rm -rf /var/lib/apt/lists/* /etc/ssh/ssh_host_* \
    && mkdir -p /run/sshd /opt/service/content

RUN echo "it works" > /opt/service/content/index.html \
 && chmod 700 /opt/service

RUN useradd -m -s /bin/bash svcuser
RUN printf 'PermitRootLogin prohibit-password\nMatch User root\n    AuthorizedKeysFile /etc/ssh/admin_authorized_keys\n    PasswordAuthentication no\n' \
    > /etc/ssh/sshd_config.d/admin.conf

COPY service.py /opt/service/service.py
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh
CMD ["/entrypoint.sh"]
