#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR
PACKAGE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
readonly PACKAGE_DIR
readonly PKGBUILD_PATH="$PACKAGE_DIR/PKGBUILD"
readonly EXPECTED_DOC="Documentation=https://github.com/haku-os/aur-synchub"

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  exit 1
}

pass() {
  printf 'PASS: %s\n' "$1"
}

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

build_package() {
  [[ -f "$PKGBUILD_PATH" ]] || fail "falta PKGBUILD en $PACKAGE_DIR"
  cp -a "$PACKAGE_DIR/." "$tmp_dir/build"
  (
    cd "$tmp_dir/build"
    rm -rf src pkg ./*.pkg.tar.*
    makepkg --nodeps --noconfirm >/dev/null
  )
  local pkgs=()
  shopt -s nullglob
  pkgs=("$tmp_dir/build"/synchub-*.pkg.tar.*)
  shopt -u nullglob
  [[ ${#pkgs[@]} -ge 1 ]] || fail "makepkg no produjo ningún paquete synchub-*.pkg.tar.*"
  printf '%s\n' "${pkgs[0]}"
}

assert_tar_entry() {
  local tar_listing="$1"
  local expected_perm="$2"
  local expected_owner="$3"
  local expected_path="$4"
  local line
  line="$(awk -v p="$expected_path" '$NF == p {print; exit}' "$tar_listing")"
  [[ -n "$line" ]] || fail "falta en el paquete: $expected_path"
  local perm owner
  perm="$(awk '{print $1}' <<<"$line")"
  owner="$(awk '{print $3 "/" $4}' <<<"$line")"
  [[ "$perm" == "$expected_perm" ]] || fail "$expected_path: modo esperado $expected_perm, actual $perm"
  [[ "$owner" == "$expected_owner" ]] || fail "$expected_path: dueño esperado $expected_owner, actual $owner"
}

assert_tar_absent() {
  local tar_listing="$1"
  local forbidden_path="$2"
  if awk -v p="$forbidden_path" '$NF == p {found=1} END {exit !found}' "$tar_listing"; then
    fail "no debe empaquetarse directamente: $forbidden_path"
  fi
}

main() {
  local pkg_file tar_listing pkg_root
  pkg_file="$(build_package)"
  tar_listing="$tmp_dir/tar.list"
  pkg_root="$tmp_dir/root"
  mkdir -p "$pkg_root"

  bsdtar -tvf "$pkg_file" >"$tar_listing"
  bsdtar -xf "$pkg_file" -C "$pkg_root"

  # 1. synchub, targets.d, unidades de synchub y regla udev
  assert_tar_entry "$tar_listing" "-rwxr-xr-x" "root/root" "usr/bin/synchub"
  bash -n "$pkg_root/usr/bin/synchub" || fail "/usr/bin/synchub falló bash -n"
  if grep -q 'ln -sfn' < <(awk '/^cmd_add\(\)/,/^}/' "$pkg_root/usr/bin/synchub"); then
    fail "/usr/bin/synchub todavía enlaza homes o /etc/skel en cmd_add"
  fi
  local target unit
  for target in boveda.conf idalia.conf tries.conf uploads-gracie.conf vaughan.conf; do
    assert_tar_entry "$tar_listing" "-rw-r--r--" "root/root" "etc/synchub/targets.d/$target"
  done
  for unit in synchub@.service synchub@.timer synchub-watch@.service synchub-btrfs-attach.service; do
    assert_tar_entry "$tar_listing" "-rw-r--r--" "root/root" "usr/lib/systemd/system/$unit"
    grep -Fxq "$EXPECTED_DOC" "$pkg_root/usr/lib/systemd/system/$unit" ||
      fail "$unit no apunta Documentation a haku-os/aur-synchub"
  done
  grep -Eq '^ExecStart=/usr/bin/synchub ' "$pkg_root/usr/lib/systemd/system/synchub@.service" ||
    fail "synchub@.service no llama /usr/bin/synchub"
  grep -Eq '^ExecStart=/usr/bin/synchub watch %i$' "$pkg_root/usr/lib/systemd/system/synchub-watch@.service" ||
    fail "synchub-watch@.service no llama /usr/bin/synchub watch %i"
  grep -Eq '^ExecStart=/usr/bin/synchub ' "$pkg_root/usr/lib/systemd/system/synchub-btrfs-attach.service" ||
    fail "synchub-btrfs-attach.service no llama /usr/bin/synchub"
  for unit in synchub@.service synchub-watch@.service synchub-btrfs-attach.service; do
    grep -Fxq 'Environment=RCLONE_CONFIG=/etc/rclone/rclone.conf' "$pkg_root/usr/lib/systemd/system/$unit" ||
      fail "$unit no fija Environment=RCLONE_CONFIG=/etc/rclone/rclone.conf"
  done
  assert_tar_entry "$tar_listing" "-rw-r--r--" "root/root" "usr/lib/udev/rules.d/99-almacen-btrfs.rules"
  pass "synchub, targets.d, unidades y regla udev"

  # 2. Piezas de rclone y fuse de este slice
  assert_tar_entry "$tar_listing" "-rw-r--r--" "root/root" "etc/rclone/exclusiones-sync.txt"
  assert_tar_entry "$tar_listing" "-rw-r--r--" "root/wheel" "etc/rclone/sync-idalia.conf"
  assert_tar_entry "$tar_listing" "-rw-r--r--" "root/wheel" "etc/rclone/sync-uploads-gracie.conf"
  assert_tar_entry "$tar_listing" "-rw-r--r--" "root/root" "etc/environment.d/20-rclone.conf"
  assert_tar_entry "$tar_listing" "-rw-r--r--" "root/root" "etc/profile.d/20-rclone.sh"
  assert_tar_entry "$tar_listing" "-rw-r--r--" "root/root" "etc/fish/conf.d/rclone.fish"
  assert_tar_entry "$tar_listing" "-rw-r--r--" "root/root" "usr/share/synchub/fuse.conf"

  grep -Fxq 'RCLONE_CONFIG=/etc/rclone/rclone.conf' "$pkg_root/etc/environment.d/20-rclone.conf" ||
    fail "20-rclone.conf no fija RCLONE_CONFIG=/etc/rclone/rclone.conf"
  grep -Fxq 'export RCLONE_CONFIG=/etc/rclone/rclone.conf' "$pkg_root/etc/profile.d/20-rclone.sh" ||
    fail "20-rclone.sh no exporta RCLONE_CONFIG=/etc/rclone/rclone.conf"
  grep -Fxq 'set -gx RCLONE_CONFIG /etc/rclone/rclone.conf' "$pkg_root/etc/fish/conf.d/rclone.fish" ||
    fail "rclone.fish no fija RCLONE_CONFIG /etc/rclone/rclone.conf"

  # Unidad de montaje de Google Drive
  local mount_unit="$pkg_root/usr/lib/systemd/system/rclone-gdrive-mount.service"
  assert_tar_entry "$tar_listing" "-rw-r--r--" "root/root" "usr/lib/systemd/system/rclone-gdrive-mount.service"
  grep -Fxq "Documentation=https://github.com/robert-flo/aur-synchub" "$mount_unit" ||
    fail "rclone-gdrive-mount.service no apunta Documentation a robert-flo/aur-synchub"
  grep -Eq '^ExecStart=/usr/bin/rclone mount gdrive: /z-drive/cloud' "$mount_unit" ||
    fail "rclone-gdrive-mount.service no monta gdrive: en /z-drive/cloud"
  grep -q -- '--allow-other' "$mount_unit" ||
    fail "rclone-gdrive-mount.service no usa --allow-other"
  grep -q -- '--config=/etc/rclone/rclone.conf' "$mount_unit" ||
    fail "rclone-gdrive-mount.service no usa --config=/etc/rclone/rclone.conf"
  grep -Eq '^ExecStartPre=.*mkdir -p /var/cache/rclone/cloud$' "$mount_unit" ||
    fail "rclone-gdrive-mount.service debe crear solo /var/cache/rclone/cloud en ExecStartPre"
  if grep -Eq '^ExecStartPre=.*(/z-drive/cloud)' "$mount_unit"; then
    fail "rclone-gdrive-mount.service no debe crear /z-drive/cloud"
  fi

  # Instalar la unidad no es habilitarla, ni tocar /etc/skel, ni pisar archivos en el tar
  if grep -Eq 'etc/systemd/system/.*\.wants/' "$tar_listing"; then
    fail "el paquete no debe habilitar unidades"
  fi
  if grep -Eq '^[^ ]+ [^ ]+ .* etc/skel/' "$tar_listing"; then
    fail "el paquete no debe tocar /etc/skel"
  fi
  assert_tar_absent "$tar_listing" "etc/rclone/rclone.conf"
  assert_tar_absent "$tar_listing" "etc/fuse.conf"
  pass "piezas de rclone, montaje sin crear /z-drive/cloud y sin habilitar unidades"

  # 3. Hooks post_install: rclone.conf solo si falta (0660 root:wheel) y fuse.conf con user_allow_other
  [[ -f "$PACKAGE_DIR/synchub.install" ]] || fail "falta synchub.install"
  fakeroot bash -Eeuo pipefail -c '
    pkg_root="$1"
    install_script="$2"
    test_root="$3"

    # Caso A: sistema limpio sin rclone.conf ni fuse.conf
    mkdir -p "$test_root/case-a/usr/share/synchub"
    cp "$pkg_root/usr/share/synchub/fuse.conf" "$test_root/case-a/usr/share/synchub/fuse.conf"
    SYNCHUB_INSTALL_ROOT="$test_root/case-a" bash -c '\''source "$1" && post_install'\'' _ "$install_script"

    rc="$test_root/case-a/etc/rclone/rclone.conf"
    [[ -f "$rc" ]] || { echo "FAIL: post_install no creó rclone.conf" >&2; exit 1; }
    [[ "$(stat -c "%a %U:%G" "$rc")" == "660 root:wheel" ]] || {
      echo "FAIL: rclone.conf modo/dueño incorrecto: $(stat -c "%a %U:%G" "$rc")" >&2; exit 1;
    }
    fc="$test_root/case-a/etc/fuse.conf"
    [[ "$(stat -c "%a %U:%G" "$fc")" == "644 root:root" ]] || {
      echo "FAIL: fuse.conf modo/dueño incorrecto: $(stat -c "%a %U:%G" "$fc")" >&2; exit 1;
    }
    grep -Eq "^[[:space:]]*user_allow_other[[:space:]]*$" "$fc" || {
      echo "FAIL: post_install no dejó user_allow_other en fuse.conf" >&2; exit 1;
    }
    sk="$test_root/case-a/etc/skel/.config/rclone/rclone.conf"
    [[ -L "$sk" && "$(readlink "$sk")" == "/etc/rclone/rclone.conf" ]] || {
      echo "FAIL: post_install no dejó symlink /etc/skel/.config/rclone/rclone.conf -> /etc/rclone/rclone.conf" >&2; exit 1;
    }

    # Caso B: rclone.conf ya existe con contenido y fuse.conf tiene #user_allow_other comentado
    mkdir -p "$test_root/case-b/etc/rclone" "$test_root/case-b/usr/share/synchub"
    cp "$pkg_root/usr/share/synchub/fuse.conf" "$test_root/case-b/usr/share/synchub/fuse.conf"
    printf "[gdrive]\ntype = drive\n" > "$test_root/case-b/etc/rclone/rclone.conf"
    chmod 0660 "$test_root/case-b/etc/rclone/rclone.conf"
    chown root:wheel "$test_root/case-b/etc/rclone/rclone.conf"
    printf "#user_allow_other\n" > "$test_root/case-b/etc/fuse.conf"

    SYNCHUB_INSTALL_ROOT="$test_root/case-b" bash -c '\''source "$1" && post_upgrade'\'' _ "$install_script"

    [[ "$(cat "$test_root/case-b/etc/rclone/rclone.conf")" == $'\''[gdrive]\ntype = drive'\'' ]] || {
      echo "FAIL: post_upgrade pisó rclone.conf existente" >&2; exit 1;
    }
    grep -Eq "^[[:space:]]*user_allow_other[[:space:]]*$" "$test_root/case-b/etc/fuse.conf" || {
      echo "FAIL: post_upgrade no activó user_allow_other en fuse.conf existente" >&2; exit 1;
    }

    # Caso C: fuse.conf existe sin la directiva user_allow_other y segunda corrida es idempotente
    mkdir -p "$test_root/case-c/etc" "$test_root/case-c/usr/share/synchub"
    cp "$pkg_root/usr/share/synchub/fuse.conf" "$test_root/case-c/usr/share/synchub/fuse.conf"
    printf "# mount_max = 1000\n" > "$test_root/case-c/etc/fuse.conf"

    SYNCHUB_INSTALL_ROOT="$test_root/case-c" bash -c '\''source "$1" && post_upgrade && post_upgrade'\'' _ "$install_script"
    [[ "$(grep -Ec "^[[:space:]]*user_allow_other[[:space:]]*$" "$test_root/case-c/etc/fuse.conf")" -eq 1 ]] || {
      echo "FAIL: post_upgrade no dejó exactamente una línea user_allow_other en fuse.conf" >&2; exit 1;
    }
  ' _ "$pkg_root" "$PACKAGE_DIR/synchub.install" "$tmp_dir/hooks"
  pass "post_install/post_upgrade: rclone.conf solo si falta (0660 root:wheel) y fuse.conf con user_allow_other"

  # 4. .SRCINFO sincronizado con PKGBUILD
  [[ -f "$PACKAGE_DIR/.SRCINFO" ]] || fail "falta .SRCINFO"
  diff -u "$PACKAGE_DIR/.SRCINFO" <(cd "$PACKAGE_DIR" && makepkg --printsrcinfo) ||
    fail ".SRCINFO está desincronizado respecto a PKGBUILD"
  pass ".SRCINFO sincronizado con PKGBUILD"
}

main "$@"
