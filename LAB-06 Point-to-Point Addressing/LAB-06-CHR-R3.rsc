# 2026-12-20 05:25:39 by RouterOS 7.23.8
#
/interface ethernet
set [ find default-name=ether1 ] disable-running-check=no
set [ find default-name=ether2 ] disable-running-check=no
set [ find default-name=ether3 ] disable-running-check=no
set [ find default-name=ether4 ] disable-running-check=no
set [ find default-name=ether5 ] disable-running-check=no
set [ find default-name=ether6 ] disable-running-check=no
/ip address
add address=192.168.56.103/24 comment=MGMT interface=ether1 network=\
    192.168.56.0
add address=10.0.13.2/30 comment=to-R1 disabled=yes interface=ether2 network=\
    10.0.13.0
add address=10.0.23.2/30 comment=to-R2 disabled=yes interface=ether3 network=\
    10.0.23.0
add address=192.168.3.1/24 comment=LAN3 interface=ether4 network=192.168.3.0
add address=192.168.3.2/24 comment=LAB02-test disabled=yes interface=ether4 \
    network=192.168.3.0
add address=192.168.3.3/24 comment=LAB02-test disabled=yes interface=ether4 \
    network=192.168.3.0
add address=192.168.3.4/24 comment=LAB02-test disabled=yes interface=ether4 \
    network=192.168.3.0
add address=192.168.3.5/24 comment=LAB02-test disabled=yes interface=ether4 \
    network=192.168.3.0
add address=10.0.13.2 comment=LAB02-link2 disabled=yes interface=ether5 \
    network=10.0.13.1
add address=10.255.0.3 comment=p2p-R2 interface=ether2 network=10.255.0.2
/ip route
add comment=LAN1-via-R1 disabled=yes dst-address=192.168.1.0/24 gateway=\
    10.0.13.1 routing-table=main
add comment=LAN2-via-R2 disabled=yes dst-address=192.168.2.0/24 gateway=\
    10.0.23.1 routing-table=main
add comment=LAN1-backup-via-R2 disabled=yes distance=10 dst-address=\
    192.168.1.0/24 gateway=10.0.23.1 routing-table=main scope=30 \
    target-scope=10
add comment=LAB06-LAN1 disabled=no dst-address=192.168.1.0/24 gateway=\
    10.255.0.2 routing-table=main
add comment=LAB06-LAN2 disabled=no dst-address=192.168.2.0/24 gateway=\
    10.255.0.2 routing-table=main
/system identity
set name=CHR-R3
