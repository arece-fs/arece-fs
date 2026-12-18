#!/bin/bash
# Default Jazzy setup = PC profile.
# For the car / Jetson Orin use: ./setup_ros2_jazzy_jetson.sh
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
echo "Launching PC install (./setup_ros2_jazzy_pc.sh)."
echo "Jetson / car hardware? Run instead: ${DIR}/setup_ros2_jazzy_jetson.sh"
exec "${DIR}/setup_ros2_jazzy_pc.sh" "$@"
