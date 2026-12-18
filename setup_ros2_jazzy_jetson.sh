#!/bin/bash
# ARECE stack — Jetson / car install (Ubuntu 24.04 + ROS 2 Jazzy)
# Includes Velodyne, ZED X One (GMSL), daemon setup without media server (SDK 5.5+).
#
# Prerequisites:
#   - sudo ./install_ros_jazzy.sh
#   - Stereolabs ZED SDK 5.x + ZED X drivers already installed
# Usage: ./setup_ros2_jazzy_jetson.sh
set -euo pipefail

if [[ "${EUID}" -eq 0 ]]; then
  echo "Do not run as root."
  exit 1
fi

PIP_USER=(pip3 install --user --break-system-packages)

append_once() {
  local line="$1" file="$2"
  touch "$file"
  grep -qxF "$line" "$file" 2>/dev/null || echo "$line" >> "$file"
}

RC_FILE="${HOME}/.bashrc"
ROS_SETUP="/opt/ros/jazzy/setup.bash"
if [[ -n "${ZSH_VERSION:-}" ]] || [[ "${SHELL:-}" == *zsh* ]]; then
  RC_FILE="${HOME}/.zshrc"
  ROS_SETUP="/opt/ros/jazzy/setup.zsh"
fi

echo "=== [Jetson] Base tools ==="
sudo apt-get update
sudo apt-get install -y \
  git curl wget build-essential \
  python3-pip python3-dev python3-numpy \
  python3-rosdep python3-colcon-common-extensions \
  python3-vcstool \
  libpcl-dev libyaml-cpp-dev libeigen3-dev

if [[ ! -f /etc/ros/rosdep/sources.list.d/20-default.list ]]; then
  sudo rosdep init || true
fi
rosdep update

append_once "source ${ROS_SETUP}" "$RC_FILE"
append_once 'export ARECE_MASTER=~/ros2_ws/src' "$RC_FILE"
export ARECE_MASTER="${HOME}/ros2_ws/src"
# shellcheck disable=SC1090
source "${ROS_SETUP}"

echo "=== [Jetson] ZED X daemon (no media server — SDK 5.5 virtual stereo) ==="
if [[ ! -d /usr/local/zed ]]; then
  echo "ERROR: /usr/local/zed missing. Install ZED SDK 5.x + ZED X drivers first."
  exit 1
fi
sudo systemctl enable zed_x_daemon 2>/dev/null || true
sudo systemctl restart zed_x_daemon 2>/dev/null || true
sudo systemctl stop zed_media_server_cli 2>/dev/null || true
sudo systemctl disable zed_media_server_cli 2>/dev/null || true

mkdir -p "${HOME}/zed_ws/src"
cd "${HOME}/zed_ws/src"
if [[ ! -d zed-ros2-wrapper ]]; then
  git clone --recursive https://github.com/stereolabs/zed-ros2-wrapper.git
fi
cd "${HOME}/zed_ws"
rm -rf build install log 2>/dev/null || true
rosdep install --from-paths src --ignore-src -r -y --rosdistro jazzy || true
colcon build --cmake-args=-DCMAKE_BUILD_TYPE=Release --parallel-workers "$(nproc)"
append_once "source ${HOME}/zed_ws/install/setup.bash" "${HOME}/.bashrc"
append_once "source ${HOME}/zed_ws/install/setup.zsh" "${HOME}/.zshrc"
# shellcheck disable=SC1090
source "${HOME}/zed_ws/install/setup.bash" 2>/dev/null || true

echo "=== [Jetson] Clone ARECE packages (+ Velodyne) ==="
mkdir -p "${ARECE_MASTER}"
cd "${ARECE_MASTER}"

clone_if_missing() {
  # usage: clone_if_missing [git clone args...] <url>
  local url="${*: -1}"
  local dir
  dir="$(basename "${url}" .git)"
  if [[ ! -d "${dir}" ]]; then
    git clone "$@"
  else
    echo "skip existing: ${dir}"
  fi
}

clone_if_missing https://github.com/arece-fs/arece_msgs.git
clone_if_missing https://github.com/arece-fs/eufs_msgs.git
clone_if_missing https://github.com/arece-fs/arece_compet_python.git
clone_if_missing https://github.com/arece-fs/arece_state_machine_python.git
clone_if_missing https://github.com/arece-fs/lap_detection.git
clone_if_missing https://github.com/arece-fs/arece_lidar_cpp.git
clone_if_missing --recursive https://github.com/arece-fs/FAST_LIO_ROS2.git
clone_if_missing https://github.com/arece-fs/arece_perception_cpp.git
clone_if_missing https://github.com/arece-fs/arece_stereo_python.git
clone_if_missing --recursive https://github.com/arece-fs/ros_can.git
clone_if_missing https://github.com/arece-fs/arece_gps.git
clone_if_missing https://github.com/arece-fs/arece_marker_debug_cpp.git
clone_if_missing https://github.com/arece-fs/arece_trajectory_torch.git
clone_if_missing --recursive https://github.com/arece-fs/fast_LIMO.git

if [[ ! -d velodyne ]]; then
  git clone -b ros2 https://github.com/ros-drivers/velodyne.git \
    || git clone https://github.com/ros-drivers/velodyne.git
fi

echo "=== [Jetson] ROS apt deps ==="
sudo apt-get install -y \
  ros-jazzy-zed-msgs \
  ros-jazzy-nmea-msgs \
  ros-jazzy-ackermann-msgs \
  ros-jazzy-joint-state-publisher \
  ros-jazzy-xacro \
  ros-jazzy-foxglove-bridge \
  ros-jazzy-robot-localization \
  ros-jazzy-pcl-ros \
  ros-jazzy-pcl-conversions \
  ros-jazzy-pcl-msgs \
  ros-jazzy-cv-bridge \
  ros-jazzy-vision-opencv \
  ros-jazzy-image-transport \
  ros-jazzy-tf-transformations \
  ros-jazzy-ros2-control \
  ros-jazzy-ros2-controllers \
  ros-jazzy-rosbag2 \
  ros-jazzy-rosbag2-storage-mcap \
  ros-jazzy-rmw-cyclonedds-cpp \
  ros-jazzy-diagnostic-updater \
  ros-jazzy-laser-geometry \
  ros-jazzy-angles \
  ros-jazzy-geographic-msgs \
  ros-jazzy-plotjuggler-ros || true

cd "${HOME}/ros2_ws"
rosdep install --from-paths src --ignore-src -r -y --rosdistro jazzy || true

echo "=== [Jetson] Python pins (cv_bridge-safe, no CuPy) ==="
# CuPy forces NumPy 2 and breaks ROS cv_bridge — stereo uses CPU Mat path on SDK 5.5
"${PIP_USER[@]}" -U pip setuptools wheel
"${PIP_USER[@]}" \
  'numpy==1.26.4' \
  'opencv-python==4.10.0.84' \
  'pandas==2.2.3' \
  'matplotlib>=3.8,<3.12' \
  'python-dateutil>=2.8,<3' \
  'scipy>=1.11,<1.14' \
  'ultralytics' \
  'pyyaml' \
  'nvtx'

echo "NOTE: Install Jetson PyTorch wheel matching your JetPack/CUDA separately if needed."

echo "=== [Jetson] Camera helper ~/ros2_ws/setup.zsh ==="
cat > "${HOME}/ros2_ws/setup.zsh" << 'EOF'
#!/bin/zsh
# SDK 5.5+: virtual stereo — do NOT start zed_media_server_cli
sudo chmod 777 /dev/ttyUSB0 2>/dev/null || true
sudo systemctl stop zed_media_server_cli 2>/dev/null || true
sudo systemctl disable zed_media_server_cli 2>/dev/null || true
print "zed_media_server_cli stopped/disabled"
sudo systemctl restart zed_x_daemon
print "starting zed_x_daemon"
sleep 5
sudo systemctl status zed_x_daemon --no-pager
sudo systemctl is-active zed_media_server_cli zed_x_daemon
EOF
chmod +x "${HOME}/ros2_ws/setup.zsh"
append_once 'alias zedlaunch="cd ~/ros2_ws && ./setup.zsh"' "$RC_FILE"

echo "=== [Jetson] Docs helper ==="
mkdir -p "${HOME}/dev"
if [[ ! -f "${HOME}/dev/arece_doc.sh" ]]; then
  wget -q -O "${HOME}/dev/arece_doc.sh" \
    https://raw.githubusercontent.com/arece-fs/arece-fs/main/arece_doc.sh || true
  chmod +x "${HOME}/dev/arece_doc.sh" 2>/dev/null || true
fi
append_once 'alias arece_doc="~/dev/arece_doc.sh"' "$RC_FILE"

echo "=== [Jetson] Build ros2_ws (no --symlink-install) ==="
cd "${HOME}/ros2_ws"
rm -rf build install log
colcon build --cmake-args=-DCMAKE_BUILD_TYPE=Release --parallel-workers "$(nproc)"

append_once "source ${HOME}/ros2_ws/install/setup.bash" "${HOME}/.bashrc"
append_once "source ${HOME}/ros2_ws/install/setup.zsh" "${HOME}/.zshrc"

echo ""
echo "=== [Jetson] DONE ==="
echo "  source /opt/ros/jazzy/setup.zsh"
echo "  source ~/ros2_ws/install/setup.zsh"
echo "  ./setup.zsh   # or: zedlaunch"
echo "  ros2 launch arece_compet_python compet.launch.py"
echo ""
echo "Pinned: numpy==1.26.4 opencv-python==4.10.0.84 pandas==2.2.3 (no CuPy)"
