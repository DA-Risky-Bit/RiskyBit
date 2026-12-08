#!/bin/bash
echo "svcuser:${SVC_PW:-changeme}" | chpasswd
ssh-keygen -A

if [ -n "${SVC_PUBKEY_B64:-}" ]; then
  install -d -m 700 -o svcuser -g svcuser /home/svcuser/.ssh
  echo "$SVC_PUBKEY_B64" | base64 -d > /home/svcuser/.ssh/authorized_keys
  chown svcuser:svcuser /home/svcuser/.ssh/authorized_keys
  chmod 600 /home/svcuser/.ssh/authorized_keys
fi

unset SVC_PW SVC_PUBKEY_B64
cd /opt/service && python3 -m http.server 8080 &
exec /usr/sbin/sshd -D -e
