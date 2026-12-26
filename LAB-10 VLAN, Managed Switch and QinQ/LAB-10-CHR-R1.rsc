# 2026-12-26 01:01:37 by RouterOS 7.23.8
# system id = <SOFTWARE_ID>
#
/interface ethernet
set [ find default-name=ether1 ] disable-running-check=no
set [ find default-name=ether2 ] disable-running-check=no
set [ find default-name=ether3 ] disable-running-check=no
set [ find default-name=ether4 ] disable-running-check=no
set [ find default-name=ether5 ] disable-running-check=no
set [ find default-name=ether6 ] disable-running-check=no
/interface vlan
add interface=ether2 name=vlan10 vlan-id=10
add interface=ether2 name=vlan20 vlan-id=20
/ip address
add address=192.168.56.101/24 comment=MGMT interface=ether1 network=\
    192.168.56.0
add address=10.0.12.1/30 comment=to-R2 disabled=yes interface=ether2 network=\
    10.0.12.0
add address=10.0.13.1/30 comment=to-R3 disabled=yes interface=ether3 network=\
    10.0.13.0
add address=192.168.1.1/24 comment=LAN1 interface=ether4 network=192.168.1.0
add address=10.0.13.1 comment=LAB02-link2 disabled=yes interface=ether5 \
    network=10.0.13.2
add address=10.255.0.1 comment=p2p-R2 interface=ether2 network=10.255.0.2
add address=10.255.1.0/31 comment=test-31 interface=ether5 network=10.255.1.0
add address=192.168.110.1/24 interface=vlan10 network=192.168.110.0
add address=192.168.120.1/24 interface=vlan20 network=192.168.120.0
/ip route
add comment=LAN2-via-R2 disabled=yes distance=1 dst-address=192.168.2.0/24 \
    gateway=10.0.12.2 routing-table=main scope=30 target-scope=10
add check-gateway=ping comment=LAN3-via-R3 disabled=yes distance=1 \
    dst-address=192.168.3.0/24 gateway=10.0.13.2 routing-table=main scope=30 \
    target-scope=10
add comment=SUMMARY-via-R2 disabled=yes dst-address=192.168.0.0/16 gateway=\
    10.0.12.2 routing-table=main
add comment=LAN3-backup-via-R2 disabled=yes distance=10 dst-address=\
    192.168.3.0/24 gateway=10.0.12.2 routing-table=main
add comment=LAB02-LAN3-via-R2 disabled=yes distance=1 dst-address=\
    192.168.3.0/24 gateway=10.0.12.2 routing-table=main
add comment=LAB06-LAN2 disabled=no dst-address=192.168.2.0/24 gateway=\
    10.255.0.2 routing-table=main
add comment=LAB06-LAN3 disabled=no distance=1 dst-address=192.168.3.0/24 \
    gateway=10.255.0.2 routing-table=main scope=30 target-scope=10
/system identity
set name=CHR-R1
