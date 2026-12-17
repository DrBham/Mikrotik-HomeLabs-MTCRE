# 2026-12-17 12:11:25 by RouterOS 7.23.8
# system id = <SYSTEM_ID>
#
/interface ethernet
set [ find default-name=ether1 ] disable-running-check=no
set [ find default-name=ether2 ] disable-running-check=no
set [ find default-name=ether3 ] disable-running-check=no
set [ find default-name=ether4 ] disable-running-check=no
set [ find default-name=ether5 ] disable-running-check=no
set [ find default-name=ether6 ] disable-running-check=no
/ip address
add address=192.168.56.103/24 interface=ether1 network=192.168.56.0
add address=172.16.2.1/30 interface=ether2 network=172.16.2.0
add address=172.16.12.2/30 interface=ether3 network=172.16.12.0
/ip route
add disabled=no dst-address=0.0.0.0/0 gateway=172.16.12.1 routing-table=main
/system identity
set name=CHR-ISP-B
