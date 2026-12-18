#!/bin/bash
# ARECE stack — PC install (Ubuntu 24.04 + ROS 2 Jazzy)
# No car hardware (no Velodyne, no ZED X / GMSL daemons).
# Goal: clone, build, and run the stack (bags / Foxglove / offline perception).
#
# Prerequisites: sudo ./install_ros_jazzy.sh
# Usage: ./setup_ros2_jazzy_pc.sh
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

echo "=== [PC] Base tools ==="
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

echo "=== [PC] Optional ZED ROS2 wrapper (only if ZED SDK is installed) ==="
# Desktop USB ZED / streaming from Jetson — skip entirely if no SDK
if [[ -d /usr/local/zed ]]; then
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
else
  echo "No /usr/local/zed — skipping zed_ws (bag / offline mode is fine)."
fi

echo "=== [PC] Clone ARECE packages (no Velodyne / no car-only drivers) ==="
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

echo "=== [PC] ROS apt deps ==="
sudo apt-get install -y \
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

# zed_msgs only if wrapper / SDK path used
sudo apt-get install -y ros-jazzy-zed-msgs || true

cd "${HOME}/ros2_ws"
rosdep install --from-paths src --ignore-src -r -y --rosdistro jazzy || true

echo "=== [PC] Python pins (cv_bridge-safe) ==="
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

# PyTorch CPU/GPU for x86_64 PC (trajectory + stereo NN)
if ! python3 -c "import torch" 2>/dev/null; then
  echo "Installing PyTorch (default pip wheel for this platform)..."
  "${PIP_USER[@]}" torch torchvision --index-url https://download.pytorch.org/whl/cpu \
    || "${PIP_USER[@]}" torch torchvision
fi

echo "=== [PC] Optional docs helper ==="
mkdir -p "${HOME}/dev"
if [[ ! -f "${HOME}/dev/arece_doc.sh" ]]; then
  wget -q -O "${HOME}/dev/arece_doc.sh" \
    https://raw.githubusercontent.com/arece-fs/arece-fs/main/arece_doc.sh || true
  chmod +x "${HOME}/dev/arece_doc.sh" 2>/dev/null || true
fi
append_once 'alias arece_doc="~/dev/arece_doc.sh"' "$RC_FILE"

echo "=== [PC] Build ros2_ws (no --symlink-install) ==="
cd "${HOME}/ros2_ws"
rm -rf build install log
colcon build --cmake-args=-DCMAKE_BUILD_TYPE=Release --parallel-workers "$(nproc)"

append_once "source ${HOME}/ros2_ws/install/setup.bash" "${HOME}/.bashrc"
append_once "source ${HOME}/ros2_ws/install/setup.zsh" "${HOME}/.zshrc"

echo ""
echo "=== [PC] DONE ==="
echo "New terminal, then:"
echo "  source /opt/ros/jazzy/setup.bash"
echo "  source ~/ros2_ws/install/setup.bash"
echo "  ros2 launch arece_compet_python compet.launch.py"
echo "  # bag replay example:"
echo "  # ros2 launch arece_compet_python compet.launch.py bag:=/path/to/bag use_sim_time:=true"
echo ""
echo "Pinned: numpy==1.26.4 opencv-python==4.10.0.84 pandas==2.2.3"
echo "No Velodyne / no Jetson GMSL media server on this profile."
