# Load ROS and the compiled admin workspace in interactive admin shells.
source /usr/local/share/rubot/ros-env.sh
if [[ -r /var/lib/rubot/workspace/install/local_setup.bash ]]; then
    source /var/lib/rubot/workspace/install/local_setup.bash
else
    echo 'Admin workspace not built. Run build-admin from the Pi.' >&2
fi
