#!/bin/bash
set -eo pipefail

source /usr/local/share/rubot/ros-env.sh

case "${1:-}" in
    build-admin)
        cd /var/lib/rubot/workspace
        exec colcon build --base-paths /opt/rubot/repo/src --packages-up-to my_robot_bringup
        ;;
    admin)
        if [[ "${RUBOT_MODE:-hardware}" == test ]]; then
            exec ros2 run demo_nodes_cpp talker
        fi
        setup=/var/lib/rubot/workspace/install/local_setup.bash
        if [[ ! -r "$setup" ]]; then
            echo "Cal compilar el workspace de l'admin amb build-admin abans del bringup." >&2
            exit 1
        fi
        source "$setup"
        case "${RUBOT_CAMERA:-usb}" in
            usb) launch_file=my_robot_bringup_robust_hw.launch.py ;;
            dabai) launch_file=my_robot_bringup_hw_dabai.launch.py ;;
            gemini) launch_file=my_robot_bringup_hw_orbbec.launch.py ;;
            *)
                echo "RUBOT_CAMERA ha de ser usb, dabai o gemini." >&2
                exit 1
                ;;
        esac
        exec ros2 launch my_robot_bringup "$launch_file"
        ;;
    student)
        hash_file=/run/secrets/student-password.hash
        if ! IFS= read -r password_hash < "$hash_file" || [[ "$password_hash" != '$6$'* ]]; then
            echo "Cal un hash SHA-512 generat amb openssl passwd -6 al fitxer de contrasenya." >&2
            exit 1
        fi
        printf 'student:%s\n' "$password_hash" | chpasswd -e
        unset password_hash
        exec /usr/sbin/sshd -D -e -f /usr/local/share/rubot/sshd_config \
            -o "ListenAddress=${RUBOT_LAN_IP:?Cal indicar la IP LAN del rUBot}" \
            -o "SetEnv=ROS_DOMAIN_ID=$ROS_DOMAIN_ID RMW_IMPLEMENTATION=$RMW_IMPLEMENTATION ROS_LOCALHOST_ONLY=$ROS_LOCALHOST_ONLY"
        ;;
    *)
        exec "$@"
        ;;
esac
