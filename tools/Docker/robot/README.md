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

### Automatic installation on a fresh Pi

On Ubuntu Server 22.04 ARM64, connect as the user created in Raspberry Pi
Imager (normally `ubuntu`), install Git, and clone the branch containing
these files. Commit and push any local changes before cloning:

```bash
sudo apt update && sudo apt install -y git
git clone --branch humble https://github.com/manelpuig/my_rUBot_mecanum.git ~/my_rUBot_mecanum
nano ~/my_rUBot_mecanum/tools/Docker/robot/.env.robot
bash ~/my_rUBot_mecanum/tools/Docker/robot/install-raspberry.sh
```

Set the Pi LAN IP, ROS domain, camera and mode in `.env.robot` before running
the installer. It installs Docker, clones
the committed checkout to `/opt/rubot/my_rUBot_mecanum`, builds the image and
admin workspace, starts both services and enables startup at boot. It copies
the configured `.env.robot` into `/opt/rubot/my_rUBot_mecanum/tools/Docker/robot/`.
Existing SSH host keys and student password hash are preserved.
The installer builds locally; publish the image separately with `sudo docker
login --username manelpuig` and `sudo docker push
manelpuig/ros2-humble-ub-rubot:orbbec-usbcam` if other Pis need to pull it.

The container names are `rubot-admin` and `rubot-student`. Admin access is
through the Pi's Ubuntu SSH account and its existing password, followed by
`sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml exec rubot-admin bash`
from the robot directory. There is no separate admin container password.
For a fresh install the student SSH password is `0000`; this is weak, so
restrict port 2223 to a trusted lab network or set a stronger password.
The student container is recreated at boot; save student work externally.

The following sections also document the manual setup.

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

Edit the versioned `.env.robot` file next to `docker-compose.raspberry.yaml`
for this robot:

```bash
nano .env.robot
```

For example:

```dotenv
RUBOT_LAN_IP=192.168.1.14
ROS_DOMAIN_ID=94
RUBOT_CAMERA=usb
RUBOT_MODE=test
```

The file is tracked in Git. Local changes may need to be reconciled with
repository changes when updating the checkout. Compose reads it explicitly
with `--env-file .env.robot`; it does not automatically discover that name.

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
SSH for the student runs on port `2223` at the LAN address in `.env.robot`.
If the Pi is reachable from other networks, limit access to that port
to the lab LAN in the host firewall.

### 4. Build and publish the ARM64 image

On the 64-bit Raspberry Pi, build the image from this folder and publish it
to Docker Hub. Create the `ros2-humble-ub-rubot` repository in your Docker
Hub account first if needed. Run both commands in the same shell:

```bash
RUBOT_IMAGE=manelpuig/ros2-humble-ub-rubot:orbbec-usbcam
sudo docker build --platform linux/arm64 -t "$RUBOT_IMAGE" .
sudo docker login --username manelpuig
sudo docker push "$RUBOT_IMAGE"
```

Repeat the build and push when the Dockerfile or entrypoint changes; use a
new tag for releases if desired. Set `RUBOT_IMAGE` in `.env.robot` to select a
different tag. All Raspberry Pis can then pull the published ARM64 image.
For a reproducible Orbbec driver, add `--build-arg
ORBBEC_REVISION=YOUR_TESTED_COMMIT` to the build after testing the camera.

### 5. Pull the image and compile the admin workspace

Both services use `manelpuig/ros2-humble-ub-rubot:orbbec-usbcam` by default.

```bash
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml pull
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml run --rm --no-deps rubot-admin build-admin
```

If the Docker Hub repository is private, run `sudo docker login` before the
pull. The last command builds
the ROS packages from your mounted clone into the persistent
`admin-workspace` volume. After updating your clone with `git pull`, run
`build-admin` again and restart `rubot-admin`.

To deploy a different tag, set `RUBOT_IMAGE` in `.env.robot` to its full image
name. Pull the image again before
running `docker compose --env-file .env.robot -f docker-compose.raspberry.yaml up -d`.

### 6. Start and check both services

With `RUBOT_MODE=test` in `.env.robot`, the admin service runs a ROS 2 talker
instead of the hardware launch. Start both services, even when the Pi is
not connected to the robot:

```bash
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml up -d
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml ps
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml logs rubot-admin
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml exec rubot-admin bash
```

The last command opens an admin shell on the Pi; run `exit` to leave it.
From the student's PC, connect with `ssh -p 2223 student@192.168.1.14`
and run `ros2 run demo_nodes_cpp listener`. Messages from the admin talker
confirm ROS communication. Stop the listener with Ctrl+C. Admin access here
is through the Pi's SSH account and `docker compose exec`; the admin container
does not provide its own SSH server.

For real hardware, connect the robot, set `RUBOT_MODE=hardware` in `.env.robot`,
and run `sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml up -d rubot-admin`.
The USB robust launch waits up to 30 seconds for the Arduino, lidar and
camera devices and shuts down if they are missing.

Once both services work, enable startup at boot:

```bash
sudo install -m 0644 rubot.service /etc/systemd/system/rubot.service
sudo systemctl daemon-reload
sudo systemctl enable --now rubot.service
```

Starting the unit recreates the student container. Do this before a student
starts working. At each boot the unit starts the admin service and creates a
fresh student container.

### 7. Connect as a student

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
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml up -d --no-deps --force-recreate rubot-student
```

This closes the current student session and removes its local files.
The admin workspace persists.

### Camera selection

Set `RUBOT_MODE=hardware` and choose `RUBOT_CAMERA` in `.env.robot`:

| Value | Launch file |
| --- | --- |
| `usb` | `my_robot_bringup_robust_hw.launch.py` |
| `dabai` | `my_robot_bringup_hw_dabai.launch.py` |
| `gemini` | `my_robot_bringup_hw_orbbec.launch.py` |

For Orbbec cameras, install the appropriate Orbbec udev rules on the Pi.
Apply changes with `sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml up -d rubot-admin`.
Rebuild and publish the image when the entrypoint changes, and run
`build-admin` when the launch files change.

`ORBBEC_REVISION` defaults to the upstream `main` branch, which includes
`dabai.launch.py`. The historical Dockerfile used `v2-main` without
recording a commit. Once you test the physical DaBai, record its USB ID
and set `ORBBEC_REVISION` to the tested commit when building the next
image. To see the revision included in the deployed image, run on the Pi:

```bash
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml run --rm --no-deps rubot-admin \
  git -C /opt/orbbec_ws/src/OrbbecSDK_ROS2 rev-parse HEAD
```

