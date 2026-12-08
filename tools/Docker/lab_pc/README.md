# PC de laboratori del rUBot

El PC de laboratori executa les eines gràfiques i els nodes de processament
que es vulguin descarregar de la Raspberry. El servei utilitza la imatge
ROS 2 Humble del PC i munta el repositori en només lectura.

## Prova local amb Docker/robot

Amb `Docker/robot` en marxa, executa des de `tools/Docker/lab_pc`:

```bash
docker compose up -d
docker compose exec lab-pc bash /entrypoint_pc.sh ros2 topic echo --once /rubot/bringup_test
```

Hauries de rebre `data: rUBot local bringup`.

## RViz i Gazebo

En un terminal de l’escriptori Ubuntu, comprova que `DISPLAY` apunta a la
sessió gràfica i que `XAUTHORITY` apunta al fitxer de la sessió. Si
`XAUTHORITY` és buit i la sessió utilitza `~/.Xauthority`, exporta
`XAUTHORITY="$HOME/.Xauthority"`.

```bash
docker compose -f docker-compose.yaml -f docker-compose.gui.yaml up -d
docker compose exec lab-pc bash /entrypoint_pc.sh rviz2
```

Per obrir Gazebo Classic, executa `docker compose exec lab-pc bash
/entrypoint_pc.sh gazebo` en un altre terminal. Si simules un robot
mentre el rUBot real està actiu, utilitza un domini ROS diferent per
evitar que comparteixin tòpics de control.

Aquest Compose utilitza renderització per programari. Abans d’afegir un
node YOLO, comprova si la imatge del PC ja inclou Ultralytics amb
`docker compose exec lab-pc python3 -c 'import ultralytics'`.

## Connexió a la Raspberry per la LAN

Executa cada Compose al seu ordinador. El PC i la Raspberry han de fer
servir el mateix `ROS_DOMAIN_ID` (94 per defecte) i han de poder fer
descoberta DDS a la xarxa del laboratori. Si canvies el domini, defineix-lo
als dos projectes. Al PC comprova la descoberta amb
`docker compose exec lab-pc bash /entrypoint_pc.sh ros2 topic list`.
Amb el robot real, comprova els tòpics dels sensors que publica el bringup.
