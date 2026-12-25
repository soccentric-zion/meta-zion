require recipes-core/images/zion-image-production.bb

SUMMARY = "Zion OS IV&V image"
DESCRIPTION = "The production image plus Zion-Client, the HAL test programs, developer login and debug tools, for verification and validation."

ZION_VALIDATION_PACKAGES = "zion-client zion-hal-tests"
# Login zion/zion with sudo, SSH with a password, debug and test tools.
ZION_DEVELOPER_IMAGE = "1"
# The Python SDK talks to Zion-Client directly.
ZION_SDK_ACCESS = "1"

# No iptables and no NFS server: the firewall is nftables and nothing mounts or
# serves NFS. They come with the "extended" and "sys-services" groups of the full
# command line, so this image takes the other groups and what else those two held
# (logrotate, iproute2, iputils, openssl and kmod are in every image).
# bluez5-dev (a developer package) is only headers, and its -dev chain ends in
# iptables; bluez5 itself stays, zion-connectivity needs it.
IMAGE_INSTALL:remove = "packagegroup-core-full-cmdline bluez5-dev"
IMAGE_INSTALL:append = " \
    packagegroup-core-full-cmdline-utils packagegroup-core-full-cmdline-dev-utils \
    packagegroup-core-full-cmdline-multiuser packagegroup-core-full-cmdline-initscripts \
    at cronie \
"
