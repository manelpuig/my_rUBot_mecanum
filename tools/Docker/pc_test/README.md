# Prova local del rUBot a Ubuntu 24.04

Executa les ordres des de `tools/Docker/pc_test`. Els dos serveis fan servir
ROS 2 Humble amb Cyclone DDS i el domini 93. L’administrador veu l’arrel del
repositori a `/root/my_rUBot_mecanum` en només lectura. L’alumne treballa al
seu directori personal i entra per SSH a `127.0.0.1:2222`.

## Si ja tens la prova RemoteROBLab_test en marxa

El fitxer Compose fa servir el projecte `remoteroblab_test` perquè puguis
actualitzar només l’administrador i conservar el contenidor de l’alumne.

```bash
docker compose config
docker compose up -d --no-deps rubot-admin
docker compose ps
docker compose exec rubot-admin ls /root/my_rUBot_mecanum
```

Compose pot recrear l’administrador per aplicar el muntatge. Abans d’executar
l’ordre, desa qualsevol fitxer que només tinguis dins del contenidor admin.

## Si comences la prova de zero

```bash
docker compose up -d --build
docker compose exec -u root rubot-student passwd student
docker compose exec rubot-admin ls /root/my_rUBot_mecanum
ssh -p 2222 student@127.0.0.1
```

Per connectar-t’hi des de VS Code, selecciona l’àlies següent amb
**Remote-SSH: Connect to Host…**. Si encara no el tens, afegeix-lo a
`~/.ssh/config`.

```sshconfig
Host rubot-student-test
    HostName 127.0.0.1
    User student
    Port 2222
```

Des del terminal remot, clona el teu fork com a alumne. Substitueix
`URL_DEL_FORK` per l’URL del teu repositori.

```bash
cd /home/student
git clone --branch humble URL_DEL_FORK my_rUBot_mecanum
```

Obre `/home/student/my_rUBot_mecanum` amb VS Code. El repositori ja té
`src/` a l’arrel i es pot obrir directament com a workspace ROS 2. La
contrasenya i el clon són al contenidor. Abans d’eliminar-lo o recrear-lo,
desa la feina de l’alumne i torna a definir la contrasenya després de recrear-lo.

## Desplegaments previstos

`robot/` allotjarà el Compose de la Raspberry Pi per al bringup, els drivers
i el contenidor de l’alumne. `lab_pc/` allotjarà la configuració del PC per
a RViz2, Gazebo i el processament de YOLO. La configuració actual del PC és a
[`tools/humble_network`](../../humble_network/). Mantén els directoris de
compilació de l’Ubuntu amd64 i de la Raspberry arm64 a cada màquina.
