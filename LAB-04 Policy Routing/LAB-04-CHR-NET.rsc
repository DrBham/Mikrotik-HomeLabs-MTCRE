# 2026-12-16 15:44:06 by RouterOS 7.23.8
# system id = <SYSTEM_ID>
#
/interface bridge
add name=loopback
/interface ethernet
set [ find default-name=ether1 ] disable-running-check=no
set [ find default-name=ether2 ] disable-running-check=no
set [ find default-name=ether3 ] disable-running-check=no
set [ find default-name=ether4 ] disable-running-check=no
set [ find default-name=ether5 ] disable-running-check=no
set [ find default-name=ether6 ] disable-running-check=no
/ip address
add address=192.168.56.104/24 interface=ether1 network=192.168.56.0
add address=172.16.11.1/30 interface=ether2 network=172.16.11.0
add address=172.16.12.1/30 interface=ether3 network=172.16.12.0
add address=203.0.113.1 comment=SERVER interface=loopback network=203.0.113.1
add address=198.51.100.1 comment=CHECK-A interface=loopback network=\
    198.51.100.1
add address=198.51.100.2 comment=CHECK-B interface=loopback network=\
    198.51.100.2
/ip route
add disabled=no dst-address=172.16.1.0/30 gateway=172.16.11.2 routing-table=\
    main
add disabled=no distance=1 dst-address=172.16.2.0/30 gateway=172.16.12.2 \
    routing-table=main scope=30 target-scope=10
/system identity
set name=CHR-NET
