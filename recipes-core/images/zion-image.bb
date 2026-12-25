SUMMARY = "Zion OS — production image for AMD Xilinx Zynq UltraScale+ MPSoC (KV260 / KR260)"
DESCRIPTION = "Full image with A/B OTA, gRPC/Protobuf, Zion-HAL, \
               hardware interface tooling, and connectivity."
HOMEPAGE = "https://github.com/soccentric-zion/Zion-OS"
LICENSE = "AGPL-3.0-only"

# The device hostname is set to "zion" in recipes-core/base-files/base-files_%.bbappend
# (recipe-scope: an image-recipe assignment cannot reach base-files' datastore).

# Base on core-image-full-cmdline (provides bash, sshd-openssh,
# package-management, base IMAGE_INSTALL framework). This is the canonical
# base for all Zion image variants.
require recipes-extended/images/core-image-full-cmdline.bb
IMAGE_FEATURES += "ssh-server-openssh"

# "1" makes a developer image: login zion/zion, sudo, SSH with a password, and
# debug, profiling and test tools. Never ship one. The IV&V and domain images
# set it; everything else is a production image, where user zion has no
# password and SSH is off until it is enabled in the device settings.
ZION_DEVELOPER_IMAGE ?= "0"

# "1" opens TCP 50052 in the default firewall, where Zion-Client serves the SDK
# (no authentication). The IV&V image sets it.
ZION_SDK_ACCESS ?= "0"

# packagegroup-core-full-cmdline brings at, cron, an NFS server, iptables,
# syslogd, compilers' helpers and a perl-based file manager. Production gets
# only the command line tools that the scripts and the operator use; logs are
# in the persistent journal.
IMAGE_INSTALL:remove = "${@'' if d.getVar('ZION_DEVELOPER_IMAGE') == '1' else 'packagegroup-core-full-cmdline'}"
IMAGE_INSTALL:append = " \
    bash coreutils file findutils gawk grep less sed \
    bzip2 gzip tar \
    e2fsprogs kmod procps psmisc shadow util-linux \
    ethtool iproute2 iputils openssl \
    logrotate tzdata \
"

# OTA / swupdate
# zion-swupdate-config implements the inactive-slot, boot-selection, and
# rollback flow for sdimage-zynqmp.wks. Install on all K26 A/B machines
# (KV260 and KR260 both use the k26-smk machine override).
IMAGE_INSTALL:append:k26-smk = " swupdate swupdate-client zion-swupdate-config"

# /pst check and first-boot setup (machine-id, SSH host keys), and /home growth
# NOTE: expand-rootfs must NOT be installed in the A/B OTA layout — the
# rootfs slots are fixed-size (rootfs-a/rootfs-b) and a resized active slot
# would overlap the standby slot.
IMAGE_INSTALL:append = " zion-pst zion-data-init"

# Connectivity
IMAGE_INSTALL:append = " \
    zion-connectivity iw rfkill \
"

# gRPC + Protobuf via packagegroup-zion-middleware
IMAGE_INSTALL:append = " packagegroup-zion-middleware"

# Cloud/telemetry package group (not installed by default; add via
# packagegroup-zion-cloud when deployments need MQTT/NTP/cloud connectivity)
# IMAGE_INSTALL:append = " packagegroup-zion-cloud"

# Hardware interface tools
IMAGE_INSTALL:append = " \
    i2c-tools python3-smbus python3-smbus2 \
    spitools python3-spidev \
    libgpiod libgpiod-tools python3-gpiod \
    picocom minicom python3-pyserial \
    usbutils pciutils nvme-cli sg3-utils hdparm mtd-utils \
    can-utils \
    lshw ethtool cpupower sysstat iotop \
    v4l-utils evtest python3-periphery vim \
"

# Vision AI / multimedia stack (KV260 Vision AI Starter Kit)
# The KV260 machine config (k26-smk-kv-sdt) already enables the Mali-400 GPU
# (mali400), the Video Codec Unit (vcu), FPGA overlay support (fpga-overlay),
# and hardware codecs (hwcodecs / libvcu-omxil). This adds the GStreamer
# pipeline + VCU OMX plugins so those features are usable on the image.
IMAGE_INSTALL:append:k26-smk = " packagegroup-xilinx-gstreamer"

# Kria SOM monitoring — temperature/voltage/fan speed. The kernel fragment
# (recipes-kernel/linux) enables the ZynqMP system monitor (XILINX_AMS) and
# iio-hwmon, so `sensors` reports SOM temperature rails out of the box.
# meta-kria's fancontrol config manages the KV260/KR260 cooling fan.
IMAGE_INSTALL:append:k26-smk = " lmsensors-sensors lmsensors-config-kria-fancontrol"

# FPGA overlay / bitstream loading (Dynamic Function eXchange)
# fpga-manager-script — fpgautil: load/unload bitstreams via kernel fpga-manager
# dfx-mgr   — Dynamic Function eXchange manager daemon + fw-load service
# xmutil    — Kria overlay management tool (load/unload/list overlays)
# These provide the runtime mechanism to load FPGA bitstreams (overlays) onto
# the PL fabric without rebooting.
IMAGE_INSTALL:append:k26-smk = " fpga-manager-script dfx-mgr xmutil"

# RPU (Cortex-R5) firmware lifecycle management via OpenAMP / remoteproc
# packagegroup-openamp provides libmetal, open-amp, rpmsg tools and the
# remoteproc kernel modules needed to load/start/stop R5 firmware at runtime.
# zion-rpu-firmware adds the lifecycle management service (see below).
IMAGE_INSTALL:append:k26-smk = " packagegroup-openamp zion-rpu-firmware packagegroup-zion-rpu"

# Zion stack
# Validation-only software; zion-image-production sets this empty.
ZION_VALIDATION_PACKAGES ?= "zion-client"
IMAGE_INSTALL:append = " zion-hal ${ZION_VALIDATION_PACKAGES} zion-services chrony zion-ota-agent"

# Optional PL / RPU loaders: both no-op when no bitstream / R5 firmware is
# present, so they are safe to ship on every Kria image.
IMAGE_INSTALL:append:k26-smk = " zion-fpga-loader zion-rpu-loader"

# CAN controller modules (CONFIG_CAN_MCP251X*=m modules must also be installed)
IMAGE_INSTALL:append:k26-smk = " kernel-module-mcp251x kernel-module-mcp251xfd"

# Bonding is a module too (see zion-network.cfg)
IMAGE_INSTALL:append:k26-smk = " kernel-module-bonding"

# Boot timing
IMAGE_INSTALL:append = " systemd-analyze"

# Developer images only: debugging, profiling, tests and board validation
ZION_DEVELOPER_PACKAGES = " \
    gdbserver perf trace-cmd valgrind strace \
    devmem2 iperf3 bluez5-dev sudo zion-developer-ssh \
"
IMAGE_INSTALL:append = " ${@d.getVar('ZION_DEVELOPER_PACKAGES') if d.getVar('ZION_DEVELOPER_IMAGE') == '1' else ''}"
IMAGE_FEATURES += "${@'tools-debug ptest-pkgs' if d.getVar('ZION_DEVELOPER_IMAGE') == '1' else ''}"

# Operator account — user zion
# The data partition (/home) is created by zion-data-init on first boot,
# so use -M (--no-create-home).
# NOTE: EXTRA_USERS_PARAMS values are expanded through several layers of
# shell (the set_user_group function and again inside `flock -c "..."`), so
# a shadow hash would get mangled. Instead create the user here and set the
# password directly in /etc/shadow afterwards (single controlled expansion).
# Groups: systemd-journal — read access to the full persistent journal (req.
# R11.4: Zion-Client can forward logs); zion-ota — the OTA agent's socket;
# sudo — admin rights, developer images only.
inherit extrausers
ZION_USER_GROUPS = "systemd-journal,zion-ota,gpio,i2c,spi,hwrng,dialout${@',sudo' if d.getVar('ZION_DEVELOPER_IMAGE') == '1' else ''}"
EXTRA_USERS_PARAMS = "groupadd -r -g 721 gpio; groupadd -r -g 722 i2c; groupadd -r -g 723 spi; groupadd -r -g 724 hwrng; \
    groupadd -g 1000 zion; useradd -M -u 1000 -g zion -s /bin/bash -G ${ZION_USER_GROUPS} zion"

# Developer images: shadow hash of "zion" (sha512crypt, salt "zion"), i.e.
# login zion/zion. Precomputed so the rootfs postprocess below needs no shell
# command substitution (BitBake's shell parser chokes on $(...) inside
# ROOTFS_POSTPROCESS_COMMAND bodies).
ZION_SHADOW_HASH = '$6$zion$p2QLWg13mOPq.YMllRmpv6V4BjAlcfSBN87wHMUS5Be11BI7O2s0S0AYYoPKBIyZAcnZuPcYYOOw/Trchoq87/'

# "Day of last password change" for /etc/shadow, in days since 1970-01-01
# (2024-09-27). Any fixed non-zero day in the past works: with min=0 and
# max=99999 the password never expires and is never forced to change.
ZION_LASTCHG = "20000"

zion_user_password () {
    grep -q "^zion:" ${IMAGE_ROOTFS}/etc/passwd || return 0
    # "*" matches no password. Not "!": sshd (built without PAM) takes that as
    # a disabled account and then refuses its keys as well.
    h='*'
    if [ "${ZION_DEVELOPER_IMAGE}" = "1" ]; then
        h='${ZION_SHADOW_HASH}'
    fi
    # Fields after the hash: lastchg:min:max:warn:inact:expire:flag.
    # lastchg MUST be non-zero — 0 means "change password at next login"
    # (pam_unix/sshd then reject the password and force a change loop).
    sed -ri "s|^zion:[^:]*:.*|zion:${h}:${ZION_LASTCHG}:0:99999:7:::|" ${IMAGE_ROOTFS}/etc/shadow
    sed -ri "s|^root:[^:]*:|root:*:|" ${IMAGE_ROOTFS}/etc/shadow
}
ROOTFS_POSTPROCESS_COMMAND:append = " zion_user_password"

# Mount the FAT boot partition (p1), the persistent state (p4, 'pst') and the
# data partition (p5, 'home'), all created at build time by wic. LABEL= is used
# (never /dev/ names) so the same image works on KV260 (SD = mmcblk1) and
# KR260 (SD = sda via USB bridge).
# nofail: with a broken /pst or /home the device still boots; zion-healthcheck
# reports FAIL. Units that use /pst need RequiresMountsFor=/pst, because nofail
# also takes the mount out of local-fs.target's ordering.
zion_fstab_ab () {
    grep -q "LABEL=boot" ${IMAGE_ROOTFS}/etc/fstab || \
        echo "LABEL=boot  /boot  vfat  defaults  0  0" >> ${IMAGE_ROOTFS}/etc/fstab
    grep -q "LABEL=pst" ${IMAGE_ROOTFS}/etc/fstab || \
        echo "LABEL=pst  /pst  ext4  nodev,nosuid,errors=remount-ro,nofail,x-systemd.device-timeout=30s  0  2" >> ${IMAGE_ROOTFS}/etc/fstab
    grep -q "LABEL=home" ${IMAGE_ROOTFS}/etc/fstab || \
        echo "LABEL=home  /home  ext4  nodev,nosuid,nofail  0  2" >> ${IMAGE_ROOTFS}/etc/fstab
}
ROOTFS_POSTPROCESS_COMMAND:append = " zion_fstab_ab"

# Units that must be active for zion-healthcheck to report PASS. An explicit list,
# so that a unit missing from the image is a FAIL and not overlooked.
ZION_HEALTH_UNITS ?= "zion-ota-agent.service"
ZION_HEALTH_UNITS:append = " ${@'zion-client.service' if 'zion-client' in (d.getVar('ZION_VALIDATION_PACKAGES') or '').split() else ''}"
zion_health_units () {
    install -d ${IMAGE_ROOTFS}${nonarch_libdir}/zion/health.d
    printf '%s\n' ${ZION_HEALTH_UNITS} > ${IMAGE_ROOTFS}${nonarch_libdir}/zion/health.d/image.units
}
ROOTFS_POSTPROCESS_COMMAND:append = " zion_health_units"

# Developer images: members of "sudo" may run commands as root with their
# password, and SSH accepts the password of user zion.
zion_developer_login () {
    [ "${ZION_DEVELOPER_IMAGE}" = "1" ] || return 0
    install -d -m 0750 ${IMAGE_ROOTFS}/etc/sudoers.d
    echo '%sudo ALL=(ALL:ALL) ALL' > ${IMAGE_ROOTFS}/etc/sudoers.d/10-zion-sudo
    chmod 0440 ${IMAGE_ROOTFS}/etc/sudoers.d/10-zion-sudo
    echo 'PasswordAuthentication yes' > ${IMAGE_ROOTFS}/etc/ssh/sshd_config.d/10-developer-login.conf
    # Settings of a fresh device: the firewall lets zion-developer-ssh.socket through.
    c=${IMAGE_ROOTFS}${datadir}/instrumentation/defaults/networkd/config.yaml
    if [ -e $c ]; then
        sed -i 's/^  rules: \[\]$/  rules:\n    - {action: allow, protocol: tcp, ports: "22"}/' $c
        grep -q 'ports: "22"' $c || bbfatal "networkd's default settings have no empty rule list any more"
    fi
}
ROOTFS_POSTPROCESS_COMMAND:append = " zion_developer_login"

# Settings of a fresh device: the firewall lets the SDK reach Zion-Client.
zion_sdk_access () {
    [ "${ZION_SDK_ACCESS}" = "1" ] || return 0
    c=${IMAGE_ROOTFS}${datadir}/instrumentation/defaults/networkd/config.yaml
    [ -e $c ] || return 0
    sed -i -e 's/^  rules: \[\]$/  rules:/' -e '/^  rules:$/a\    - {action: allow, protocol: tcp, ports: "50052"}' $c
    grep -q 'ports: "50052"' $c || bbfatal "networkd's default settings have no rule list any more"
}
ROOTFS_POSTPROCESS_COMMAND:append = " zion_sdk_access"

# Service policy. A unit is kept off in two steps: image.bbclass runs "systemctl preset-all" after
# rootfs postprocessing, and the first boot does it again, so a preset file says "disable" (first
# match wins, 10-* comes before the packages' own 98-*.preset). Both runs only ever enable units,
# so the links that package scripts have already made are removed here.
#   - rpcbind and the NFS server arrive with packagegroup-core-full-cmdline (developer images);
#     nothing needs them
#   - iptables' units load an empty legacy ruleset next to the nftables rules of instr-networkd
#   - sshd.socket is started by instr-networkd when SSH is enabled in the device settings;
#     developer images have zion-developer-ssh.socket
# /dev/watchdog belongs to systemd (RuntimeWatchdogSec, see recipes-core/systemd).
ZION_DISABLED_UNITS = " \
    rpcbind.service rpcbind.socket nfs-server.service nfs-mountd.service nfs-statd.service \
    iptables.service ip6tables.service \
    sshd.socket sshd.service \
"

zion_service_policy () {
    install -d ${IMAGE_ROOTFS}${nonarch_libdir}/systemd/system-preset ${IMAGE_ROOTFS}${sysconfdir}/systemd/system
    printf 'disable %s\n' ${ZION_DISABLED_UNITS} \
        > ${IMAGE_ROOTFS}${nonarch_libdir}/systemd/system-preset/10-zion-policy.preset
    for u in ${ZION_DISABLED_UNITS}; do
        rm -f ${IMAGE_ROOTFS}${sysconfdir}/systemd/system/*.wants/$u \
              ${IMAGE_ROOTFS}${sysconfdir}/systemd/system/*.requires/$u
    done
    for u in rpcbind.service rpcbind.socket; do
        ln -sf /dev/null ${IMAGE_ROOTFS}${sysconfdir}/systemd/system/$u
    done
}
ROOTFS_POSTPROCESS_COMMAND:append = " zion_service_policy"

# Runs after preset-all and stops the build when a unit is on that must be off.
zion_check_services () {
    units="${ZION_DISABLED_UNITS}"
    if [ "${ZION_DEVELOPER_IMAGE}" != "1" ]; then
        units="$units zion-developer-ssh.socket ssh.socket ssh.service"
        if [ -e ${IMAGE_ROOTFS}${nonarch_libdir}/systemd/system/zion-developer-ssh.socket ]; then
            bbfatal "zion-developer-ssh is installed in a production image"
        fi
    fi
    for u in $units; do
        for d in ${IMAGE_ROOTFS}${sysconfdir}/systemd/system ${IMAGE_ROOTFS}${nonarch_libdir}/systemd/system; do
            for l in $d/*.wants/$u $d/*.requires/$u $d/*.upholds/$u; do
                if [ -e $l ] || [ -L $l ]; then
                    bbfatal "$u is enabled in this image and must not be: $l"
                fi
            done
        done
    done
}
IMAGE_PREPROCESS_COMMAND:append = " zion_check_services"

# User and group ids that must be the same in every image: /pst and /home survive an update and
# keep the numbers. "name:uid:gid" is a user and its main group, "name::gid" a group. The recipes
# set the ids; the build stops here when one differs. Never change or reuse an id.
ZION_FIXED_IDS = " \
    instr::700 instr-config::701 instr-apps::702 webconfig::703 \
    instr-istate::710 instr-hardware::713 \
    zion-ota::720 gpio::721 i2c::722 spi::723 hwrng::724 zion::1000 \
    webconfig:703:703 \
    instr-istate:710:700 instr-networkd:711:700 instr-monitord:712:700 \
    instr-hardware:713:700 instr-faults:714:700 instr-alarms:715:700 \
    instr-logmanager:716:700 instr-telemetry:717:700 instr-ota:718:700 \
    instr-backup:719:700 \
    zion:1000:1000 \
"
# "1": every entry has to exist (images with WebConfig and Instrumentation).
ZION_REQUIRE_ALL_IDS ?= "0"

zion_check_ids () {
    for entry in ${ZION_FIXED_IDS}; do
        name=`echo $entry | cut -d: -f1`
        uid=`echo $entry | cut -d: -f2`
        gid=`echo $entry | cut -d: -f3`
        if [ -n "$uid" ]; then
            kind=user want=$uid:$gid
            got=`grep "^$name:" ${IMAGE_ROOTFS}/etc/passwd | cut -d: -f3,4`
        else
            kind=group want=$gid
            got=`grep "^$name:" ${IMAGE_ROOTFS}/etc/group | cut -d: -f3`
        fi
        if [ -z "$got" ] && [ "${ZION_REQUIRE_ALL_IDS}" != "1" ]; then
            continue
        fi
        if [ "$got" != "$want" ]; then
            bbfatal "$kind $name has id '$got' and must have $want, or it loses its files on /pst after an update"
        fi
    done
    # A Zion user that is not in the list would get a different id in every image.
    for name in `grep -E '^(instr|zion|webconfig)' ${IMAGE_ROOTFS}/etc/passwd ${IMAGE_ROOTFS}/etc/group -h | cut -d: -f1 | sort -u`; do
        case " ${ZION_FIXED_IDS} " in
            *" $name:"*) ;;
            *) bbfatal "$name has no fixed id: add it to its recipe and to ZION_FIXED_IDS" ;;
        esac
    done
    # Groups and memberships that Instrumentation declares have to be there from the first boot.
    conf=${IMAGE_ROOTFS}${sysconfdir}/sysusers.d/instrumentation.conf
    [ -e $conf ] || return 0
    for name in `awk '$1 == "g" { print $2 }' $conf`; do
        grep -q "^$name:" ${IMAGE_ROOTFS}/etc/group || bbfatal "group $name of instrumentation.conf is missing"
    done
    for pair in `awk '$1 == "m" { print $2 ":" $3 }' $conf`; do
        user=`echo $pair | cut -d: -f1`
        group=`echo $pair | cut -d: -f2`
        grep -qE "^$group:[^:]*:[^:]*:(.*,)?$user(,.*)?\$" ${IMAGE_ROOTFS}/etc/group || \
            bbfatal "$user is not in group $group, as instrumentation.conf says"
    done
}
IMAGE_PREPROCESS_COMMAND:append = " zion_check_ids"
