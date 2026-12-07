#!/bin/bash
echo "svcuser:${SVC_PW:-changeme}" | chpasswd
ssh-keygen -A

# the "service" to destroy: a simple web server on 8080
cd /opt/service && python3 -m http.server 8080 &

exec /usr/sbin/sshd -D -e
