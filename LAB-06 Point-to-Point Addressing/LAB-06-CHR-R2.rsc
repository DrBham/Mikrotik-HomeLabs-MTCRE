# 2026-12-20 05:25:21 by RouterOS 7.23.8
#
/interface ethernet
set [ find default-name=ether1 ] disable-running-check=no
set [ find default-name=ether2 ] disable-running-check=no
set [ find default-name=ether3 ] disable-running-check=no
set [ find default-name=ether4 ] disable-running-check=no
set [ find default-name=ether5 ] disable-running-check=no
set [ find default-name=ether6 ] disable-running-check=no
/ip address
add address=192.168.56.102/24 comment=MGMT interface=ether1 network=\
    192.168.56.0
add address=10.0.12.2/30 comment=to-R1 disabled=yes interface=ether2 network=\
    10.0.12.0
add address=10.0.23.1/30 comment=to-R3 disabled=yes interface=ether3 network=\
    10.0.23.0
add address=192.168.2.1/24 comment=LAN2 interface=ether4 network=192.168.2.0
add address=10.255.0.2 comment=p2p-R1 interface=ether2 network=10.255.0.1
add address=10.255.0.2 comment=p2p-R3 interface=ether3 network=10.255.0.3
add address=10.255.1.1/31 comment=test-31 interface=ether5 network=10.255.1.0
/ip route
add comment=LAN1-via-R1 disabled=yes dst-address=192.168.1.0/24 gateway=\
    10.0.12.1 routing-table=main
add comment=LAN3-via-R3 disabled=yes dst-address=192.168.3.0/24 gateway=\
    10.0.23.2 routing-table=main
add comment=LAB06-LAN1 disabled=no dst-address=192.168.1.0/24 gateway=\
    10.255.0.1 routing-table=main
add comment=LAB06-LAN3 disabled=no dst-address=192.168.3.0/24 gateway=\
    10.255.0.3 routing-table=main
/system identity
set name=CHR-R2
