# Out-of-tree build of Bluetooth RFCOMM (with TTY support) for
# Orange Pi 4A kernel 6.18.44-g61025ec85b88 (CONFIG_BT_RFCOMM & CONFIG_BT_RFCOMM_TTY unset).
#
# Sources copied verbatim from /usr/src/linux-headers-$(uname -r)/net/bluetooth/rfcomm/
obj-m += rfcomm.o
rfcomm-y := core.o sock.o tty.o
ccflags-y += -DCONFIG_BT_RFCOMM_TTY=1
