# util-linux 2.39 and e2fsprogs 1.47, the versions of the device, and its
# swupdate, from the same commit with the same configuration.
FROM ubuntu:24.04 AS swupdate
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        ca-certificates git make gcc pkg-config libc6-dev libconfig-dev libjson-c-dev libssl-dev \
        zlib1g-dev libubootenv-dev libsystemd-dev liblua5.4-dev python3 bison flex
RUN git clone -q --depth 1 -b 2025.12 https://github.com/sbabic/swupdate /src \
    && test "$(git -C /src rev-parse HEAD)" = 3f7915fb64b4be9d7280e3167219a08348c128f2
COPY swupdate.config /src/.config
RUN cd /src && yes "" | make -s oldconfig > /dev/null && make -s -j4 && make -s install DESTDIR=/out

FROM ubuntu:24.04
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        util-linux fdisk e2fsprogs dosfstools systemd systemd-sysv dbus openssh-server gawk shellcheck \
        libconfig9 libjson-c5 libubootenv-tool liblua5.4-0 cpio openssl \
    && apt-get clean
COPY --from=swupdate /out/usr/bin/swupdate /out/usr/bin/swupdate-client /usr/bin/
COPY --from=swupdate /out/usr/lib/libswupdate.so.0.1 /usr/lib/
