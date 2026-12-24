# meta-zion

Yocto/OpenEmbedded BSP layer for **Zion-OS** — the embedded Linux platform for
the AMD Xilinx **Zynq UltraScale+ MPSoC** (Kria KV260 Vision AI / KR260
Robotics Starter Kits), built against the Xilinx `rel-v2025.2` layer set with
A/B OTA updates via [swupdate](https://sbabic.github.io/swupdate/).

This repository **is** the OE layer. The build system (kas configs, Makefile,
Docker images, deploy tooling) lives in the [Zion-OS](https://github.com/soccentric-zion/Zion-OS)
repo, which pulls this layer in through `kas/repos/meta-zion.yaml`.

## Layer layout

```
conf/layer.conf              layer registration (BBFILE_COLLECTIONS meta-zion)
recipes-bsp/                 zion-hal, Zion U-Boot boot script (A/B slot logic)
recipes-apps/                zion-apu, zion-rpu-app, webconfig, instrumentation
recipes-kernel/              linux-xlnx bbappend + kernel config fragments
                             (zion-base.cfg: spidev, system monitor, TRNG,
                             NVMe, SPI CAN controllers; zion-network.cfg:
                             nftables, NAT, WireGuard, bonding, bridging).
                             The build fails if an option is dropped
recipes-connectivity/        zion-connectivity, chrony, openssh
                             hardening drop-in (root SSH login disabled)
recipes-core/                zion-image (+ 20 domain variants), zion-data-init,
                             zion-services, packagegroups, systemd config
recipes-support/             zion-rpu-firmware, expand-rootfs
                             (single-partition layouts only)
recipes-swupdate/            zion-swupdate-config — runtime A/B OTA scripts,
                             boot watchdog, health check, fw_env config
scripts/lib/wic/             custom wic source plugins:
                               fslabel      — empty labelled ext4/vfat partitions
                               zion-bootimg — bootimg-partition compatible with
                                              meta-xilinx's wic (sector_size)
swupdate/                    sw-description + pre/post-install scripts packaged
                             into every .swu by the Zion-OS `make swu` target
wic/sdimage-zynqmp.wks       4-partition A/B SD card layout:
                               p1 512M FAT32 'boot'      BOOT.BIN, Image,
                                                         system.dtb, boot.scr,
                                                         A/B slot markers
                               p2 8G  ext4  'rootfs-a'   active slot
                               p3 8G  ext4  'rootfs-b'   standby slot
                               p4 512M ext4 'home'       persistent /home
```

## Images

| Image | Contents | Default build |
|---|---|:---:|
| `zion-image-production` | platform base, HAL, APU and RPU link, WebConfig, Instrumentation | yes |
| `zion-image-ivv` | production plus Zion-Client | yes |

`zion-image` is the shared base (also used by the domain variants).

All Yocto recipes for the Zion components live in this layer. Component
repositories carry no layers of their own.

Development builds follow the tip of every component's `master`. For a release:

1. Run `scripts/pin-release-revisions.sh`. It writes the current commits to
   `conf/zion-release-revisions.inc`; commit that file.
2. Build with `ZION_RELEASE = "1"` in the build configuration. The recipes
   then use those commits, and the build stops if one is not a fixed commit.

## A/B OTA flow

1. `swupdate pre-install.sh` finds the inactive slot by partition label and
   backs up the shared kernel/DTB (`Image`, `system.dtb` → `.prev`).
2. The raw handler streams `rootfs.ext4.gz` into the inactive slot; the new
   kernel and DTB land in the boot partition.
3. `post-install.sh` sets the `/boot/slot_b` marker, drops `upgrade_pending`
   (arms the U-Boot rollback counter) and writes `/boot/boot_state`.
4. `boot.cmd.zion` (see `recipes-bsp/u-boot/`) selects the slot on every boot
   and rolls back automatically after 3 consecutive unconfirmed boots.
5. `swupdate-bootcheck.service` health-checks the new slot; the operator then
   confirms it from the Zion OTA app (`/boot_ok`). `boot-watchdog.service` restores the previous kernel/DTB and
   clears the marker if the slot is unhealthy.

## U-Boot environment (fw_printenv / fw_setenv)

Kria SOMs always boot from QSPI, and the Zion U-Boot stores its environment
in the QSPI partitions "U-Boot storage variables" (0x2200000) and "...backup"
(0x2220000, redundant — survives a power cut mid-write). `fw_env.config`
points at `/dev/zion/uboot-env` and `/dev/zion/uboot-env-redund`, which
`60-zion-uboot-env.rules` symlinks from the QSPI MTD partition names so the
config survives device-tree partition renumbering.

## Operator account

| | production (`zion-image`, `zion-image-production`) | developer (`zion-image-ivv`, domain images) |
|---|---|---|
| `zion` password | none (locked) | `zion` |
| `sudo` | not installed | with the password |
| SSH | off until enabled in the device settings, keys only | on, password or key |
| debug, profiling and test tools | no | yes |

root is locked everywhere. The switch is `ZION_DEVELOPER_IMAGE` in
`recipes-core/images/zion-image.bb`. Never ship a developer image.

The SSH policy is in `recipes-connectivity/openssh/`. Keys come from
`/run/zion-net/authorized_keys/<user>`, which `instr-networkd` writes. The
first administrator of the web page needs the setup code that the serial
console shows (`recipes-core/zion-setup-code/`).

## Local (untracked) signing keys

SWU signing keys are generated with the Zion-OS repo's
`scripts/generate-swu-keys.sh` and are expected in `swupdate/keys/` — **never
committed** (see `.gitignore`).

## License

Dual licensed.

- **AGPL-3.0-only:** free for personal use, education, research and prototyping. You can also ship it if you publish your source as the [AGPL](LICENSE) requires.
- **Production license:** for products that keep their source closed, contact info@soccentric.com.

Third-party code in this repository keeps its own license.
