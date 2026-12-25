# 2026-12-25 11:38:09 by RouterOS 7.23.8
#
/interface pptp-client
add comment=LAB08 connect-to=172.16.1.2 name=pptp-to-hq user=branch
/interface bridge
add comment=LAB07 name=br-l2
/interface ethernet
set [ find default-name=ether1 ] disable-running-check=no
set [ find default-name=ether2 ] disable-running-check=no
set [ find default-name=ether3 ] disable-running-check=no
set [ find default-name=ether4 ] disable-running-check=no
set [ find default-name=ether5 ] disable-running-check=no
set [ find default-name=ether6 ] disable-running-check=no
/interface l2tp-client
add comment=LAB08 connect-to=172.16.1.2 name=l2tp-to-hq use-ipsec=yes user=\
    branch
/interface pppoe-client
add allow=mschap2 comment=LAB09 disabled=no interface=ether4 name=pppoe-to-hq \
    service-name=LAB-LINE user=branch-line
/interface eoip
add comment=LAB07 disabled=yes local-address=172.16.2.2 mac-address=\
    00:00:5E:00:53:02 name=eoip-to-hq remote-address=172.16.1.2 tunnel-id=10
/interface ipip
add allow-fast-path=no disabled=yes local-address=172.16.2.2 name=ipip-to-hq \
    remote-address=172.16.1.2
/interface sstp-client
add authentication=mschap2 comment=LAB09 connect-to=172.16.1.2 disabled=no \
    name=sstp-to-hq profile=default-encryption user=branch \
    verify-server-certificate=yes
/interface bridge port
add bridge=br-l2 disabled=yes interface=ether4
add bridge=br-l2 interface=eoip-to-hq
/ip address
add address=192.168.56.103/24 comment=MGMT interface=ether1 network=\
    192.168.56.0
add address=172.16.2.2/30 comment=WAN interface=ether2 network=172.16.2.0
add address=192.168.20.1/24 comment=LAN interface=ether3 network=192.168.20.0
add address=10.10.10.2/30 comment=LAB07 interface=ipip-to-hq network=\
    10.10.10.0
/ip route
add disabled=no dst-address=0.0.0.0/0 gateway=172.16.2.1 routing-table=main
add comment=LAB07-HQ-LAN disabled=yes dst-address=192.168.10.0/24 gateway=\
    10.10.10.1 routing-table=main
add comment=LAB08-HQ-LAN disabled=yes distance=1 dst-address=192.168.10.0/24 \
    gateway=l2tp-to-hq routing-table=main scope=30 target-scope=10
add comment=LAB09-via-PPPoE disabled=no distance=1 dst-address=\
    192.168.10.0/24 gateway=pppoe-to-hq routing-table=main scope=30 \
    target-scope=10
add comment=LAB09-via-SSTP disabled=no distance=2 dst-address=192.168.10.0/24 \
    gateway=sstp-to-hq routing-table=main scope=30 target-scope=10
/system identity
set name=CHR-BRANCH
