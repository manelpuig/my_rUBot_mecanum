# rUBot amb Docker Compose

## Prova local a Ubuntu 24.04

Des de `tools/Docker/robot`, arrenca la prova. El projecte `rubot_robot`
utilitza el domini ROS 2 94 i l’SSH local al port 2223 per poder conviure
amb `pc_test`.

```bash
docker compose up -d --build
docker compose ps
docker compose exec -u root rubot-student passwd student
ssh -p 2223 student@127.0.0.1
```

Al terminal SSH executa `ros2 topic echo --once /rubot/bringup_test`.
L’admin publica el text `rUBot local bringup` cada segon. Aquesta prova
comprova el flux de dades del robot a l’alumne mitjançant un publicador de
prova sense accés a dispositius del PC.

Per a VS Code Remote‑SSH, afegeix aquest àlies a `~/.ssh/config`.

```sshconfig
Host rubot-robot-local
    HostName 127.0.0.1
    User student
    Port 2223
```

El volum `student-home` conserva el fork i la feina de l’alumne quan
Compose recrea el contenidor. L’ordre `passwd student` s’ha de repetir
després d’una recreació, perquè la contrasenya és a la capa del contenidor.

## Raspberry Pi

Copia o clona el repositori a la Raspberry i entra a `tools/Docker/robot`.
L’override utilitza la imatge Orbbec i el seu bringup existent, amb accés a
`/dev` i a udev. Executa aquestes ordres a la Raspberry quan el robot
estigui preparat per iniciar els drivers.

```bash
docker compose -f docker-compose.yaml -f docker-compose.raspberry.yaml config
docker compose -f docker-compose.yaml -f docker-compose.raspberry.yaml up -d --build
docker compose -f docker-compose.yaml -f docker-compose.raspberry.yaml ps
docker compose -f docker-compose.yaml -f docker-compose.raspberry.yaml logs rubot-admin
docker compose -f docker-compose.yaml -f docker-compose.raspberry.yaml exec -u root rubot-student passwd student
```

El bringup fa servir els paquets compilats dins de la imatge del robot.
El checkout de l’admin es munta en només lectura a `/root/my_rUBot_mecanum`.
El domini predeterminat és 94. Si el laboratori en fa servir un altre, posa
`ROS_DOMAIN_ID` a `.env` abans de construir i configura el mateix domini
al PC del laboratori.

L’SSH de l’alumne escolta al loopback de la Raspberry. Per fer una prova
remota a través d’un compte autoritzat al sistema de la Raspberry, obre
aquest túnel al PC i mantén-lo en marxa.

```bash
ssh -N -L 127.0.0.1:2224:127.0.0.1:2223 USUARI_RASPBERRY@IP_RASPBERRY
```

A VS Code, crea un àlies SSH per a `student@127.0.0.1` al port 2224.
