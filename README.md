# meta-zion

## Overview

meta-zion is the Yocto/OpenEmbedded BSP layer for Zion-OS on the AMD Zynq UltraScale+ MPSoC (Kria KV260 and KR260). It holds the recipes, kernel fragments, A/B swupdate scripts and disk layout; it is not built on its own.

## How it fits

![How meta-zion fits in](docs/diagrams/system.drawio.svg)

Zion-OS pulls this layer in through `kas/repos/meta-zion.yaml`. Its recipes build Zion-APU, Zion-RPU, Zion-HAL, Zion-Client, Zion-Configuration, Zion-Instrumentation and Zion-OTA-Agent.

## Getting started

See [Getting started](docs/getting-started.md).

Background and reference: [docs/overview.md](docs/overview.md).

## License

Dual licensed: AGPL-3.0-only (see [LICENSE](LICENSE)), or a production license for closed-source products (contact info@soccentric.com). Third-party code keeps its own license.
