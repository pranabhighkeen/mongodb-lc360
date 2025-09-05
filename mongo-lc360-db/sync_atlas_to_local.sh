#!/bin/bash

# === CONFIGURATION ===
ATLAS_URI="mongodb+srv://fm:wzkYWDXUDCaP1tnh@fettle-cluster.e6gyq.mongodb.net"
BACKUP_DIR="/tmp/mongo_backup"
LOCAL_URI="mongodb://fm:wzkYWDXUDCaP1tnh@localhost:27017/?replicaSet=rs0"

# === STEP 1: Dump all data from Atlas ===
echo "📦 Dumping data from Atlas..."
mongodump --uri="$ATLAS_URI" --out="$BACKUP_DIR"

if [ $? -ne 0 ]; then
    echo "❌ Dump from Atlas failed. Please check your URI or IP access in Atlas."
    exit 1
fi

# === STEP 2: Restore into local MongoDB (excluding 'admin' DB) ===
echo "📥 Restoring to local EC2 MongoDB (excluding 'admin' database)..."
mongorestore --uri="$LOCAL_URI" --drop --nsExclude="admin.*" "$BACKUP_DIR"

if [ $? -ne 0 ]; then
    echo "❌ Restore failed. Please check your local MongoDB setup."
    exit 2
fi

# === DONE ===
echo "✅ Data successfully copied from Atlas to your local MongoDB (excluding 'admin')."
