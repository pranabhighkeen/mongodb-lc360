#!/bin/bash

# === CONFIGURATION ===
MONGO_USER="fm"
MONGO_PASS="wzkYWDXUDCaP1tnh"
ROOT_USER="root"
ROOT_PASS="rootpass"
KEYFILE_NAME="mongo-keyfile"
PROJECT_DIR=~/mongo-replica
PUBLIC_IP=$(curl -s http://checkip.amazonaws.com)

echo "🌐 Public IP detected: $PUBLIC_IP"
echo "📁 Setting up MongoDB replica set in $PROJECT_DIR"

# === Clean previous setup ===
mkdir -p "$PROJECT_DIR" && cd "$PROJECT_DIR"
docker compose down -v || true
docker rm -f mongo1 mongo2 mongo3 2>/dev/null || true
docker volume rm mongo1_data mongo2_data mongo3_data 2>/dev/null || true

# === Generate keyFile ===
echo "🔐 Creating keyFile for internal auth..."
rm -f $KEYFILE_NAME
openssl rand -base64 756 > $KEYFILE_NAME
chmod 400 $KEYFILE_NAME
sudo chown 999:999 $KEYFILE_NAME  # UID 999 = mongodb user in container

# === Docker Compose file ===
cat > docker-compose.yml <<EOF
version: '3.8'

services:
  mongo1:
    image: mongo:7.0
    container_name: mongo1
    ports:
      - "27017:27017"
    environment:
      MONGO_INITDB_ROOT_USERNAME: ${ROOT_USER}
      MONGO_INITDB_ROOT_PASSWORD: ${ROOT_PASS}
    volumes:
      - mongo1_data:/data/db
      - ./mongo-keyfile:/etc/mongo-keyfile:ro
    command: mongod --replSet rs0 --auth --keyFile /etc/mongo-keyfile --bind_ip_all
    networks:
      mongo-cluster:
        aliases: [mongo1]

  mongo2:
    image: mongo:7.0
    container_name: mongo2
    ports:
      - "27018:27017"
    volumes:
      - mongo2_data:/data/db
      - ./mongo-keyfile:/etc/mongo-keyfile:ro
    command: mongod --replSet rs0 --auth --keyFile /etc/mongo-keyfile --bind_ip_all
    networks:
      mongo-cluster:
        aliases: [mongo2]

  mongo3:
    image: mongo:7.0
    container_name: mongo3
    ports:
      - "27019:27017"
    volumes:
      - mongo3_data:/data/db
      - ./mongo-keyfile:/etc/mongo-keyfile:ro
    command: mongod --replSet rs0 --auth --keyFile /etc/mongo-keyfile --bind_ip_all
    networks:
      mongo-cluster:
        aliases: [mongo3]

volumes:
  mongo1_data:
  mongo2_data:
  mongo3_data:

networks:
  mongo-cluster:
    driver: bridge
EOF

# === Start containers ===
echo "🚀 Starting MongoDB containers..."
docker compose up -d
sleep 15

# === Initialize replica set ===
echo "⚙️ Initializing replica set..."
docker exec -i mongo1 mongosh -u $ROOT_USER -p $ROOT_PASS --authenticationDatabase admin --eval "rs.initiate({
  _id: 'rs0',
  members: [
    { _id: 0, host: '${PUBLIC_IP}:27017' },
    { _id: 1, host: '${PUBLIC_IP}:27018' },
    { _id: 2, host: '${PUBLIC_IP}:27019' }
  ]
})"
sleep 10

# === Wait for mongo1 to become PRIMARY ===
echo "⏳ Waiting for mongo1 to become PRIMARY..."
until docker exec mongo1 mongosh -u $ROOT_USER -p $ROOT_PASS --authenticationDatabase admin --quiet --eval "db.hello().isWritablePrimary" | grep -q true; do
  sleep 2
done

# === Create fm user safely ===
echo "🔐 Creating '${MONGO_USER}' user in admin if not present..."
docker exec -i mongo1 mongosh -u $ROOT_USER -p $ROOT_PASS --authenticationDatabase admin <<EOF
use admin;
const existing = db.getUser("${MONGO_USER}");
if (!existing) {
  print("Creating user ${MONGO_USER}...");
  db.createUser({
    user: "${MONGO_USER}",
    pwd: "${MONGO_PASS}",
    roles: [ { role: "root", db: "admin" } ]
  });
  print("✅ User created");
} else {
  print("ℹ️ User '${MONGO_USER}' already exists.");
}
EOF

# === Test user connection ===
echo "🧪 Testing connection as ${MONGO_USER}..."
mongosh "mongodb://${MONGO_USER}:${MONGO_PASS}@localhost:27017/?authSource=admin&replicaSet=rs0" --eval "db.runCommand({ connectionStatus: 1 })"

# === Done ===
echo "✅ Replica set is ready and user '${MONGO_USER}' is configured."
echo "🌍 Connect externally with:"
echo "mongosh \"mongodb://${MONGO_USER}:${MONGO_PASS}@${PUBLIC_IP}:27017/?authSource=admin&replicaSet=rs0\""
