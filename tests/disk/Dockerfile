# util-linux 2.39 and e2fsprogs 1.47, the versions of the device.
FROM ubuntu:24.04
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        util-linux fdisk e2fsprogs dosfstools systemd systemd-sysv dbus openssh-server gawk shellcheck \
    && apt-get clean
