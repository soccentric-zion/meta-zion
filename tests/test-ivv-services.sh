#!/bin/sh
# The IV&V image leaves out the two full-cmdline packagegroups that bring
# iptables and the NFS server (with rpcbind), and keeps the rest.
cd "$(dirname "$0")" || exit 2
IVV=../recipes-core/images/zion-image-ivv.bb
fail() { echo "  $*"; exit 1; }
removed=" $(sed -n 's/^IMAGE_INSTALL:remove = "\(.*\)"/\1/p' $IVV) "
case $removed in *" packagegroup-core-full-cmdline "*) ;; *) fail "iptables and NFS are installed";; esac
# The developer packages have these headers, which pull iptables in through
# glib, util-linux and iproute2.
case $removed in *" bluez5-dev "*) ;; *) fail "bluez5-dev brings iptables";; esac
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
