#!/usr/bin/env bash

set -euo pipefail

## declare app name and directory
APP_NAME="masum-node-app"
DEPLOY_DIR="$HOME/apps/masum-node-app"
SOURCE_DIR="$PWD"

#if the source directory not has package.json exit
[ -f "$SOURCE_DIR/package.json" ] || { echo "Not in the app root"; exit 1; }

echo "==> Deploying $APP_NAME"
echo "    from: $SOURCE_DIR"
echo "    to  : $DEPLOY_DIR"

mkdir -p "$DEPLOY_DIR"
rsync -a --delete \
  --exclude '.git' --exclude 'node_modules' --exclude 'downloaded-test-results' \
  "$SOURCE_DIR"/ "$DEPLOY_DIR"/

cd "$DEPLOY_DIR"
echo "==> Installing production dependencies"
npm ci --omit=dev


echo "==> Restarting with PM2"
pm2 delete "$APP_NAME" || true
pm2 start "$DEPLOY_DIR/src/server.js" --name "$APP_NAME"
pm2 save

echo "==> Deployment complete"
pm2 list
