# zion-image-ivv

Zion OS IV&V image: production image plus Zion-Client, developer login, and debug/test tooling.

| | |
|---|---|
| Recipe | `recipes-core/images/zion-image-ivv.bb` |
| Base | `recipes-core/images/zion-image.bb` |
| Image type | Developer / IV&V image |
| Supported boards | `kv260` (`k26-smk-kv-sdt`), `kr260` (`k26-smk-kr-sdt`) |

## What is in this image

`zion-image-ivv` is the integration, verification and validation image. It
requires `zion-image-production.bb`, so it starts from the full production image
(WebConfig, Instrumentation, APU/RPU link, A/B OTA, HAL) and adds the validation
client plus developer access.

### IV&V configuration

- `ZION_VALIDATION_PACKAGES = "zion-client zion-hal-tests"` — Zion-Client is
  installed and `zion-client.service` is added to the health-check unit list;
  `zion-hal-tests` holds the HAL `test_*` programs and `hal_server`.
- No iptables and no NFS server: of `packagegroup-core-full-cmdline` it takes
  `utils`, `dev-utils`, `multiuser` and `initscripts`, plus `at` and `cronie`. `bluez5-dev` is left out too: its
  headers pulled `iptables` in.
- `ZION_SDK_ACCESS = "1"` — the default firewall rules open TCP 50052 for the
  Python SDK.
- `ZION_DEVELOPER_IMAGE = "1"` — login `zion` / `zion`, `sudo` with the
  password, password SSH (`zion-developer-ssh.socket`), `tools-debug` and
  `ptest-pkgs`, plus `gdbserver`, `perf`, `trace-cmd`, `valgrind`, `strace`,
  `devmem2`, `iperf3`, `bluez5-dev`, and `sudo`.
- Inherits `ZION_REQUIRE_ALL_IDS = "1"` and the production package list from
  `zion-image-production.bb`.
- Both `zion-image-production` and `zion-image-ivv` are built when
  `IMAGE_TARGET` is not overridden. To target only this image, pass
  `IMAGE_TARGET=zion-image-ivv`; to package or flash it, pass
  `SWU_IMAGE=zion-image-ivv` or `FLASH_IMAGE=zion-image-ivv`.
- Developer login and debug tools make this image unsuitable for shipping.


### Shared Zion base (`recipes-core/images/zion-image.bb`)

Every image in this layer is built on `zion-image.bb`, which requires
`core-image-full-cmdline` and adds:

- **Boot and storage** — U-Boot boot script with A/B slot selection
  (`boot.cmd.zion`), the GPT A/B card layout from `wic/sdimage-zynqmp.wks`
  (`boot`, `rootfs-a`, `rootfs-b`, `pst`, `home`), label-based mounts, and
  first-boot growth of `/home`.
- **OTA and recovery** — `swupdate`, `swupdate-client`,
  `zion-swupdate-config` (inactive slot, trial boot, rollback, boot watchdog,
  health check) and `zion-ota-agent` (gRPC agent on
  `/run/zion-ota/agent.sock`).
- **Persistent state** — `zion-pst` and `zion-data-init`; `/pst` and `/home`
  survive updates, and fixed user/group IDs are checked at build time.
- **Zion stack** — `zion-hal`, `zion-services` (healthcheck, dmesg capture, disk
  usage timer), `chrony`, and by default the validation client
  (`ZION_VALIDATION_PACKAGES ?= "zion-client"`).
- **Middleware** — `packagegroup-zion-middleware`: Protobuf, Protobuf-lite,
  gRPC, and Python Protobuf/gRPC bindings.
- **Connectivity** — `zion-connectivity` (systemd-networkd, DHCP, VLAN 10,
  Wi-Fi, firewall/NAT, WireGuard/bonding support), `iw`, `rfkill`, and hardened
  OpenSSH policy.
- **Hardware interfaces** — I2C (`i2c-tools`, `python3-smbus*`), SPI
  (`spitools`, `python3-spidev`), GPIO (`libgpiod*`, `python3-gpiod`), serial
  (`picocom`, `minicom`, `python3-pyserial`), USB/PCIe/NVMe/storage, CAN
  (`can-utils`), sensors/monitoring, video (`v4l-utils`, `evtest`), and
  `python3-periphery`.
- **Kria / `k26-smk` extras** — GStreamer stack, SoM sensors + fan control,
  FPGA overlay tools (`fpga-manager-script`, `dfx-mgr`, `xmutil`), OpenAMP +
  RPU firmware lifecycle (`packagegroup-openamp`, `zion-rpu-firmware`,
  `packagegroup-zion-rpu`, loaders), CAN and bonding kernel modules.
- **Operator account** — user `zion` exists everywhere. In production images
  it is locked, `root` is locked, SSH is off until enabled in the device
  settings, and `sudo`/debug tools are absent. Developer images set
  `ZION_DEVELOPER_IMAGE = "1"` (login `zion` / `zion`, `sudo`, SSH with
  password, debug/test tooling).


## How to build this image

The image is built from the separate
[Zion-OS](https://github.com/soccentric-zion/Zion-OS) repository. Zion-OS pulls
this layer (`meta-zion`) from `master` through KAS, so push any change in this
layer before building; otherwise kas will not see it.

### Prerequisites (once)

- Docker installed and usable without `sudo` (the build user is in the
  `docker` group).
- `git`, `make`, `curl`; `bmap-tools` for `make flash`.
- Run from a Zion-OS checkout:

```bash
git clone https://github.com/soccentric-zion/Zion-OS.git
cd Zion-OS
make setup          # checks Docker and installs the buildx plugin
make kas-image      # builds the KAS build container
```

### Build

KV260 (default board, `MACHINE = k26-smk-kv-sdt`):

```bash
make image kv260 IMAGE_TARGET=zion-image-ivv
```

KR260 (`MACHINE = k26-smk-kr-sdt`):

```bash
make image kr260 IMAGE_TARGET=zion-image-ivv
```

`make image` is an alias for `make build`. Setting `IMAGE_TARGET` overrides
the default target list (`zion-image-production zion-image-ivv`). The first
build takes a long time; subsequent builds reuse `downloads/` and
`sstate-cache/`.

Artifacts are deployed to:

- `deploy/images/kv260/zion-image-ivv/` for KV260
- `deploy/images/kr260/zion-image-ivv/` for KR260

The folder contains the compressed SD-card image (`*.wic.bz2`), its `.bmap`,
the boot firmware (`BOOT-*.bin` or `boot.bin`), `flash-sdcard.sh`, and
`manifest.txt`.

### Flash to an SD card

```bash
cd deploy/images/kv260/zion-image-ivv
sudo ./flash-sdcard.sh /dev/sdX     # lists and asks for confirmation
```

Or from Zion-OS:

```bash
make flash kv260 DEVICE=/dev/sdX FLASH_IMAGE=zion-image-ivv
```

### Build an OTA package (`.swu`) for this image

```bash
make swu kv260 IMAGE_TARGET=zion-image-ivv SWU_IMAGE=zion-image-ivv ZION_VERSION=1.2.3
```

`ZION_VERSION` must be numbers and dots, and the `.swu` must be signed with the
key whose public half is in the image; devices reject unsigned or older
packages. See `swupdate/README.md` for the A/B update flow.
