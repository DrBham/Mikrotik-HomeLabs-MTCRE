# 2026-12-21 13:05:33 by RouterOS 7.23.8
#
/interface bridge
add comment=LAB07 name=br-l2
/interface ethernet
set [ find default-name=ether1 ] disable-running-check=no
set [ find default-name=ether2 ] disable-running-check=no
set [ find default-name=ether3 ] disable-running-check=no
set [ find default-name=ether4 ] disable-running-check=no
set [ find default-name=ether5 ] disable-running-check=no
set [ find default-name=ether6 ] disable-running-check=no
/interface eoip
add comment=LAB07 local-address=172.16.1.2 mac-address=00:00:5E:00:53:01 \
    name=eoip-to-branch remote-address=172.16.2.2 tunnel-id=10
/interface ipip
add allow-fast-path=no comment=LAB07 local-address=172.16.1.2 name=\
    ipip-to-branch remote-address=172.16.2.2
/interface bridge port
add bridge=br-l2 interface=ether4
add bridge=br-l2 interface=eoip-to-branch
/ip address
add address=192.168.56.101/24 comment=MGMT interface=ether1 network=\
    192.168.56.0
add address=172.16.1.2/30 comment=WAN interface=ether2 network=172.16.1.0
add address=192.168.10.1/24 comment=LAN interface=ether3 network=192.168.10.0
add address=10.10.10.1/30 comment=LAB07 interface=ipip-to-branch network=\
    10.10.10.0
/ip route
add disabled=no dst-address=0.0.0.0/0 gateway=172.16.1.1 routing-table=main
add comment=LAB07-BRANCH-LAN disabled=no dst-address=192.168.20.0/24 gateway=\
    10.10.10.2 routing-table=main
/system identity
set name=CHR-HQ
