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
recipes-core/                zion-image (+ 20 domain variants), zion-pst (/pst),
                             zion-data-init (/home),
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
wic/sdimage-zynqmp.wks       GPT A/B card layout: p1 boot, p2 rootfs-a,
                             p3 rootfs-b, p4 pst (/pst), p5 home (grows)
tests/                       make test (updates need Docker), make test-disk (Docker)
```

## Images

| Image | Contents | Default build |
|---|---|:---:|
| `zion-image-production` | platform base, HAL, APU and RPU link, WebConfig, Instrumentation | yes |
| `zion-image-ivv` | production plus Zion-Client and the HAL test programs | yes |

`zion-image` is the shared base (also used by the domain variants).

All Yocto recipes for the Zion components live in this layer. Component
repositories carry no layers of their own.

Development builds follow the tip of every component's `master`. For a release:

1. Run `scripts/pin-release-revisions.sh`. It writes the current commits to
   `conf/zion-release-revisions.inc`; commit that file.
2. Build with `ZION_RELEASE = "1"` and `ZION_VERSION = "1.2.3"` in the build
   configuration. The recipes then use those commits, and the build stops if
   one is not a fixed commit or the version is missing.

`ZION_VERSION` (numbers and dots, default `0.0.0`) is the version of the image:
`VERSION_ID` in `/etc/os-release`. The `.swu` package must be packed with the
same value (`@@VERSION@@` in `swupdate/sw-description`), because the OTA agent
compares the two to refuse downgrades. Keep to one scheme: a date such as
`202612240930` is newer than any `1.2.3`.

## Zion-Client on a board

In images with Zion-Client, write one line to `/pst/zion/client.conf` as user
`zion`, then restart `zion-client`:

```toml
server_address = "10.0.0.5"
```

It wins over `/etc/zion/client.conf` and survives updates.

`zion-image-ivv` also has TCP 50052 open in the default firewall rules, so the
Python SDK reaches the client (`ZION_SDK_ACCESS`). No other image has. The
default rules apply to a fresh device; settings already on `/pst` are kept.

## Disk layout, updates and persistent state

See [swupdate/README.md](../swupdate/README.md): the card layout, what survives an
update, the update and rollback steps, the health verdict and how to repair
`/pst`. Boards with the old 4-partition card need a one-time reflash.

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

`sshd.socket` is off in every image. `instr-networkd` starts it on each boot
while SSH is enabled in the settings on `/pst`. Developer images have
`zion-developer-ssh.socket` instead, with port 22 open in the default firewall
rules. The image build stops when a unit in `ZION_DISABLED_UNITS` is enabled,
or when developer SSH is in a production image.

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

- **AGPL-3.0-only:** free for personal use, education, research and prototyping. You can also ship it if you publish your source as the [AGPL](../LICENSE) requires.
- **Production license:** for products that keep their source closed, contact info@soccentric.com.

Third-party code in this repository keeps its own license.
