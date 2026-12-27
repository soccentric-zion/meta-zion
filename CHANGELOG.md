# Changelog

Notable changes to this repository, newest first.

## Unreleased

- Add the proprietary license notice, contributing guide, security policy and this changelog.

## 2026-12-27

- Standardise README and add getting started guide and system diagram

## 2026-12-25

- Remove services the validation image should not have
- Update the pinned versions for the validation image
- Remove services the validation image should not have
- Keep the zion-hal package names
- Update the pinned versions for the validation image
- doc: rename the zion-image-transportation-rail image guide to README.md
- doc: rename the zion-image-test-measurement image guide to README.md
- doc: rename the zion-image-telecom image guide to README.md
- doc: rename the zion-image-security-surveillance image guide to README.md
- doc: rename the zion-image-robotics image guide to README.md
- doc: rename the zion-image-retail-pos image guide to README.md
- doc: rename the zion-image-production image guide to README.md
- doc: rename the zion-image-oil-gas image guide to README.md
- doc: rename the zion-image-networking image guide to README.md
- doc: rename the zion-image-mining image guide to README.md
- doc: rename the zion-image-medical image guide to README.md
- doc: rename the zion-image-maritime image guide to README.md
- doc: rename the zion-image-ivv image guide to README.md
- doc: rename the zion-image-industrial-automation image guide to README.md
- doc: rename the zion-image-energy image guide to README.md
- doc: rename the zion-image-drones-uav image guide to README.md
- doc: rename the zion-image-defense image guide to README.md
- doc: rename the zion-image-consumer-electronics image guide to README.md
- doc: rename the zion-image-building-automation image guide to README.md
- doc: rename the zion-image-automotive image guide to README.md
- doc: rename the zion-image-agriculture image guide to README.md
- doc: rename the zion-image-aerospace image guide to README.md
- doc: rename the zion-image image guide to README.md
- doc: name each per-image guide image.md
- doc: add the per-image documentation task
- Skip client tests when building the image
- Pass the build flags Yocto reads
- Keep HAL test programs out of production images
- doc: add the zion-image-transportation-rail image guide
- doc: add the zion-image-test-measurement image guide
- doc: add the zion-image-telecom image guide
- doc: add the zion-image-security-surveillance image guide
- doc: add the zion-image-robotics image guide
- doc: add the zion-image-retail-pos image guide
- doc: add the zion-image-production image guide
- doc: add the zion-image-oil-gas image guide
- doc: add the zion-image-networking image guide
- doc: add the zion-image-mining image guide
- doc: add the zion-image-medical image guide
- doc: add the zion-image-maritime image guide
- doc: add the zion-image-ivv image guide
- doc: add the zion-image-industrial-automation image guide
- doc: add the zion-image-energy image guide
- doc: add the zion-image-drones-uav image guide
- doc: add the zion-image-defense image guide
- doc: add the zion-image-consumer-electronics image guide
- doc: add the zion-image-building-automation image guide
- doc: add the zion-image-automotive image guide
- doc: add the zion-image-agriculture image guide
- doc: add the zion-image-aerospace image guide
- doc: add the zion-image image guide
- Allow the SDK to reach the board
- Let each board keep its own server address
- Ship the module list in the client package
- zion-data-init: lock the disk while /home grows; udev could miss its label and systemd then unmounted /home

## 2026-12-24

- Pin the component revisions of release candidate 1.2.4
- Pin the component revisions of release candidate 1.2.3
- Health check: one systemctl for all units per round instead of two for each
- Pin the component revisions of release candidate 1.2.2
- Pin the component revisions of release candidate 1.2.1
- Pin the component revisions of release candidate 1.2.1
- Pin the component revisions of release candidate 1.2.0
- Health check: one late answer of istate on a busy device is no FAIL
- G15: update scripts act only in their own SWUpdate phase, a failed update leaves the running slot the default, success no longer depends on a saved U-Boot environment
- G15: the owner repair on /pst needs nothing but bash and find
- G15 G18: fixed ids for every Zion user, checked at image build time; board identity helper and group memberships of Instrumentation
- G15: files on /pst with the owner numbers of an older image are given back at boot
- G29: sshd.socket is really off in the image, checked at build time; developer images get their own SSH socket
- G07: Wi-Fi client and access point units read what instr-networkd writes, no Wi-Fi unit is on by default
- G12: webconfigd without D-Bus and polkit, tighter sandbox, starts with istate
- Factory reset: only instr-factory-reset.service carries it out; the Instrumentation polkit rules are required
- G04: the health verdict exists as soon as the check starts
- G30: the console always shows the setup code in the file, webconfigd may read the device addresses
- G29: kernel UTS and network namespaces for the systemd sandbox, user namespaces stay off
- Logging: one logger, no kernel-log loop between journald and BusyBox klogd

## 2026-12-23

- G15: packages are tied to one board, kernel files are replaced atomically, only root reaches the swupdate sockets
- G15: U-Boot never counts a confirmed slot as a trial after a power cut
- G35: ZION_VERSION sets the os-release version that the OTA agent compares
- G05: full repair of /home when a power cut during its first growth damaged the superblock
- G04: continuous health verdict over every production service, /pst and istate
- G15: updates keep the machine-id, use one kernel per slot, refuse the old layout and always arm the rollback
- G01 G05 G15: GPT layout with /pst, /home growth while mounted, identity and SSH keys on /pst
- G09: kernel memory and process limits (MEMCG, CGROUP_PIDS), webconfigd MemoryMax from a measurement
- G38: remove the last RAUC mention from the webconfigd polkit rules
- G35: release builds use pinned component revisions and refuse AUTOREV
- G29 G34: production image without passwords, sudo, open SSH and debug tools
- G30: instrumentation and webconfigd recipes per contract, one-time setup code on the serial console
- G13: chrony is the only time service, with device sources from /run/zion-net/chrony
- G09: kernel nftables, NAT, WireGuard and bonding, checked at build time
- swupdate: make signed OTA updates installable
- Write the company name as SOCCENTRIC
- Switch license from MIT to AGPL-3.0, with a production license option

## 2026-12-05

- recipes: follow master for every Zion component (SRCREV = AUTOREV)
- webconfig: fetch from master; fix user, packaging and polkit directory so the images build
