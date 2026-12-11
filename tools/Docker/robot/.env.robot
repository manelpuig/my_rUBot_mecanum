# Edit for each Raspberry Pi before installation.

# Raspberry Pi LAN IPv4 address. The student SSH server listens on this
# address, port 2223. Set it to the Pi's actual address on the lab network.
RUBOT_LAN_IP=10.32.185.219

# ROS 2 domain shared by the admin, student, and any PC communicating with
# this robot. Use a different domain for each robot on the same network.
ROS_DOMAIN_ID=6

# Camera used in hardware mode: usb, dabai, or gemini.
# usb: USB camera; dabai: Orbbec DaBai; gemini: Orbbec Gemini.
# Ignored in test mode. Orbbec cameras may require host udev rules.
RUBOT_CAMERA=usb

# test: run a demo ROS 2 talker without the robot hardware.
# hardware: start the robot bringup using the selected camera.
RUBOT_MODE=test

# ARM64 Docker image used by both containers. Set a different image:tag to
# use another local build or a published image; build or pull it first.
RUBOT_IMAGE=manelpuig/ros2-humble-ub-rubot:orbbec-usbcam
