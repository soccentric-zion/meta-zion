# zion-image-production

Zion OS production image with HAL, APU/RPU link, WebConfig UI, and Instrumentation; no validation client or developer login.

| | |
|---|---|
| Recipe | `recipes-core/images/zion-image-production.bb` |
| Base | `recipes-core/images/zion-image.bb` |
| Image type | Production image |
| Supported boards | `kv260` (`k26-smk-kv-sdt`), `kr260` (`k26-smk-kr-sdt`) |

## What is in this image

`zion-image-production` is the shipping image for Zion devices. It requires
`zion-image.bb` and adds the production configuration, the WebConfig web UI, and
the Instrumentation management suite while removing the validation client and
all developer access.

### Production configuration

- `ZION_VALIDATION_PACKAGES = ""` — no `zion-client`.
- `ZION_DEVELOPER_IMAGE = "0"` — no password login, no `sudo`, no debug tools.
- `ZION_REQUIRE_ALL_IDS = "1"` — all fixed Zion users/groups must be present.
- Adds `zion-hal`, `zion-apu`, `zion-rpu-app-firmware`, `webconfigd`,
  `webconfig-static`, `webconfig-schemas`, `webconfig-manifest`, and
  `instrumentation`.
- Health check requires `zion-ota-agent.service`, `webconfigd.service`,
  `zion-apud.service`, and the `instr-*` service set.
- `instr-hardware` is added to `gpio,input,dialout`, `instr-logmanager` to
  `systemd-journal`, and `instr-networkd` to `systemd-network`.

### First boot and operation

- The serial console shows a one-time setup code; open
  `https://<device>:8443`, enter the code, and create the administrator
  account. There is no default password.
- SSH is off until enabled in device settings; keys come from
  `/run/zion-net/authorized_keys/<user>` (written by `instr-networkd`).
- `root` and `zion` are locked in the image.
- Both `zion-image-production` and `zion-image-ivv` are built when
  `IMAGE_TARGET` is not overridden. `make swu`, `make flash`, and `make release`
  default to `zion-image-production`.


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
make image kv260 IMAGE_TARGET=zion-image-production
```

KR260 (`MACHINE = k26-smk-kr-sdt`):

```bash
make image kr260 IMAGE_TARGET=zion-image-production
```

`make image` is an alias for `make build`. Setting `IMAGE_TARGET` overrides
the default target list (`zion-image-production zion-image-ivv`). The first
build takes a long time; subsequent builds reuse `downloads/` and
`sstate-cache/`.

Artifacts are deployed to:

- `deploy/images/kv260/zion-image-production/` for KV260
- `deploy/images/kr260/zion-image-production/` for KR260

The folder contains the compressed SD-card image (`*.wic.bz2`), its `.bmap`,
the boot firmware (`BOOT-*.bin` or `boot.bin`), `flash-sdcard.sh`, and
`manifest.txt`.

### Flash to an SD card

```bash
cd deploy/images/kv260/zion-image-production
sudo ./flash-sdcard.sh /dev/sdX     # lists and asks for confirmation
```

Or from Zion-OS:

```bash
make flash kv260 DEVICE=/dev/sdX FLASH_IMAGE=zion-image-production
```

### Build an OTA package (`.swu`) for this image

```bash
make swu kv260 IMAGE_TARGET=zion-image-production SWU_IMAGE=zion-image-production ZION_VERSION=1.2.3
```

`ZION_VERSION` must be numbers and dots, and the `.swu` must be signed with the
key whose public half is in the image; devices reject unsigned or older
packages. See `swupdate/README.md` for the A/B update flow.
