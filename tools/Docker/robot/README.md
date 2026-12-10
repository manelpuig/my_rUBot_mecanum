# rUBot with Docker Compose

| Where | Compose file | What it runs |
| --- | --- | --- |
| Ubuntu 24.04 PC (x86-64) | `docker-compose.yaml` | Local test of the admin and student services, SSH, and ROS 2 communication. |
| Raspberry Pi (ARM64) | `docker-compose.raspberry.yaml` | Real hardware bringup and a fresh student container at each boot. |

The two setups use the same project files but different images. On the
x86-64 PC, the local build produces a `linux/amd64` student image. The Pi
needs a separate `linux/arm64` build. Building directly on the Pi is the
simplest option. Cross-building on the PC is possible with a builder that
targets ARM64. [Docker multi-platform builds](https://docs.docker.com/build/building/multi-platform/)

## Local test on Ubuntu 24.04

Run these commands **on the PC**, from your local clone:

```bash
cd ~/Escritorio/my_rUBot_mecanum/tools/Docker/robot
docker compose up -d --build
docker compose ps
docker image inspect rubot-robot-student:local --format '{{.Os}}/{{.Architecture}}'
docker compose exec -u root rubot-student passwd student
ssh -p 2223 student@127.0.0.1
```

`--build` builds the student image `rubot-robot-student:local` from the PC
base image. The admin service uses the existing PC base image directly.
In the student SSH session, run:

```bash
ros2 topic echo --once /rubot/bringup_test
```

You should see `data: rUBot local bringup`. This checks SSH access and ROS 2
communication in domain `94`. The real camera, lidar, and motor driver
are tested on the Pi.

To connect with VS Code Remote‑SSH, add this entry to `~/.ssh/config`
on the PC and connect to `rubot-robot-local`:

```sshconfig
Host rubot-robot-local
    HostName 127.0.0.1
    User student
    Port 2223
```

The local test keeps the student's home directory in the `student-home`
volume. If Compose recreates the local container, set the password again
with `passwd student`.

## Raspberry Pi ARM64

### 1. Connect to Ubuntu Server and install Docker

Boot the Pi from a 64-bit Ubuntu Server 22.04 SD card. 

To find its IP on
the `Robotics_UB` mobile hotspot, connect the PC to the same hotspot and scan the hotspot subnet from the PC
with a network scanner, like Angry IP Scanner, and match the MAC address. 

#### Find the Pi with Angry IP Scanner

Connect the PC and Pi to `Robotics_UB`. Download [Angry IP Scanner](https://angryip.org/download/)
on the PC, scan the hotspot's IP range and match the MAC address shown on
the phone to find the Pi's IP. Add **MAC Address** under **Tools > Fetchers**
if needed. 

#### Connect with VS Code Remote-SSH

Install Microsoft's **Remote - SSH** extension in VS Code on the PC. Add this
entry to the PC's SSH configuration file `~/.ssh/config`, replacing the IP
and user with the Pi's values:

```sshconfig
Host rubot-pi
    HostName 192.168.1.14
    User ubuntu
```

From your **PC**, connect to the **Ubuntu account on the Pi** over SSH port
22. Replace `YOUR_PI_USER` and the IP with
your actual values. The following address is an example for the lab LAN:

```bash
ssh YOUR_PI_USER@192.168.1.14
```

Run the rest of the setup **inside the SSH terminal on the Pi**. 

For a fresh installation, configure Docker's official apt repository and
install Engine and the Compose plugin, following the [Docker Ubuntu guide](https://docs.docker.com/engine/install/ubuntu/):

```bash
sudo apt update
sudo apt install -y ca-certificates curl git openssl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
sudo tee /etc/apt/sources.list.d/docker.sources >/dev/null <<EOF
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo systemctl enable --now docker
sudo docker version
sudo docker compose version
sudo docker run --rm hello-world
```

### 2. Clone the admin repository on the Pi

Make sure the branch you plan to clone includes the new Docker files.
If they are still local to your PC, commit and push them before cloning.
The commands below use the `humble` branch and place the clone where the
included boot service expects it:

```bash
sudo install -d -o "$(id -un)" -g "$(id -gn)" /opt/rubot
git clone --branch humble https://github.com/manelpuig/my_rUBot_mecanum.git /opt/rubot/my_rUBot_mecanum
cd /opt/rubot/my_rUBot_mecanum/tools/Docker/robot
```

All Raspberry Pi Compose commands below run from this directory. The admin
service mounts the root of this clone in read-only mode. If you choose a
different clone location, also update `WorkingDirectory` in the installed
`rubot.service` before enabling it.

Create a local `.env` file next to `docker-compose.raspberry.yaml`:

```dotenv
RUBOT_LAN_IP=192.168.1.14
ROS_DOMAIN_ID=94
RUBOT_CAMERA=usb
```

| Robot | LAN address |
| --- | --- |
| rUBot 1 | `192.168.1.14` |
| rUBot 2 | `192.168.1.24` |
| rUBot 3 | `192.168.1.34` |
| rUBot 4 | `192.168.1.44` |

Assign a different ROS domain to each robot when several run on the same
LAN. Set the same domain on the PC that runs RViz2 for that robot.

### 3. Set up student SSH

Generate the server key once on each Pi. Then choose the password for
`student`. OpenSSL prompts for it and saves a hash on the Pi.

```bash
sudo install -d -m 0700 /etc/rubot /etc/rubot/ssh
sudo test -f /etc/rubot/ssh/ssh_host_ed25519_key || \
  sudo ssh-keygen -q -t ed25519 -N '' -f /etc/rubot/ssh/ssh_host_ed25519_key
sudo bash -c 'umask 077; openssl passwd -6 > /etc/rubot/student-password.hash'
```

Each new student container uses the same password hash and server key.
SSH for the student runs on port `2223` at the LAN address in `.env`.
If the Pi is reachable from other networks, limit access to that port
to the lab LAN in the host firewall.

### 4. Pull the ARM64 image and compile the admin workspace

Both services use `manelpuig/ros2-humble-ub-rubot:orbbec-usbcam`. If this tag has
not been published yet, follow [Build and publish the ARM64 image](#build-and-publish-the-arm64-image) first.

```bash
sudo docker compose -f docker-compose.raspberry.yaml pull
sudo docker image inspect manelpuig/ros2-humble-ub-rubot:orbbec-usbcam --format '{{.Os}}/{{.Architecture}}'
sudo docker compose -f docker-compose.raspberry.yaml run --rm --no-deps rubot-admin build-admin
```

If the Docker Hub repository is private, run `sudo docker login` before the
pull. The inspect command should print `linux/arm64`. The last command builds
the ROS packages from your mounted clone into the persistent
`admin-workspace` volume. After updating your clone with `git pull`, run
`build-admin` again and restart `rubot-admin`.

To deploy a different tag, set `RUBOT_IMAGE` in `.env` to its full image
name and use that name in the inspect command. Pull the image again before
running `docker compose -f docker-compose.raspberry.yaml up -d`.

### 5. Start and check the robot

When the robot is ready to start its hardware drivers, run:

```bash
sudo docker compose -f docker-compose.raspberry.yaml up -d
sudo docker compose -f docker-compose.raspberry.yaml ps
sudo docker compose -f docker-compose.raspberry.yaml logs rubot-admin
```

Once both services work, enable startup at boot:

```bash
sudo install -m 0644 rubot.service /etc/systemd/system/rubot.service
sudo systemctl daemon-reload
sudo systemctl enable --now rubot.service
```

Starting the unit recreates the student container. Do this before a student
starts working. At each boot the unit starts the admin service and creates a
fresh student container.

### 6. Connect as a student

From the student's **PC**, connect to port `2223` on the Pi. After login,
run `git clone` inside the student container:

```bash
ssh -p 2223 student@192.168.1.14
```

```bash
git clone YOUR_FORK_URL /home/student/my_rUBot_mecanum
```

Use the same address, port, and user in VS Code Remote‑SSH and open
`/home/student/my_rUBot_mecanum`. The student can publish to the robot's
ROS 2 control topics. Save changes with `git commit` and `git push` before
the session ends. To start a new student session without rebooting, run
this command **on the Pi as the admin**, from `tools/Docker/robot`:

```bash
sudo docker compose -f docker-compose.raspberry.yaml up -d --no-deps --force-recreate rubot-student
```

This closes the current student session and removes its local files.
The admin workspace persists.

### Optional DaBai camera

The default `RUBOT_CAMERA=usb` starts the USB camera. To try the DaBai,
install the Orbbec udev rules on the Pi, set `RUBOT_CAMERA=dabai` in
`.env`, and apply it with `sudo docker compose -f docker-compose.raspberry.yaml up -d rubot-admin`.
The container entrypoint selects `my_robot_bringup_hw.launch.py` for the
USB camera and `my_robot_bringup_hw_dabai.launch.py` for the DaBai. The
existing `my_robot_bringup_hw_orbbec.launch.py` is for the Gemini 2.
If you built the image before this change, rebuild it to pick up the
updated entrypoint and run `build-admin` to install the new launch file.

`ORBBEC_REVISION` defaults to the upstream `main` branch, which includes
`dabai.launch.py`. The historical Dockerfile used `v2-main` without
recording a commit. Once you test the physical DaBai, record its USB ID
and set `ORBBEC_REVISION` to the tested commit when building the next
image. To see the revision included in the deployed image, run on the Pi:

```bash
sudo docker compose -f docker-compose.raspberry.yaml run --rm --no-deps rubot-admin \
  git -C /opt/orbbec_ws/src/OrbbecSDK_ROS2 rev-parse HEAD
```

## Build and publish the ARM64 image

Publish once for each image release. All Raspberry Pis can then pull the
same tag. Create the `ros2-humble-ub-rubot` repository in your `manelpuig`
Docker Hub account if it does not exist.

From your admin SSH session **on an ARM64 Raspberry Pi**, run these commands
from the clone's `tools/Docker/robot` directory. Docker builds the image
from the `Dockerfile` in that directory.

```bash
cd /opt/rubot/my_rUBot_mecanum/tools/Docker/robot
RUBOT_IMAGE=manelpuig/ros2-humble-ub-rubot:orbbec-usbcam
sudo docker build --platform linux/arm64 -t "$RUBOT_IMAGE" .
sudo docker image inspect "$RUBOT_IMAGE" --format '{{.Os}}/{{.Architecture}}'
```

Check that the build succeeded and that the inspect command prints
`linux/arm64`. Then log in and push the verified image:

```bash
sudo docker login --username manelpuig
test "$(sudo docker image inspect "$RUBOT_IMAGE" --format '{{.Os}}/{{.Architecture}}')" = linux/arm64 &&
  sudo docker push "$RUBOT_IMAGE"
```

Run the push commands in the same shell so `RUBOT_IMAGE` is set. Use a new
tag for later releases, such as `orbbec-usbcam-v2`. When the Orbbec
revision has been tested on the hardware, add
`--build-arg ORBBEC_REVISION=YOUR_TESTED_COMMIT` to the build command.
The published image contains the ROS environment and drivers. Each robot
keeps its password hash, SSH host key, and admin checkout on the Pi.
[Docker image push reference](https://docs.docker.com/reference/cli/docker/image/push/)
