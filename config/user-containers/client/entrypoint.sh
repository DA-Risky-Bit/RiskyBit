#!/bin/bash
echo "player:${PLAYER_PW:-changeme}" | chpasswd
ssh-keygen -A
exec /usr/sbin/sshd -D -e
