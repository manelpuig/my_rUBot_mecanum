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

### Proposed architecture

The student's PC and the robot's Raspberry Pi connect to the same local
network. The student uses VS Code Remote-SSH to connect to the Pi on port
`2223` and work directly inside the `rubot-student` container.

The Pi runs two containers:

- **`rubot-admin`** starts the robot bringup in hardware mode, or a demo
  talker in test mode. The `rubot.service` systemd service starts it at boot.
- **`rubot-student`** provides the student's ROS 2 workspace. Student nodes
  can exchange ROS 2 messages with the admin nodes to control the robot and
  receive feedback. Both containers share the Pi's network and ROS domain.

Running the student's nodes on the Pi keeps their ROS communication with the
robot on the same host; Wi-Fi is used for the remote VS Code session. A
closed-loop controller still needs to be implemented by the student and its
performance depends on the system and application.

The student container is recreated at boot, so students must save their work
externally, for example by committing and pushing it to their repository.

![Student PC and Raspberry Pi container architecture](./mode_rubot_docker.png)

### Connect to the Raspberry Pi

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

Alternatively, in VS Code select **Remote-SSH: Connect to Host...** and
choose `rubot-pi`. Open a terminal in the remote window. Run the remaining
commands **on the Pi**, as its normal Ubuntu user.

### Prepare the repository

For either installation method, install Git and clone the `humble` branch
to the location expected by the boot service. Commit and push required local
changes before cloning. These commands assume this is a fresh Pi and the
destination does not already exist:

```bash
sudo apt update
sudo apt install -y git
sudo install -d -o "$(id -un)" -g "$(id -gn)" /opt/rubot
git clone --branch humble https://github.com/manelpuig/my_rUBot_mecanum.git /opt/rubot/my_rUBot_mecanum
cd /opt/rubot/my_rUBot_mecanum/tools/Docker/robot
```

The admin service mounts this clone read-only. If using another location,
update `WorkingDirectory` in `rubot.service` before enabling it. Choose one
of the following installation methods.

### Automatic installation on a fresh Pi

Edit the robot configuration before running the installer:

```bash
nano .env.robot
```

Set `RUBOT_LAN_IP` to the Pi's actual LAN address and choose the ROS domain,
camera and mode as described under **Configure the robot** below. For an
initial test without hardware, set `RUBOT_MODE=test`. Then run as the normal
Pi user, without `sudo` (the script requests it where needed):

```bash
bash install-raspberry.sh
```

The installer installs Docker and Compose, preserves existing student SSH keys
and password hash, pulls the ARM64 image selected by `RUBOT_IMAGE` from the
registry, builds the admin workspace, starts both containers, and enables
`rubot.service` at boot. Internet access is required; if the image is private,
run `sudo docker login` before running the installer. On a fresh install the
student password is `1234`; an existing password is preserved. Set a stronger
password or restrict port 2223 to a trusted lab network. The student container
is recreated at boot, so save student work externally.

The installer adds the Pi user to the `docker` group, which grants root-equivalent
access. Close the SSH session and reconnect to activate the new group. Install
Microsoft's **Dev Containers** extension in VS Code on the PC, connect to the Pi
with Remote-SSH, then select **Dev Containers: Attach to Running Container...**
and choose `rubot-admin`. Check access with `docker ps` on the Pi without sudo.
The installer cannot install extensions into the PC's VS Code.

#### Connect with VS Code after automatic installation

On the PC, install the **Remote - SSH** extension and add these entries to
`~/.ssh/config`, replacing the IP with the Pi's address:

```sshconfig
Host rubot-student
    HostName 192.168.1.14
    User student
    Port 2223

Host rubot-pi
    HostName 192.168.1.14
    User ubuntu
```

- **Student:** select **Remote-SSH: Connect to Host... → rubot-student**.
  Port `2223` connects directly to `rubot-student`.
- **Admin:** connect to `rubot-pi`, open a VS Code terminal and run:

  ```bash
  cd /opt/rubot/my_rUBot_mecanum/tools/Docker/robot
  sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml exec rubot-admin bash
  ```

  Run `exit` to leave the container. `rubot-admin` has no direct SSH port.

### Manual installation on a fresh Pi

After the common repository preparation above, perform the following steps
on the Raspberry Pi, from `tools/Docker/robot`.

#### 1. Install Docker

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

#### 2. Configure the robot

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

#### 3. Set up student SSH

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

#### 4. Build the ARM64 image

On the 64-bit Raspberry Pi, build the image from this folder. Use the same
image name as `RUBOT_IMAGE` in `.env.robot`:

```bash
RUBOT_IMAGE=manelpuig/ros2-humble-ub-rubot:orbbec-usbcam
sudo docker build --platform linux/arm64 -t "$RUBOT_IMAGE" .
```

Optionally publish it to Docker Hub for other Pis. Create the
`ros2-humble-ub-rubot` repository in your Docker Hub account first if needed;
run these commands in the same shell as the assignment above:

```bash
sudo docker login --username manelpuig
sudo docker push "$RUBOT_IMAGE"
```

Repeat the build and push when the Dockerfile or entrypoint changes; use a
new tag for releases if desired. Set `RUBOT_IMAGE` in `.env.robot` to select a
different tag. All Raspberry Pis can then pull the published ARM64 image.
For a reproducible Orbbec driver, add `--build-arg
ORBBEC_REVISION=YOUR_TESTED_COMMIT` to the build after testing the camera.

#### 5. Compile the admin workspace

Both services use `manelpuig/ros2-humble-ub-rubot:orbbec-usbcam` by default.

```bash
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml run --rm --no-deps rubot-admin build-admin
```

If using a published image instead of building locally, run
`sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml pull`
first (and `sudo docker login` if the repository is private). Do not pull
after a local build unless you intend to use the published image for that tag.
The build command compiles
the ROS packages from your mounted clone into the persistent
`admin-workspace` volume. After updating your clone with `git pull`, run
`build-admin` again and restart `rubot-admin`.

To deploy a different tag, set `RUBOT_IMAGE` in `.env.robot` to its full image
name. Pull the image again before
running `docker compose --env-file .env.robot -f docker-compose.raspberry.yaml up -d`.

#### 6. Start the services and enable startup

With `RUBOT_MODE=test` in `.env.robot`, the admin service runs a ROS 2 talker
instead of the hardware launch. Start both services, even when the Pi is
not connected to the robot:

```bash
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml up -d
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml ps
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml logs rubot-admin
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml exec rubot-admin bash
```

The last command opens an admin shell on the Pi with ROS and the compiled
admin workspace sourced automatically; run `exit` to leave it.
The shared checks below cover student SSH and ROS communication. Admin access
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

#### 7. Connect with VS Code after manual installation

On the PC, install the **Remote - SSH** extension and add these entries to
`~/.ssh/config`, replacing the IP with the Pi's address:

```sshconfig
Host rubot-student
    HostName 192.168.1.14
    User student
    Port 2223

Host rubot-pi
    HostName 192.168.1.14
    User ubuntu
```

- **Student:** select **Remote-SSH: Connect to Host... → rubot-student**.
  Port `2223` connects directly to `rubot-student`.
- **Admin:** connect to `rubot-pi`, open a VS Code terminal and run:

  ```bash
  cd /opt/rubot/my_rUBot_mecanum/tools/Docker/robot
  sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml exec rubot-admin bash
  ```

  Run `exit` to leave the container. `rubot-admin` has no direct SSH port.

### Check the services and connect

After either installation, from `tools/Docker/robot` on the Pi check:

```bash
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml ps
sudo systemctl is-enabled rubot.service
```

With `RUBOT_MODE=test`, connect from the student's PC using the Pi's actual
address, then run `ros2 run demo_nodes_cpp listener`. Messages from the admin
talker confirm ROS communication. Stop the listener with Ctrl+C. To check
automatic startup, reboot the Pi and repeat the checks. The automatic installer
enables the unit at boot; it starts the containers itself during installation.

#### Connect as a student

From the student's **PC**, connect to port `2223` on the Pi. After login,
run `git clone` inside the student container:

```bash
ssh -p 2223 student@192.168.1.14
```

```bash
git clone YOUR_FORK_URL /home/student/my_rUBot_mecanum
```

Build the student workspace inside the container and load it in this terminal:

```bash
cd /home/student/my_rUBot_mecanum
colcon build
source install/local_setup.bash
```

New student terminals load the workspace automatically when it has been built.
Interactive Bash terminals also enable shell and colcon completion when available;
ROS 2 completion is provided by the sourced ROS environment.
If the clone or build is missing, an interactive terminal displays the relevant
instruction. The student container is recreated at boot, so commit and push
work before ending the session.

In VS Code, connect to `rubot-student` as described above and open
`/home/student/my_rUBot_mecanum`.
The student can publish to the robot's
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

## Daily use and updates

### 1. Student session

Before the robot is powered off, the student saves and pushes their work
**inside `rubot-student`**:

```bash
cd /home/student/my_rUBot_mecanum
git status
git add <files-to-save>
git commit -m "Save my work"
git push
```

At the next boot, `rubot-student` is recreated empty. Connect again via
VS Code Remote-SSH, then clone and build the student's repository:

```bash
git clone YOUR_FORK_URL /home/student/my_rUBot_mecanum
cd /home/student/my_rUBot_mecanum
colcon build
source install/local_setup.bash
```

### 2. Updated admin ROS code

When the admin ROS packages in the repository change, connect to the Pi as
`ubuntu`. Check any local changes before pulling; preserve the Pi's
`.env.robot` configuration if Git reports a conflict. Then rebuild the admin
workspace and restart the admin container:

```bash
cd /opt/rubot/my_rUBot_mecanum
git status
git pull --ff-only
cd tools/Docker/robot
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml run --rm --no-deps rubot-admin build-admin
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml restart rubot-admin
```
If updated code affects the rubot-student configuration, you have to recreate the rubot-student container:
```bash
sudo docker compose --env-file .env.robot \
  -f docker-compose.raspberry.yaml up -d --no-deps --force-recreate rubot-student
```

### 3. Updated Docker image

After the updated ARM64 image has been built and published, connect to the Pi
as `ubuntu`, pull the image and recreate both containers. **First ask the
student to push their work:** recreating `rubot-student` closes its sessions
and deletes its local files.

```bash
cd /opt/rubot/my_rUBot_mecanum/tools/Docker/robot
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml pull
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml up -d --force-recreate
```

If the admin ROS code also changed, follow case 2 to update and compile it.
The student then clones and builds their workspace again as in case 1. A Git
pull alone does not update the Docker image.

### Updated ROS environment script

Both Pi containers mount `tools/Docker/robot/ros-env.sh` from the host
repository as a read-only file. After pulling changes to that script or its
Compose mounts, recreate both containers to ensure they use the new file.
First, the student must push their work: recreation deletes files stored only
inside `rubot-student`.

```bash
cd /opt/rubot/my_rUBot_mecanum
git pull --ff-only
cd tools/Docker/robot
sudo docker compose --env-file .env.robot -f docker-compose.raspberry.yaml up -d --force-recreate
```

Changes that require new packages still require rebuilding and publishing the
image, followed by the image update procedure above.
The admin container also mounts `admin-bashrc.sh` as `/root/.bashrc` to load
ROS and the admin workspace when opening an interactive Bash shell.

