pkgname=synchub
pkgver=0.2.2
pkgrel=2
_commit='0daf95cf7b67766d0490836e6ebb573ebdc302b0'
pkgdesc='Declarative synchronization suite with systemd units, Btrfs udev attach, and shared rclone mount'
arch=('any')
url='https://github.com/robert-flo/aur-synchub'
license=('MIT')
options=('!debug')
depends=('bash' 'rclone' 'rsync' 'acl' 'fuse3' 'systemd' 'inotify-tools' 'python')
optdepends=('btrfs-progs: snapshots CoW locales en ALMACEN_BTRFS')
install='synchub.install'
backup=(
  'etc/synchub/targets.d/boveda.conf'
  'etc/synchub/targets.d/idalia.conf'
  'etc/synchub/targets.d/tries.conf'
  'etc/synchub/targets.d/uploads-gracie.conf'
  'etc/synchub/targets.d/vaughan.conf'
  'etc/rclone/exclusiones-sync.txt'
  'etc/rclone/sync-idalia.conf'
  'etc/rclone/sync-uploads-gracie.conf'
)
source=(
  "${pkgname}-${_commit}.tar.gz::${url}/archive/${_commit}.tar.gz"
  '20-rclone.conf'
  '20-rclone.sh'
  'rclone.fish'
  'exclusiones-sync.txt'
  'sync-idalia.conf'
  'sync-uploads-gracie.conf'
  'fuse.conf'
  'rclone-gdrive-mount.service'
)
sha256sums=(
  'eef2f307d0cc89d7c1e387cfece8fb3547eb41ae671034cda2d2ea149fc361a4'
  '2cf76489c0fc203c36e34cdefd9b0b5d7968011f29e0f73a74ab72a11a6db30f'
  'dcc15b71ef34cc21f1d1bb094598c45c7ac7dfad45746a7fa2928a2d7bc0d122'
  '1da0aace37c1490e5101e81ef56c7adc023e9f63baf80fbeb0cfcb86c07afafd'
  'ea5543289477f6f304ba56cc56820c13852ef089e94df34bbcc0236a634ee796'
  '92894eb45cb68e46d93fc885d27a05cb0408ac603b7daae47ba650688fd218b0'
  '92894eb45cb68e46d93fc885d27a05cb0408ac603b7daae47ba650688fd218b0'
  '32fc2d972e8484a1fafe741f8fedc20a35bcdac375bd7c4942209ede99bfcfb6'
  'f2e52059f07e12f93a7c1580289e05d9809512d703572f1cd8e03c5ad11bdf3c'
)

prepare() {
  local source_dir="${srcdir}/aur-${pkgname}-${_commit}"
  local unit
  for unit in synchub@.service synchub-btrfs-attach.service; do
    sed -i 's|/usr/local/bin/synchub|/usr/bin/synchub|g' \
      "${source_dir}/systemd/${unit}"
  done
}

package() {
  local source_dir="${srcdir}/aur-${pkgname}-${_commit}"

  # Producto synchub: binario, targets.d, unidades systemd y regla udev
  install -Dm755 "${source_dir}/synchub" "${pkgdir}/usr/bin/synchub"

  local target
  for target in boveda.conf idalia.conf tries.conf uploads-gracie.conf vaughan.conf; do
    install -Dm644 "${source_dir}/targets.d/${target}" \
      "${pkgdir}/etc/synchub/targets.d/${target}"
  done

  local unit
  for unit in synchub@.service synchub@.timer synchub-watch@.service synchub-btrfs-attach.service; do
    install -Dm644 "${source_dir}/systemd/${unit}" \
      "${pkgdir}/usr/lib/systemd/system/${unit}"
  done

  install -Dm644 "${source_dir}/udev/99-almacen-btrfs.rules" \
    "${pkgdir}/usr/lib/udev/rules.d/99-almacen-btrfs.rules"

  # Piezas de rclone y fuse de este slice
  install -Dm644 "${srcdir}/exclusiones-sync.txt" \
    "${pkgdir}/etc/rclone/exclusiones-sync.txt"
  install -Dm644 -o root -g wheel "${srcdir}/sync-idalia.conf" \
    "${pkgdir}/etc/rclone/sync-idalia.conf"
  install -Dm644 -o root -g wheel "${srcdir}/sync-uploads-gracie.conf" \
    "${pkgdir}/etc/rclone/sync-uploads-gracie.conf"
  install -Dm644 "${srcdir}/20-rclone.conf" \
    "${pkgdir}/etc/environment.d/20-rclone.conf"
  install -Dm644 "${srcdir}/20-rclone.sh" \
    "${pkgdir}/etc/profile.d/20-rclone.sh"
  install -Dm644 "${srcdir}/rclone.fish" \
    "${pkgdir}/etc/fish/conf.d/rclone.fish"
  install -Dm644 "${srcdir}/rclone-gdrive-mount.service" \
    "${pkgdir}/usr/lib/systemd/system/rclone-gdrive-mount.service"
  install -Dm644 "${srcdir}/fuse.conf" \
    "${pkgdir}/usr/share/synchub/fuse.conf"
}
