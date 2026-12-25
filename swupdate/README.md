# A/B updates, disk layout and persistent state

How a Zion device (KV260, KR260) is laid out on its card, what survives an
update, and how an update is installed, confirmed and rolled back. Building and
signing a `.swu` is covered in the Zion-OS README (`make swu`).

## Card layout

GPT, from `wic/sdimage-zynqmp.wks`. The partition numbers are fixed.

| # | Label | Size | Mount | Contents |
|---|---|---|---|---|
| p1 | `boot` | 512 MB FAT32 | `/boot` | `boot.scr`, slot A `Image` and `system.dtb`, slot B in `slot-b/`, markers |
| p2 | `rootfs-a` | 8 GB ext4 | `/` | slot A |
| p3 | `rootfs-b` | 8 GB ext4 | `/` | slot B, empty until the first update |
| p4 | `pst` | 2 GB ext4 | `/pst` | everything that must survive an update |
| p5 | `home` | rest of the card, ext4 | `/home` | user data, update staging |

`zion-data-init.service` grows p5 on the first boot. It also moves the backup
GPT to the end of the card. Every step can be interrupted and is finished on the
next boot.

**Cards with the old layout** (4 partitions, MBR) cannot be updated in place.
`pre-install.sh` refuses before it writes anything. Write a release image to the
card; this erases it, so save `/home` first.

## What survives an update

An update replaces the whole root filesystem. Kept: `/pst` and `/home`.

| State | Where | How |
|---|---|---|
| Machine ID | `/pst/machine-id` | saved on first boot by `zion-pst-init`, copied into the new slot by `post-install.sh` |
| SSH host keys | `/pst/ssh` | `sshd_config.d/40-zion-hostkeys.conf`, made on first boot by `sshdgenkeys.service` |
| Server address and board id of Zion-Client | `/pst/zion` | `client.conf` with `server_address`, written by the operator; directory made by `zion-pst-init` |
| Web configuration, accounts, TLS key | `/pst/webconfig` | webconfigd |
| Instrumentation settings, logs, backups | `/pst/system`, `/pst/state`, `/pst/backup` | Instrumentation |

Everything else that is written on the root filesystem is **lost on an update**:

| Path | Contents | Why that is acceptable |
|---|---|---|
| `/etc` | hand edits, `passwd`, `shadow`, extra units | settings belong in the web page or HQ, which store them in `/pst` |
| `/var/log`, `/var/log/journal` | journal and text logs | logmanager keeps its own copies in `/pst/state/logs` |
| `/var/lib/systemd` | random seed, timer stamps, rfkill state | recreated; long-lived keys are in `/pst`, so a new slot has no keys to make from a fresh pool |
| `/var/lib/chrony` | clock drift | measured again within minutes |
| `/var/lib/bluetooth` | Bluetooth pairings | **must be paired again** |
| `/var/lib/rpm`, `/var/lib/dnf`, installed packages | package state | packages come with the image |
| `/var/spool/cron`, `/var/spool/at` | user jobs | **lost**; use an application with its own unit in the image |
| `/lib/firmware`, `/etc/dfx-mgrd` | FPGA and RPU firmware copied by hand | **lost**; ship it in the image |
| `/root`, `/srv`, `/opt`, `/usr/local` | hand-made files | use `/home` |

## When `/pst` is damaged

`zion-pst-fsck.service` checks it before it is mounted (`zion-home-fsck.service` does
the same for `/home`). If the automatic check is
not enough it runs a full repair, which can also restore a lost superblock. If
that fails too, the device still boots, but without settings, accounts or keys;
the mount point is made immutable so that nothing is written to the root
filesystem instead, and `/run/zion/health` says `FAIL`. The partition is never
formatted automatically. To start over, with the card in a Linux PC:

```bash
sudo mkfs.ext4 -L pst /dev/disk/by-partlabel/pst   # erases settings, accounts, keys, identity
```

## Owners on `/pst`

Files keep the numbers of their owners across an update, so the ids of all Zion
users are fixed: `ZION_FIXED_IDS` in `recipes-core/images/zion-image.bb`. The
image build stops when one is missing or different. For cards written by older
images, `zion-pst-init.service` corrects wrong owners by name on every boot.
Going back to such an older image is not covered: it does not know the new ids.

## Factory reset

istate (Zion-Instrumentation) orders it with `/pst/system/.factory-reset` and
restarts the device. On that boot `instr-factory-reset.service` clears the
settings, HQ pairing, web accounts, logs and backups on `/pst`, before any
service uses them; the console then shows a new setup code. The order is
removed last, so a power cut repeats the reset. The device identity, the
machine ID, the SSH host keys and `/home` stay.

## Update, step by step

SWUpdate calls both scripts in every phase (`preinst`, `postinst`, `postfailure`)
with the phase as first argument; each acts only in its own.

1. `pre-install.sh` (`preinst`) checks the layout, refuses during a trial, makes
   the running slot the default, invalidates the old content of the inactive slot
   and points `/dev/swupdate-inactive` and `/run/swupdate-boot` at it.
2. SWUpdate writes the root filesystem, kernel and device tree there. The running
   slot is not touched.
3. `post-install.sh` (`postinst`) checks and labels the new root filesystem, grows it to the
   slot, copies the machine ID, arms the rollback, and switches the slot last.
   If any step fails, `pre-install.sh` (`postfailure`) makes the running slot the
   default again.
4. After the reboot the slot is on trial. `zion-ota-agent` confirms it once
   `/run/zion/health` has been `PASS` for 60 s.

A slot that is not confirmed goes back to the previous one:

| Failure | Who rolls back |
|---|---|
| health `FAIL`, or no verdict for 10 minutes | `zion-ota-agent` |
| the agent does not work, 15 minutes after boot | `swupdate-bootcheck.timer` |
| Linux restarts before anybody confirms, 3 times | `boot-watchdog.service` |
| the kernel does not start (panics restart after 10 s), 3 times | `boot.cmd.zion` in U-Boot |

Markers in `/boot`: `slot_b` (boot slot B, absent: A), `upgrade_pending` (trial),
`boot_state` (slot, tries, confirmed), `rollback_b` (U-Boot goes back to B, absent:
A), `boot_ok` (confirmed; consumed by U-Boot on the next boot).

## Health

`zion-healthcheck.service` rewrites `/run/zion/health` every 15 s. The first line
starts with `PASS`, `FAIL`, `STARTING` (at most 2 minutes after it starts) or
`UNKNOWN` (the check is not running), followed by the reason. The required units
are listed by the image recipe (`ZION_HEALTH_UNITS`).

## Look at a device

```bash
cat /run/zion/health
lsblk -o NAME,SIZE,LABEL,PARTLABEL,MOUNTPOINT
cat /boot/boot_state; ls /boot
journalctl -u swupdate -u boot-watchdog -u zion-pst-init -u zion-data-init
```
