# 2026-12-26 01:01:56 by RouterOS 7.23.8
# system id = <SOFTWARE_ID>
#
/interface bridge
add name=bridge1 vlan-filtering=yes
/interface ethernet
set [ find default-name=ether1 ] disable-running-check=no
set [ find default-name=ether2 ] disable-running-check=no
set [ find default-name=ether3 ] disable-running-check=no
set [ find default-name=ether4 ] disable-running-check=no
set [ find default-name=ether5 ] disable-running-check=no
set [ find default-name=ether6 ] disable-running-check=no
/interface bridge port
add bridge=bridge1 comment=TRUNK-R1 frame-types=admit-only-vlan-tagged \
    interface=ether2
add bridge=bridge1 comment=PC1 frame-types=\
    admit-only-untagged-and-priority-tagged interface=ether3 pvid=10
add bridge=bridge1 comment=PC2 frame-types=\
    admit-only-untagged-and-priority-tagged interface=ether4 pvid=20
add bridge=bridge1 comment=PC3 frame-types=\
    admit-only-untagged-and-priority-tagged interface=ether5 pvid=10
/interface bridge vlan
add bridge=bridge1 tagged=ether2 untagged=ether3,ether5 vlan-ids=10
add bridge=bridge1 tagged=ether2 untagged=ether4 vlan-ids=20
/ip address
add address=192.168.56.102/24 interface=ether1 network=192.168.56.0
/ip dhcp-client
add disabled=yes interface=ether1 name=client1
/system identity
set name=CHR-SW
