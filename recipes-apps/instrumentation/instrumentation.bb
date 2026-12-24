# Zion Instrumentation — Yocto recipe (REQ §13).
# The recipe builds and installs; all system files (units, sysusers,
# tmpfiles, udev, defaults) ship inside the repo and are installed from it.
SUMMARY = "Zion Instrumentation on-device management and observability suite"
DESCRIPTION = "Hub-and-spoke instrumentation: istate hub, nine spokes, one external face"
HOMEPAGE = "https://github.com/soccentric-zion/Zion-Instrumentation"
LICENSE = "AGPL-3.0-only"
LIC_FILES_CHKSUM = "file://LICENSE;md5=73f1eb20517c55bf9493b7dd6e480788"

SRC_URI = " \
    git://github.com/soccentric-zion/Zion-Instrumentation.git;protocol=https;branch=master \
    file://hostapd@.service \
    file://wpa_supplicant-zion.conf \
"
# Follows the tip of master, like every Zion component in this layer.
require conf/zion-revisions.inc
SRCREV = "${ZION_SRCREV_instrumentation}"
# One version for the whole suite (REQ §2). This used to read PV from
# S/VERSION via a python expression: PV -> S -> WORKDIR -> PV (WORKDIR's own
# definition in bitbake.conf embeds PV), an unconditional circular
# dependency, not a per-machine quirk. Confirmed by an actual build the
# first time this recipe was ever parsed to completion anywhere in the
# fleet (RecursionError: maximum recursion depth exceeded). Pin the
# version literally instead, matching VERSION's current content, with
# +git${SRCPV} for the exact commit built -- the standard bitbake idiom for
# a git-fetched recipe.
# Bump the "1.0.0" by hand if VERSION changes.
PV = "1.0.0+git${SRCPV}"
S = "${WORKDIR}/git"

inherit cmake systemd pkgconfig useradd

# One unprivileged system user per daemon (§10, §13). sysusers.d covers a
# running system; this covers the rootfs at build time so file ownership is
# right before anything starts.
#
# The ids are fixed: /pst survives an A/B update, and files there keep their
# numbers. Ids 700 to 729 belong to Zion; the whole list is ZION_FIXED_IDS in
# zion-image.bb, which the image build checks. Never change or reuse one.
#
# Groups: instr-istate owns the sockets istate serves, instr-config admits the
# web UI (webconfigd.bb adds its user), instr-apps admits applications.
# instr-ota is a client of zion-ota-agent. polkitd (same definition as in the
# polkit recipe) owns the rules directory.
USERADD_PACKAGES = "${PN}"
GROUPADD_PARAM:${PN} = "--system --gid 700 instr; \
    --system --gid 701 instr-config; \
    --system --gid 702 instr-apps; \
    --system --gid 710 instr-istate; \
    --system --gid 713 instr-hardware; \
    --system --gid 720 zion-ota"
INSTR_USER = "--system --no-create-home --home-dir /var/empty --shell /sbin/nologin -g instr"
USERADD_PARAM:${PN} = "${INSTR_USER} --uid 710 instr-istate; \
    ${INSTR_USER} --uid 711 instr-networkd; \
    ${INSTR_USER} --uid 712 instr-monitord; \
    ${INSTR_USER} --uid 713 -G instr-hardware instr-hardware; \
    ${INSTR_USER} --uid 714 instr-faults; \
    ${INSTR_USER} --uid 715 instr-alarms; \
    ${INSTR_USER} --uid 716 -G instr-apps instr-logmanager; \
    ${INSTR_USER} --uid 717 instr-telemetry; \
    ${INSTR_USER} --uid 718 -G zion-ota instr-ota; \
    ${INSTR_USER} --uid 719 instr-backup; \
    --system --no-create-home --user-group --home-dir ${sysconfdir}/polkit-1 --shell /bin/nologin polkitd"

DEPENDS = "grpc grpc-native protobuf protobuf-native yaml-cpp openssl curl"
# Runtime tools networkd actually invokes (see the platform layer): iproute2
# for interfaces and routes, nftables for firewall and NAT,
# wpa-supplicant/hostapd for wireless client and AP mode, wireguard-tools for
# the tunnel, and the time daemons istate's policy drives. Units are
# controlled through polkit, updates through zion-ota-agent.
RDEPENDS:${PN} = "\
    iproute2 nftables \
    wireguard-tools \
    wpa-supplicant hostapd \
    chrony linuxptp gpsd \
    zion-ota-agent \
    openssh-sshd \
    polkit \
    ca-certificates \
"

EXTRA_OECMAKE = " \
    -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_TESTING=OFF \
    -DCMAKE_SYSTEM_PROCESSOR=${TARGET_ARCH} \
"

# catalog/CMakeLists.txt generates alarms_gen.h at build time. Cross-compiling,
# it runs the HOST alarmgen, staged by a native variant of this same recipe.
BBCLASSEXTEND = "native"
# The native variant only stages the host alarmgen; it is machine-independent.
COMPATIBLE_MACHINE:class-native = ".*"
DEPENDS:append:class-target = " instrumentation-native"
USERADD_PACKAGES:class-native = ""
SYSTEMD_PACKAGES:class-native = ""
RDEPENDS:${PN}:class-native = ""

# gRPC carries Abseil as a private dependency; follow transitive shared-library
# dependencies at final link time.
LDFLAGS:append = " -Wl,--copy-dt-needed-entries"

do_install:class-native() {
    install -d ${D}${bindir}
    install -m 0755 ${B}/catalog/alarmgen ${D}${bindir}/alarmgen
}

FILES:${PN}:class-native = "${bindir}/alarmgen"

do_install() {
    install -d ${D}${bindir}
    install -m 0755 ${B}/daemons/istate/istate        ${D}${bindir}/instr-istate
    install -m 0755 ${B}/daemons/networkd/networkd    ${D}${bindir}/instr-networkd
    install -m 0755 ${B}/daemons/monitord/monitord    ${D}${bindir}/instr-monitord
    install -m 0755 ${B}/daemons/hardware/hardware    ${D}${bindir}/instr-hardware
    install -m 0755 ${B}/daemons/faults/faults        ${D}${bindir}/instr-faults
    install -m 0755 ${B}/daemons/alarms/alarms        ${D}${bindir}/instr-alarms
    install -m 0755 ${B}/daemons/logmanager/logmanager ${D}${bindir}/instr-logmanager
    install -m 0755 ${B}/daemons/telemetry/telemetry  ${D}${bindir}/instr-telemetry
    install -m 0755 ${B}/daemons/ota/ota              ${D}${bindir}/instr-ota
    install -m 0755 ${B}/daemons/backup/backup        ${D}${bindir}/instr-backup
    install -m 0755 ${B}/tools/istate_ctrl      ${D}${bindir}/istate_ctrl
    install -m 0755 ${B}/tools/network_ctrl    ${D}${bindir}/network_ctrl
    install -m 0755 ${B}/tools/monitor_ctrl    ${D}${bindir}/monitor_ctrl
    install -m 0755 ${B}/tools/hardware_ctrl  ${D}${bindir}/hardware_ctrl
    install -m 0755 ${B}/tools/fault_ctrl        ${D}${bindir}/fault_ctrl
    install -m 0755 ${B}/tools/alarm_ctrl        ${D}${bindir}/alarm_ctrl
    install -m 0755 ${B}/tools/log_ctrl            ${D}${bindir}/log_ctrl
    install -m 0755 ${B}/tools/telemetry_ctrl ${D}${bindir}/telemetry_ctrl
    install -m 0755 ${B}/tools/ota_ctrl            ${D}${bindir}/ota_ctrl
    install -m 0755 ${B}/tools/backup_ctrl      ${D}${bindir}/backup_ctrl

    install -d ${D}${systemd_unitdir}/system
    install -m 0644 ${S}/system/systemd/*.service ${D}${systemd_unitdir}/system/
    # Wi-Fi units that read what networkd writes to /run/zion-net.
    install -m 0644 ${WORKDIR}/hostapd@.service ${D}${systemd_unitdir}/system/
    install -d ${D}${systemd_unitdir}/system/wpa_supplicant@.service.d
    install -m 0644 ${WORKDIR}/wpa_supplicant-zion.conf \
                    ${D}${systemd_unitdir}/system/wpa_supplicant@.service.d/zion.conf
    # Clears /pst at the boot after a factory reset (instr-factory-reset.service).
    install -d ${D}${libexecdir}
    install -m 0755 ${S}/system/libexec/instr-factory-reset ${D}${libexecdir}/
    # Copies the identity EEPROMs for istate (ExecStartPre= of its unit, as root).
    install -m 0755 ${S}/system/libexec/instr-board-identity ${D}${libexecdir}/
    install -d ${D}${sysconfdir}/sysusers.d
    install -m 0644 ${S}/system/sysusers.d/instrumentation.conf ${D}${sysconfdir}/sysusers.d/
    install -d ${D}${nonarch_libdir}/tmpfiles.d
    install -m 0644 ${S}/system/tmpfiles.d/instrumentation.conf ${D}${nonarch_libdir}/tmpfiles.d/
    # polkit: which units and network actions the daemons may use. rpm needs
    # the same owner and mode for the directory as in the polkit package.
    install -d ${D}${datadir}/polkit-1/rules.d
    install -m 0644 ${S}/system/polkit-1/rules.d/60-instrumentation.rules \
                    ${D}${datadir}/polkit-1/rules.d/
    chmod 700 ${D}${datadir}/polkit-1/rules.d
    chown polkitd:root ${D}${datadir}/polkit-1/rules.d
    install -d ${D}${sysconfdir}/udev/rules.d
    install -m 0644 ${S}/system/udev/70-instrumentation.rules ${D}${sysconfdir}/udev/rules.d/
    # Descriptors: install this MACHINE's set under the plain names the
    # daemons open. Shipping every board's file and expecting the daemon to
    # guess which one applies is how "devices.yaml not found" happens on a
    # real image — the daemons read devices.yaml, capabilities.yaml and
    # resource-profile.yaml, so that is what has to be there.
    install -d ${D}${sysconfdir}/instrumentation
    install -m 0644 ${S}/descriptors/devices-${INSTR_BOARD}.yaml \
        ${D}${sysconfdir}/instrumentation/devices.yaml
    install -m 0644 ${S}/descriptors/capabilities-${INSTR_BOARD}.yaml \
        ${D}${sysconfdir}/instrumentation/capabilities.yaml
    install -m 0644 ${S}/descriptors/resource-profile-${INSTR_BOARD}.yaml \
        ${D}${sysconfdir}/instrumentation/resource-profile.yaml
    # Fault rules: the board's own signature set where one exists, otherwise
    # the shared default (§5.1: rule sets are data).
    if [ -f ${S}/descriptors/fault-rules-${INSTR_BOARD}.yaml ]; then
        install -m 0644 ${S}/descriptors/fault-rules-${INSTR_BOARD}.yaml \
            ${D}${sysconfdir}/instrumentation/fault-rules.yaml
    else
        install -m 0644 ${S}/catalog/fault-rules.yaml \
            ${D}${sysconfdir}/instrumentation/fault-rules.yaml
    fi
    install -d ${D}${datadir}/instrumentation/catalog
    install -m 0644 ${S}/catalog/alarms.yaml ${D}${datadir}/instrumentation/catalog/
    # The default YAML set that seeds /pst on first boot and after a system
    # reset (§6.1, §9). Each daemon folder carries its config.yaml plus any
    # catalogs or rule sets that daemon owns in /pst.
    install -d ${D}${datadir}/instrumentation/defaults
    for d in ${S}/system/defaults/*/; do
        name=$(basename ${d})
        install -d ${D}${datadir}/instrumentation/defaults/${name}
        install -m 0644 ${d}/*.yaml ${D}${datadir}/instrumentation/defaults/${name}/
    done
    install -d ${D}${datadir}/instrumentation/schemas
    install -m 0644 ${S}/schemas/*.json ${D}${datadir}/instrumentation/schemas/

    # Application SDK (Task.md E-03): the .proto files an application compiles
    # a client from, plus the CMake package config that generates the stubs.
    #
    # Installed explicitly rather than by cmake_do_install: this recipe
    # overrides do_install() wholesale, so the upstream CMake install() rules
    # never run. They still exist and are what `cmake --install` uses for a
    # host build; this keeps the two in step.
    install -d ${D}${datadir}/instrumentation/proto
    install -m 0644 ${S}/proto/*.proto ${D}${datadir}/instrumentation/proto/
    install -d ${D}${libdir}/cmake/instrumentation
    install -m 0644 ${B}/instrumentationConfig.cmake \
        ${B}/instrumentationConfigVersion.cmake \
        ${D}${libdir}/cmake/instrumentation/
}

SYSTEMD_PACKAGES = "${PN}"
SYSTEMD_SERVICE:${PN} = "instr-istate.service instr-networkd.service instr-monitord.service instr-hardware.service instr-faults.service instr-alarms.service instr-logmanager.service instr-telemetry.service instr-ota.service instr-backup.service instr-factory-reset.service"
SYSTEMD_AUTO_ENABLE = "enable"

# The descriptor set of the board (descriptors/*-${INSTR_BOARD}.yaml). KV260 and
# KR260 share the k26-smk override and the set. Another machine is refused
# rather than given a set that describes hardware it does not have.
COMPATIBLE_MACHINE = "^k26-smk$"
INSTR_BOARD = "zynq-ultrascale"

FILES:${PN} += "${systemd_unitdir}/system ${nonarch_libdir}/tmpfiles.d ${datadir}/instrumentation ${datadir}/polkit-1"

# ---- application SDK (-dev) (Task.md E-03) ----
#
# A colocated application declares alarms and reports metrics over
# ApplicationApi, so it has to compile a gRPC client. Before this, do_install
# placed binaries, units, sysusers, tmpfiles, udev rules, descriptors,
# catalogs, defaults and schemas -- and no .proto files, no CMake package
# config, nothing to build a client against. An application could be given the
# right group (E-01) and still have nothing to compile, which is why no leaf
# links one today.
#
# The upstream CMake install rules place proto/*.proto under
# ${datadir}/instrumentation/proto and a package config under
# ${libdir}/cmake/instrumentation. cmake_do_install already runs them; this
# just routes them into ${PN}-dev.
#
# Note there is no stub *library* here, deliberately: generated protobuf/gRPC
# sources must be compiled by the consumer's own toolchain against its own
# protobuf runtime. The package ships the .proto files and a codegen helper
# instead. See cmake/instrumentationConfig.cmake.in and docs/example-client/.
FILES:${PN}-dev += " \
    ${datadir}/instrumentation/proto \
    ${libdir}/cmake/instrumentation \
"
RDEPENDS:${PN}-dev += "protobuf-dev grpc-dev"
# The protos are the interface an application builds against; they belong in
# -dev even though nothing else in this recipe produces a -dev package.
ALLOW_EMPTY:${PN}-dev = "0"
