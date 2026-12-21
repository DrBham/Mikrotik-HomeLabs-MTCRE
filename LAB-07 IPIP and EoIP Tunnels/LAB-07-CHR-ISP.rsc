# 2026-12-21 12:55:11 by RouterOS 7.23.8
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
add address=172.16.1.1/30 comment=to-HQ interface=ether2 network=172.16.1.0
add address=172.16.2.1/30 comment=to-BRANCH interface=ether3 network=\
    172.16.2.0
/system identity
set name=CHR-ISP
