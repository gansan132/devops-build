#!/bin/bash

set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

echo "=================================="
echo " Deploying React Application"
echo "=================================="

cd "$PROJECT_DIR"

docker compose up -d

echo ""
echo "Checking application response..."

for attempt in {1..10}; do
    if curl -fsS http://localhost/ > /dev/null; then
        echo "Application is responding successfully."
        break
    fi

    if [ "$attempt" -eq 10 ]; then
        echo "ERROR: Application health check failed."
        docker compose logs --tail=50
        exit 1
    fi

    sleep 3
done

echo ""
docker compose ps

echo "=================================="
echo " Deployment completed"
echo "=================================="
