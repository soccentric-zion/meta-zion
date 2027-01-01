# meta-zion

Yocto layer for Zion on AMD Zynq UltraScale+ (Kria KV260 and KR260).

Zion-OS adds this layer to its build to create flashable Linux images and update packages. The layer holds the image recipes, board changes, system services and update scripts. Most users should build through [Zion-OS](https://github.com/soccentric-zion/Zion-OS) and come here to change what goes into an image.

## Features

- Production, validation and 20 market-specific images
- Packages for the application processor, real-time processor and FPGA parts of Zion
- Signed A/B updates; the public key is required and there is no update web page
- Rollback by the update agent, a timer, a boot watchdog and U-Boot
- Persistent `/pst` partition for device data and the WebConfig setup code
- Kernel settings that are checked during the build
- Release mode that pins every Zion component to a commit

## Status

Known gaps:

- **No result on a physical board is recorded.** Zion-OS records builds for both boards and a setup check in an emulator only.
- **Development builds are not reproducible.** They follow `master`. Set `ZION_RELEASE = "1"` to use pinned commits.
- **Do not ship the validation image.** It has a developer login.
- **Old `kr260-*` recipes remain.** The Zion images do not use them.

## Requirements

| Item | Value |
|---|---|
| Yocto series | `scarthgap` |
| Layers needed | `core`, `xilinx`, `kria`, `openembedded-layer`, `networking-layer`, `swupdate` |
| Yocto machine | `k26-smk-kv-sdt`, `k26-smk-kr-sdt` |
| Layer priority | 10 |

The names are the ones in `conf/layer.conf`. Zion-OS fetches all of these layers for you.

## Quick start

You need a Linux host with Docker, GNU Make, Git and curl. A Yocto build can take 100 GB of disk space or more and some hours.

```bash
git clone https://github.com/soccentric-zion/Zion-OS.git
cd Zion-OS
make setup
make build kv260
```

Find your card or disk with `lsblk`, then write the image to it. **This erases the device.**

```bash
make flash kv260 DEVICE=/dev/sdX
```

To work on the layer itself, clone it:

```bash
git clone https://github.com/soccentric-zion/meta-zion.git
```

Zion-OS checks the layer out to `meta/meta-zion`, as set in its `kas/repos/meta-zion.yaml`. That file follows `master`.

## Images

| Image | Use |
|---|---|
| `zion-image` | Base system with Zion-HAL and Zion-Client; the other images build on it |
| `zion-image-production` | For products: Zion-HAL and WebConfig, without Zion-Client |
| `zion-image-ivv` | Production plus Zion-Client, for verification and validation |

There are 20 more images for specific markets, such as `zion-image-robotics` and `zion-image-medical`. They are all in `recipes-core/images/`. They keep the validation client by default, and add compilers and debugging tools, so do not use them as they are for products. Each has a page in `doc/`.

Zion-OS builds the production and validation images by default.

### Logging in

The production image has no default password and no SSH server. The first start shows a one-time setup code for WebConfig on the serial console.

### Disk layout

- `wic/sdimage-zynqmp.wks`: selected by Zion-OS

| Label | Size | Purpose |
|---|---|---|
| `boot` | 512 MiB | Kernel, device tree and boot files |
| `rootfs-a` | 8 GiB | System slot A |
| `rootfs-b` | 8 GiB | System slot B |
| `pst` | 2 GiB | Persistent device data |
| `home` | 512 MiB | User data, kept by updates |

## Updates

1. `pre-install.sh` checks the device and finds the inactive slot.
2. SWUpdate checks the signature and writes the new system to that slot.
3. `post-install.sh` prepares the trial boot and the rollback.
4. After the reboot, `zion-ota-agent` confirms the slot once the health checks have passed for 60 seconds. If that does not happen, the old slot starts again.

Build an update package with `make swu kv260` in Zion-OS. Its README explains signing keys. Never commit a private key.

More detail: [swupdate/README.md](swupdate/README.md).

## Configuration

Set these in the kas configuration or `local.conf`:

| Variable | Default | Purpose |
|---|---|---|
| `ZION_VERSION` | `0.0.0` | Version written to the image and update |
| `ZION_RELEASE` | `0` | `1` uses `conf/zion-release-revisions.inc` |
| `ZION_DEVELOPER_IMAGE` | `0` | `1` enables the developer login |
| `ZION_SDK_ACCESS` | `0` | `1` opens TCP 50052 to the network; validation image only |
| `ZION_HEALTH_UNITS` | `zion-ota-agent.service` | Services that must run before an update is confirmed |

WebConfig listens on port 8443; port 80 only redirects to it. Change this in `recipes-apps/webconfig/files/webconfigd.env`.

Wi-Fi is not configured by default. Add your network in `recipes-connectivity/zion-connectivity/files/wpa_supplicant-wlan0.conf`.

## Commands

These run in this repository:

| Command | Purpose |
|---|---|
| `make help` | List the targets |
| `make test` | Run the script tests |
| `make test-disk` | Run the disk and update tests |
| `make ci` | Run `bootstrap.sh`, which runs the stages in `.basecamp.yml` |

`make build`, `make clean`, `make setup` and `make lint` only print a message.

## Testing

```bash
make test        # script tests; the update test needs Docker and takes some minutes
make test-disk   # disk and update tests; needs Docker in privileged mode
```

These tests run on the host. They do not replace a test on a board.

## Repository layout

| Path | Contents |
|---|---|
| `conf/` | Layer configuration |
| `recipes-apps/` | WebConfig and application recipes |
| `recipes-bsp/` | Board support, HAL and client recipes |
| `recipes-connectivity/` | Network setup |
| `recipes-core/` | Images, package groups and system services |
| `recipes-kernel/` | Kernel settings and patches |
| `recipes-support/` | Support libraries and SWUpdate build settings |
| `recipes-swupdate/` | Update configuration and boot checks for the device |
| `scripts/` | Helper scripts |
| `swupdate/` | Update package description and install scripts |
| `tests/` | Host tests |
| `doc/` | One page for each image |
| `wic/` | Disk layouts |
| `docs/` | Overview, getting started, system diagram |

## How it fits

![How meta-zion fits in](docs/diagrams/system.drawio.svg)

Zion-OS pulls this layer in through `kas/repos/meta-zion.yaml`. Its recipes build Zion-APU, Zion-RPU, Zion-HAL, Zion-Client, Zion-Configuration, Zion-Instrumentation and Zion-OTA-Agent.

## Documentation

- [Overview](docs/overview.md)
- [Getting started](docs/getting-started.md)
- [Changelog](CHANGELOG.md)

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Report security problems as described in [SECURITY.md](SECURITY.md).

## License

Dual licensed: AGPL-3.0-only ([LICENSE](LICENSE)) or a [proprietary license](LICENSE-PROPRIETARY.md). Third-party code keeps its own license.
