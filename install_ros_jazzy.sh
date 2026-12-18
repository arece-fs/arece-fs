#!/bin/bash
# Install ROS 2 Jazzy on Ubuntu 24.04 (Noble). Run with: sudo ./install_ros_jazzy.sh
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run as root: sudo $0"
  exit 1
fi

TARGET_USER="${SUDO_USER:-$USER}"
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"

apt-get update
apt-get install -y curl gnupg lsb-release software-properties-common apt-transport-https

curl -sSL https://raw.githubusercontent.com/ros/rosdistro/master/ros.key \
  -o /usr/share/keyrings/ros-archive-keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/ros-archive-keyring.gpg] http://packages.ros.org/ros2/ubuntu $(. /etc/os-release && echo "$UBUNTU_CODENAME") main" \
  > /etc/apt/sources.list.d/ros2.list

apt-get update
apt-get upgrade -y
apt-get install -y ros-jazzy-desktop

# Source ROS in both bash and zsh for the inviting user
for rc in "${TARGET_HOME}/.bashrc" "${TARGET_HOME}/.zshrc"; do
  if [[ -f "$rc" ]] || [[ "$rc" == *.bashrc ]]; then
    touch "$rc"
    if ! grep -q 'source /opt/ros/jazzy/setup' "$rc" 2>/dev/null; then
      echo 'source /opt/ros/jazzy/setup.bash' >> "$rc"
    fi
  fi
done
# zsh uses setup.zsh when available
if [[ -f "${TARGET_HOME}/.zshrc" ]]; then
  sed -i 's|source /opt/ros/jazzy/setup.bash|source /opt/ros/jazzy/setup.zsh|g' "${TARGET_HOME}/.zshrc" || true
  if ! grep -q 'source /opt/ros/jazzy/setup' "${TARGET_HOME}/.zshrc"; then
    echo 'source /opt/ros/jazzy/setup.zsh' >> "${TARGET_HOME}/.zshrc"
  fi
fi

echo "ROS 2 Jazzy installed. Open a new shell or: source /opt/ros/jazzy/setup.bash"
