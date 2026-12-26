# 2026-12-26 18:12:49 by RouterOS 7.25.2
# software id = <SOFTWARE_ID>
#
# model = RB941-2nD
# serial number = <SERIAL>
/interface wireless security-profiles
set [ find default=yes ] supplicant-identity=MikroTik
add authentication-types=wpa2-psk comment=MGMT mode=dynamic-keys name=MGMT \
    supplicant-identity=""
/ip dhcp-server network
add address=192.168.88.0/24 dns-server=192.168.88.1 gateway=192.168.88.1
add address=192.168.110.0/24 dns-server=192.168.110.1 gateway=192.168.110.1
add address=192.168.120.0/24 dns-server=192.168.120.1 gateway=192.168.120.1
/ip pool
add name=dhcp_pool1 ranges=192.168.88.2-192.168.88.254
add name=dhcp_pool2 ranges=192.168.110.192/29
add name=dhcp_pool3 ranges=192.168.120.100-192.168.120.199
add name=dhcp_pool4 ranges=192.168.110.100-192.168.110.199
/system clock
set time-zone-name=<TIME_ZONE>
/system identity
set name=hAP-lite
/interface bridge
add name=bridge1
/interface wireless
set [ find default-name=wlan1 ] band=2ghz-b/g/n disabled=no frequency=2437 \
    mode=ap-bridge security-profile=MGMT ssid=MTCRE-LAB
/interface vlan
add interface=bridge1 name=vlan10 vlan-id=10
add interface=bridge1 name=vlan20 vlan-id=20
/ip address
add address=192.168.88.1/24 interface=wlan1 network=192.168.88.0
add address=192.168.110.1/24 interface=vlan10 network=192.168.110.0
add address=192.168.120.1/24 interface=vlan20 network=192.168.120.0
/ip dhcp-client
add interface=ether1 name=client1
/ip dhcp-server
add address-pool=dhcp_pool1 interface=wlan1 name=dhcp1
add address-pool=dhcp_pool3 interface=vlan20 name=dhcp3
add address-pool=dhcp_pool4 interface=vlan10 name=dhcp2
/ip dns
set allow-remote-requests=yes
/ip firewall filter
add action=accept chain=input connection-state=established,related,untracked
add action=drop chain=input in-interface=ether1
add action=accept chain=forward connection-state=\
    established,related,untracked
add action=drop chain=forward in-interface=ether1
/ip firewall nat
add action=masquerade chain=srcnat out-interface=ether1
/interface ethernet switch vlan
add ports=ether3,switch1-cpu switch=switch1 vlan-id=10
add ports=ether4,switch1-cpu switch=switch1 vlan-id=20
/interface ethernet switch port
set ether3 default-vlan-id=10 vlan-header=always-strip vlan-mode=secure
set ether4 default-vlan-id=20 vlan-header=always-strip vlan-mode=secure
set switch1-cpu vlan-mode=secure
/interface bridge port
add bridge=bridge1 frame-types=admit-only-untagged-and-priority-tagged \
    interface=ether3 pvid=10
add bridge=bridge1 frame-types=admit-only-untagged-and-priority-tagged \
    interface=ether4 pvid=20
add bridge=bridge1 interface=ether2
/interface bridge vlan
# vlan-filtering is disabled
add bridge=bridge1 tagged=bridge1 untagged=ether3 vlan-ids=10
# vlan-filtering is disabled
add bridge=bridge1 tagged=bridge1 untagged=ether4 vlan-ids=20
