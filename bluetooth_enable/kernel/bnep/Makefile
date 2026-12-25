# Out-of-tree build of Bluetooth BNEP (with multicast & protocol filters) for
# Orange Pi 4A kernel 6.18.44-g61025ec85b88 (CONFIG_BT_BNEP unset).
#
# Sources copied verbatim from /usr/src/linux-headers-$(uname -r)/net/bluetooth/bnep/
obj-m += bnep.o
bnep-y := core.o sock.o netdev.o
ccflags-y += -DCONFIG_BT_BNEP_MC_FILTER=1 -DCONFIG_BT_BNEP_PROTO_FILTER=1
