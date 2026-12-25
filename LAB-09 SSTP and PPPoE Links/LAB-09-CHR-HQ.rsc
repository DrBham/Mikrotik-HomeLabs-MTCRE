# 2026-12-25 11:37:57 by RouterOS 7.23.8
#
/interface pptp-server
add comment=LAB08 disabled=yes name=pptp-branch user=branch
/interface bridge
add comment=LAB07 name=br-l2
/interface sstp-server
add comment=LAB09 name=sstp-branch user=branch
/interface ethernet
set [ find default-name=ether1 ] disable-running-check=no
set [ find default-name=ether2 ] disable-running-check=no
set [ find default-name=ether3 ] disable-running-check=no
set [ find default-name=ether4 ] disable-running-check=no
set [ find default-name=ether5 ] disable-running-check=no
set [ find default-name=ether6 ] disable-running-check=no
/interface l2tp-server
add comment=LAB08 name=l2tp-branch user=branch
/interface pppoe-server
add comment=LAB09 name=pppoe-branch service=LAB-LINE user=branch-line
/interface eoip
add comment=LAB07 disabled=yes local-address=172.16.1.2 mac-address=\
    00:00:5E:00:53:01 name=eoip-to-branch remote-address=172.16.2.2 \
    tunnel-id=10
/interface ipip
add allow-fast-path=no comment=LAB07 disabled=yes local-address=172.16.1.2 \
    name=ipip-to-branch remote-address=172.16.2.2
/ppp profile
add comment=LAB08 local-address=10.20.20.1 name=S2S-PROFILE use-encryption=\
    required
add change-tcp-mss=yes comment=LAB09 local-address=10.20.30.1 name=PPPOE-LINK \
    use-encryption=no
/interface bridge port
add bridge=br-l2 disabled=yes interface=ether4
add bridge=br-l2 interface=eoip-to-branch
/interface l2tp-server server
set authentication=mschap2 default-profile=S2S-PROFILE enabled=yes use-ipsec=\
    required
/interface pppoe-server server
add authentication=mschap2 default-profile=PPPOE-LINK disabled=no interface=\
    ether4 one-session-per-host=yes service-name=LAB-LINE
/interface pptp-server server
# PPTP connections are considered unsafe, it is suggested to use a more modern VPN protocol instead
set authentication=mschap2 default-profile=S2S-PROFILE
/interface sstp-server server
set authentication=mschap2 certificate=HQ-SSTP default-profile=S2S-PROFILE \
    enabled=yes
/ip address
add address=192.168.56.101/24 comment=MGMT interface=ether1 network=\
    192.168.56.0
add address=172.16.1.2/30 comment=WAN interface=ether2 network=172.16.1.0
add address=192.168.10.1/24 comment=LAN interface=ether3 network=192.168.10.0
add address=10.10.10.1/30 comment=LAB07 interface=ipip-to-branch network=\
    10.10.10.0
/ip route
add disabled=no dst-address=0.0.0.0/0 gateway=172.16.1.1 routing-table=main
add comment=LAB07-BRANCH-LAN disabled=yes dst-address=192.168.20.0/24 \
    gateway=10.10.10.2 routing-table=main
add comment=LAB08-BRANCH-LAN disabled=yes distance=1 dst-address=\
    192.168.20.0/24 gateway=l2tp-branch routing-table=main scope=30 \
    target-scope=10
add comment=LAB09-via-PPPoE disabled=no distance=1 dst-address=\
    192.168.20.0/24 gateway=pppoe-branch routing-table=main
add comment=LAB09-via-SSTP disabled=no distance=2 dst-address=192.168.20.0/24 \
    gateway=sstp-branch routing-table=main
/ppp secret
add comment=LAB08 name=branch profile=S2S-PROFILE remote-address=10.20.20.2
add comment=LAB09 name=branch-line profile=PPPOE-LINK remote-address=\
    10.20.30.2 service=pppoe
/system identity
set name=CHR-HQ
