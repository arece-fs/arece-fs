# arece-fs

Install helpers for the ARECE Formula Student ROS 2 stack.

## Ubuntu 24.04 + ROS 2 Jazzy

```bash
chmod +x install_ros_jazzy.sh setup_ros2_jazzy*.sh
sudo ./install_ros_jazzy.sh
```

### PC (dev laptop — launch stack / bags / Foxglove)

No Velodyne, no ZED X GMSL daemons.

```bash
./setup_ros2_jazzy_pc.sh
# or simply:
./setup_ros2_jazzy.sh
```

Then:

```bash
source /opt/ros/jazzy/setup.bash
source ~/ros2_ws/install/setup.bash
ros2 launch arece_compet_python compet.launch.py
```

### Jetson / car

Velodyne + ZED X One. Requires ZED SDK 5.x already installed. Media server is disabled (SDK 5.5 virtual stereo).

```bash
./setup_ros2_jazzy_jetson.sh
```

### Shared Jazzy notes

- Build **without** `--symlink-install` (Python 3.12 entry points).
- Pins: `numpy==1.26.4`, `opencv-python==4.10.0.84`, `pandas==2.2.3` (ROS `cv_bridge` safe).
- No CuPy by default (forces NumPy 2 and breaks `cv_bridge`).

## Ubuntu 22.04 + ROS 2 Humble

```bash
chmod +x install_ros_humble.sh setup_ros2_humble.sh
sudo ./install_ros_humble.sh
./setup_ros2_humble.sh
```

## Ubuntu 20.04 + ROS 2 Galactic (legacy)

```bash
chmod +x install_ros_galactic.sh setup_ros2_galactic.sh
sudo ./install_ros_galactic.sh
./setup_ros2_galactic.sh
```
