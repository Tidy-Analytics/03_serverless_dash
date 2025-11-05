#!/usr/bin/env bash

# Lean Provisioner - Now delegates to Container App provisioner
# This maintains backward compatibility while switching to containerized deployment

echo "=== Lean Provisioner - Container App Deployment ==="
echo "Delegating to container-provisioner.sh for modern containerized deployment"

# Run the container provisioner
./scripts/container-provisioner.sh "$1"
