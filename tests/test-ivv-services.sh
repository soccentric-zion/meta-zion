#!/bin/sh
# The IV&V image leaves out the two full-cmdline packagegroups that bring
# iptables and the NFS server (with rpcbind), and keeps the rest.
cd "$(dirname "$0")" || exit 2
IVV=../recipes-core/images/zion-image-ivv.bb
fail() { echo "  $*"; exit 1; }
grep -qx 'IMAGE_INSTALL:remove = "packagegroup-core-full-cmdline"' $IVV || fail "iptables and NFS are installed"
added=" $(sed -n '/^IMAGE_INSTALL:append = " /,/"$/p' $IVV | sed 's/^IMAGE_INSTALL:append = //' | tr -d '"\\' | tr '\n' ' ') "
for p in utils dev-utils multiuser initscripts; do
    case $added in *" packagegroup-core-full-cmdline-$p "*) ;; *) fail "$p tools are lost";; esac
done
# What else the two groups held.
for p in at cronie; do case $added in *" $p "*) ;; *) fail "$p is lost";; esac; done
for p in packagegroup-core-full-cmdline packagegroup-core-full-cmdline-extended \
         packagegroup-core-full-cmdline-sys-services iptables nfs-utils rpcbind; do
    case $added in *" $p "*) fail "$p is installed";; esac
done
exit 0
