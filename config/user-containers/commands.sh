# admin public key (private key stays on the host)
ssh-keygen -t ed25519 -f ~/.ssh/ch_admin -C ch-admin
sudo install -d -m 755 /srv/ch
sudo install -m 644 ~/.ssh/ch_admin.pub /srv/ch/admin_authorized_keys

# build images
docker build -t myctf/client:1.0 ./client
docker build -t myctf/server:1.0 ./server




# Spawning
# #!/bin/bash
# usage: ./spawn.sh <user_id>
set -euo pipefail
N=$1
PROXY=proxy      # name of your proxy container

# per-player credentials and server keypair
T=$(mktemp -d)
ssh-keygen -q -t ed25519 -N "" -f "$T/k"
PUB=$(base64 -w0 < "$T/k.pub")
PRIV=$(base64 -w0 < "$T/k")
rm -rf "$T"
CPW=$(openssl rand -hex 6)
SPW=$(openssl rand -hex 6)

COMMON="--restart unless-stopped \
  --memory 256m --memory-swap 256m --cpus 0.5 --pids-limit 200 \
  --cap-drop NET_RAW --cap-drop MKNOD \
  --log-opt max-size=10m --log-opt max-file=2 \
  -v /srv/ch/admin_authorized_keys:/etc/ssh/admin_authorized_keys:ro \
  --network ch-net-$N"

docker network create ch-net-$N >/dev/null

# server: no published ports, reachable only inside ch-net-N
docker run -d --name ch-server-$N --hostname server --network-alias server $COMMON \
  -e SVC_PW=$SPW \
  -e SVC_PUBKEY_B64=$PUB \
  myctf/server:1.0

# client: no -p, your proxy reaches it by name
docker run -d --name ch-client-$N --hostname client --network-alias client $COMMON \
  -e PLAYER_PW=$CPW \
  -e SVC_PRIVKEY_B64=$PRIV \
  myctf/client:1.0

# let the proxy reach this player's client
docker network connect ch-net-$N $PROXY

# credentials for your DB insert
echo "client_pw=$CPW server_pw=$SPW server_key_b64=$PRIV"


# Cleanup
#!/bin/bash
# usage: ./cleanup.sh <user_id>
N=$1
docker network disconnect ch-net-$N proxy 2>/dev/null || true
docker rm -f ch-client-$N ch-server-$N
docker network rm ch-net-$N
