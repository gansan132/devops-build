#!/bin/bash

set -euo pipefail

APP_NAME="devops-build"
IMAGE_TAG="${1:-latest}"

echo "=================================="
echo " Building Docker Image"
echo "=================================="

docker build \
  -t "${APP_NAME}:${IMAGE_TAG}" \
  -t "${APP_NAME}:latest" \
  .

echo ""
echo "Docker image built successfully."
echo "Image: ${APP_NAME}:${IMAGE_TAG}"
echo "=================================="
