# 2026-12-26 03:56:57 by RouterOS 7.23.8
# system id = <SOFTWARE_ID>
#
/interface bridge
add ether-type=0x88a8 name=bridge1 vlan-filtering=yes
/interface ethernet
set [ find default-name=ether1 ] disable-running-check=no
set [ find default-name=ether2 ] disable-running-check=no
set [ find default-name=ether3 ] disable-running-check=no
set [ find default-name=ether4 ] disable-running-check=no
set [ find default-name=ether5 ] disable-running-check=no
set [ find default-name=ether6 ] disable-running-check=no
/interface bridge port
add bridge=bridge1 comment=CUSTOMER frame-types=\
    admit-only-untagged-and-priority-tagged interface=ether2 pvid=100
add bridge=bridge1 comment=CORE frame-types=admit-only-vlan-tagged interface=\
    ether3
/interface bridge vlan
add bridge=bridge1 tagged=ether3 untagged=ether2 vlan-ids=100
/ip address
add address=192.168.56.94/24 interface=ether1 network=192.168.56.0
/system identity
set name=CHR-PE2
