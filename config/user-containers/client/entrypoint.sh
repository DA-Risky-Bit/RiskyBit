#!/bin/bash
echo "player:${PLAYER_PW:-changeme}" | chpasswd
ssh-keygen -A

if [ -n "${SVC_PRIVKEY_B64:-}" ]; then
  install -d -m 700 /root/.ssh
  echo "$SVC_PRIVKEY_B64" | base64 -d > /root/.ssh/id_ed25519
  chmod 600 /root/.ssh/id_ed25519
  cat > /root/.ssh/config <<'EOF'
Host server
    User svcuser
    IdentityFile /root/.ssh/id_ed25519
    StrictHostKeyChecking accept-new
EOF
  chmod 600 /root/.ssh/config
fi

unset SVC_PRIVKEY_B64 PLAYER_PW
exec /usr/sbin/sshd -D -e
