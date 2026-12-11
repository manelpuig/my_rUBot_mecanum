FROM ros:humble-ros-base

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN apt-get update && apt-get install -y --no-install-recommends \
    bash-completion build-essential cmake git openssh-server pkg-config python3-colcon-common-extensions \
    python3-rosdep python3-serial libusb-1.0-0-dev libeigen3-dev \
    libdw-dev libgl1 libssl-dev libgflags-dev libgoogle-glog-dev nlohmann-json3-dev \
    ros-humble-backward-ros ros-humble-urdf ros-humble-xacro \
    ros-humble-image-transport-plugins ros-humble-joint-state-publisher \
    ros-humble-robot-state-publisher ros-humble-rmw-cyclonedds-cpp ros-humble-v4l2-camera ros-humble-demo-nodes-cpp \
    && rm -rf /var/lib/apt/lists/* /etc/ssh/ssh_host_* \
    && useradd --create-home --shell /bin/bash student \
    && mkdir -p /run/sshd

ARG ORBBEC_REVISION=main
WORKDIR /opt/orbbec_ws
RUN git init src/OrbbecSDK_ROS2 \
    && git -C src/OrbbecSDK_ROS2 fetch --depth 1 https://github.com/orbbec/OrbbecSDK_ROS2.git "${ORBBEC_REVISION}" \
    && git -C src/OrbbecSDK_ROS2 checkout --detach FETCH_HEAD \
    && test -f src/OrbbecSDK_ROS2/orbbec_camera/launch/dabai.launch.py

RUN source /opt/ros/humble/setup.bash \
    && rosdep update --rosdistro humble \
    && apt-get update \
    && rosdep install --from-paths src --ignore-src --skip-keys rviz2 -y \
    && rm -rf /var/lib/apt/lists/* \
    && MAKEFLAGS=-j2 colcon build --executor sequential --cmake-args -DCMAKE_BUILD_TYPE=Release

COPY ros-env.sh entrypoint.sh sshd_config /usr/local/share/rubot/
RUN printf '\nsource /usr/local/share/rubot/ros-env.sh\n' >> /home/student/.bashrc

WORKDIR /
ENTRYPOINT ["/bin/bash", "/usr/local/share/rubot/entrypoint.sh"]
