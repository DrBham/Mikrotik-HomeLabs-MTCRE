# 2026-12-17 12:10:48 by RouterOS 7.23.8
# system id = <SYSTEM_ID>
#
/interface ethernet
set [ find default-name=ether1 ] disable-running-check=no
set [ find default-name=ether2 ] disable-running-check=no
set [ find default-name=ether3 ] disable-running-check=no
set [ find default-name=ether4 ] disable-running-check=no
set [ find default-name=ether5 ] disable-running-check=no
set [ find default-name=ether6 ] disable-running-check=no
/routing table
add disabled=no fib name=to-ISP-A
add disabled=no fib name=to-ISP-B
/ip address
add address=192.168.56.101/24 interface=ether1 network=192.168.56.0
add address=172.16.1.2/30 comment=ISP-A interface=ether2 network=172.16.1.0
add address=172.16.2.2/30 comment=ISP-B interface=ether3 network=172.16.2.0
add address=192.168.10.1/24 comment=LAN interface=ether4 network=192.168.10.0
/ip firewall mangle
add action=mark-routing chain=prerouting comment=PC2-mark-ISP-B disabled=yes \
    dst-address-type=!local in-interface=ether4 new-routing-mark=to-ISP-B \
    passthrough=no src-address=192.168.10.20
/ip firewall nat
add action=masquerade chain=srcnat comment=NAT-ISP-A out-interface=ether2
add action=masquerade chain=srcnat comment=NAT-ISP-B out-interface=ether3
/ip route
add check-gateway=ping comment=MAIN-default-ISP-A disabled=yes distance=1 \
    dst-address=0.0.0.0/0 gateway=172.16.1.1 routing-table=main scope=30 \
    target-scope=10
add comment=PBR-ISP-A disabled=no dst-address=0.0.0.0/0 gateway=172.16.1.1 \
    routing-table=to-ISP-A
add comment=PBR-ISP-B disabled=no dst-address=0.0.0.0/0 gateway=172.16.2.1 \
    routing-table=to-ISP-B
add comment=LAB05-CHECK-A-via-ISP-A disabled=no distance=1 dst-address=\
    198.51.100.1/32 gateway=172.16.1.1 routing-table=main scope=10 \
    target-scope=10
add comment=LAB05-CHECK-B-via-ISP-B disabled=no dst-address=198.51.100.2/32 \
    gateway=172.16.2.1 routing-table=main scope=10
add check-gateway=ping comment=LAB05-DEFAULT-via-CHECK-A disabled=no \
    distance=1 dst-address=0.0.0.0/0 gateway=198.51.100.1 routing-table=main \
    scope=30 target-scope=11
add check-gateway=ping comment=LAB05-DEFAULT-via-CHECK-B disabled=no \
    distance=2 dst-address=0.0.0.0/0 gateway=198.51.100.2 routing-table=main \
    scope=30 target-scope=11
/routing rule
add action=lookup-only-in-table comment=PC2-via-ISP-B disabled=yes \
    src-address=192.168.10.20/32 table=to-ISP-B
add action=lookup-only-in-table comment=PC1-via-ISP-A disabled=yes \
    src-address=192.168.10.10/32 table=to-ISP-A
/system identity
set name=CHR-EDGE
