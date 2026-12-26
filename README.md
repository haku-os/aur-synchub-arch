# aur-synchub-arch

Paquete Arch Linux del dúo `synchub` (producto: [haku-os/aur-synchub](https://github.com/haku-os/aur-synchub)).

## Qué instala

- `/usr/bin/synchub` (`0755`, `root:root`)
- `/etc/synchub/targets.d/{boveda,idalia,tries,uploads-gracie}.conf` (`0644`, `root:root`)
- `/usr/lib/systemd/system/synchub@.service`, `synchub@.timer`, `synchub-btrfs-attach.service` (`0644`, `root:root`)
- `/usr/lib/udev/rules.d/99-almacen-btrfs.rules` (`0644`, `root:root`)
- `/etc/rclone/exclusiones-sync.txt` (`0644`, `root:root`)
- `/etc/rclone/sync-idalia.conf` y `/etc/rclone/sync-uploads-gracie.conf` (`0644`, `root:wheel`)
- `/etc/environment.d/20-rclone.conf`, `/etc/profile.d/20-rclone.sh`, `/etc/fish/conf.d/rclone.fish` (`0644`, `root:root`)
- `/usr/lib/systemd/system/rclone-gdrive-mount.service` (`0644`, `root:root`, crea `/var/cache/rclone/cloud` y no `/z-drive/cloud`)
- En `post_install` / `post_upgrade` (`synchub.install`):
  - crea `/etc/rclone/rclone.conf` (`0660`, `root:wheel`) solo si falta, sin pisar credenciales existentes;
  - asegura `user_allow_other` en `/etc/fuse.conf` sin colisionar con `fuse-common`.

Todas las unidades apuntan `Documentation=https://github.com/haku-os/aur-synchub`. Instalar el paquete no habilita ni arranca unidades.

## Pruebas

```sh
make test
```
