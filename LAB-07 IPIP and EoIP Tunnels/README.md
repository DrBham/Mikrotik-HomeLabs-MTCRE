# LAB-07 — IPIP and EoIP Tunnels

**Two offices joined across a provider that does not know their networks: one routed tunnel (IPIP) and one tunnel that stretches a LAN (EoIP).**

**Status:** Planned · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.21.5, VPCS, WinBox, Wireshark · **Evidence:** traced (commands written from the RouterOS 7 manual, not run yet)
**Skills:** MTCRE Module 3: what a VPN is, VPN types, site-to-site tunnels, IPIP, EoIP, tunnel MTU, IPsec secret on a tunnel

<!-- Add Topology.png from GNS3 after the lab run -->

## 📝 Plain summary

A provider carries traffic between public addresses only; it has no idea where a company's private office networks are. A **tunnel** wraps each private packet inside a packet between the two offices' public addresses, so the provider just delivers it. This lab builds two kinds: **IPIP**, which links the two office networks as separate subnets, and **EoIP**, which makes one LAN segment exist in both offices at once.

| Part | What is done | Expected result |
|---|---|---|
| A | HQ, ISP, BRANCH with public links only | PC1 cannot reach PC2: the ISP has no route to the LANs |
| B | IPIP tunnel and routes over it | PC1 ↔ PC2 works; Wireshark on the ISP link shows IP inside IP |
| C | Encrypt the IPIP tunnel with `ipsec-secret` | Same reachability; Wireshark shows ESP instead of inner IP |
| D | EoIP tunnel bridged with `ether4` on both sides | PC3 (HQ) and PC4 (BRANCH) share `192.168.50.0/24` and ping each other |

## 🗺️ Topology

This three-router network is reused in LAB-08 and LAB-09.

```text
  PC1 192.168.10.10            CHR-ISP                 PC2 192.168.20.10
     |              ether2 .1 /       \ ether3 .1          |
  ether3      172.16.1.0/30            172.16.2.0/30     ether3
  CHR-HQ ether2 .2 -----------/         \----------- .2 ether2 CHR-BRANCH
  ether4                                                 ether4
     |               ===== IPIP 10.10.10.0/30 =====         |
  PC3 192.168.50.10  ===== EoIP tunnel-id 10 =====   PC4 192.168.50.20
```

### Addressing

| Device | Interface | Address | Purpose |
|---|---|---|---|
| CHR-HQ | `ether1` | `192.168.56.101/24` | Management |
| CHR-HQ | `ether2` | `172.16.1.2/30` | Public link to ISP |
| CHR-HQ | `ether3` | `192.168.10.1/24` | HQ LAN |
| CHR-HQ | `ipip-to-branch` | `10.10.10.1/30` | IPIP tunnel |
| CHR-HQ | `br-l2` (`ether4` + `eoip-to-branch`) | none | Stretched LAN |
| CHR-ISP | `ether1` / `ether2` / `ether3` | `192.168.56.102/24` / `172.16.1.1/30` / `172.16.2.1/30` | Mgmt / HQ / BRANCH |
| CHR-BRANCH | `ether1` | `192.168.56.103/24` | Management |
| CHR-BRANCH | `ether2` | `172.16.2.2/30` | Public link to ISP |
| CHR-BRANCH | `ether3` | `192.168.20.1/24` | BRANCH LAN |
| CHR-BRANCH | `ipip-to-hq` | `10.10.10.2/30` | IPIP tunnel |
| CHR-BRANCH | `br-l2` (`ether4` + `eoip-to-hq`) | none | Stretched LAN |
| PC1 / PC2 | Ethernet | `192.168.10.10/24` gw `.1`, `192.168.20.10/24` gw `.1` | Office PCs |
| PC3 / PC4 | Ethernet | `192.168.50.10/24`, `192.168.50.20/24` | Stretched LAN PCs |

`172.16.x.x` plays the role of public addresses here.

## 📚 Theory

### What a VPN is

A **VPN** (Virtual Private Network) carries private traffic across a network you do not control as if it were your own link. Most VPNs work by **tunnelling**: each inner packet is put inside an outer packet addressed between the two tunnel ends. Some add encryption; some do not.

### VPN types covered in MTCRE

| Type | Layer carried | Encryption | Typical use | Lab |
|---|---|---|---|---|
| IPIP | Layer 3 (IP) | No (optional IPsec) | Router-to-router, low overhead | LAB-07 |
| EoIP | Layer 2 (Ethernet) | No (optional IPsec) | Stretch one LAN over two sites | LAB-07 |
| PPTP | Layer 3 over PPP | Weak (MPPE) | Legacy remote access | LAB-08 |
| L2TP | Layer 3 over PPP | Via IPsec | Remote access and site-to-site | LAB-08 |
| SSTP | Layer 3 over PPP over TLS | TLS | Works through firewalls on TCP 443 | LAB-09 |
| PPPoE | Layer 3 over PPP over Ethernet | No | Provider access, point-to-point links | LAB-09 |

### IPIP

IPIP (IP protocol 4, RFC 2003) puts an IP packet inside another IP packet: 20 extra bytes. The tunnel is an interface; you give it addresses and route through it like a cable. It carries only IP, so it cannot carry broadcasts or ARP; each site keeps its own subnet.

### EoIP

EoIP (MikroTik's Ethernet over IP, built on GRE, IP protocol 47) carries whole Ethernet frames. Added to a bridge with a LAN port, it makes the two LANs one broadcast domain: same subnet, ARP and broadcasts cross the tunnel. Both ends must use the same **tunnel-id**. The overhead is 42 bytes, so the tunnel's real MTU is below 1500; check `actual-mtu`.

### `ipsec-secret`

On IPIP, EoIP and GRE, RouterOS can build IPsec for the tunnel automatically when `ipsec-secret` is set on both ends. The outer packets become **ESP** (encrypted). Both ends need `local-address` set. The router turns off FastPath for the tunnel when IPsec is on.

### MTU

The **MTU** is the largest packet a link carries. Tunnel overhead takes room from it. Too-large packets get fragmented or dropped, which often shows up as "ping works, web pages hang". MSS clamping (LAB-09) is the usual fix for TCP.

## 🚀 Rebuild and verify

> Steps and expected results are `traced`: written from the RouterOS 7 manual, not yet run.

**You need:** three CHR routers, four VPCS, a Wireshark capture on the HQ–ISP link (right-click the link in GNS3 → Start capture).

1. Apply section 1.
   ✅ HQ `/ping 172.16.2.2` replies. PC1 `ping 192.168.20.10` fails (ISP returns "net unreachable" or times out).
2. Apply section 2 (IPIP).
   ✅ `/interface ipip print` shows `R`. PC1 ↔ PC2 ping works, `ttl=62`. Wireshark shows `172.16.1.2 → 172.16.2.2` with an inner `192.168.10.10 → 192.168.20.10`.
3. Apply section 3 (IPsec secret).
   ✅ `/ip ipsec active-peers print` shows the peer. Wireshark shows ESP, no readable inner IP.
4. Apply section 4 (EoIP).
   ✅ PC3 `ping 192.168.50.20` works. `/interface bridge host print` on HQ lists PC4's MAC on `eoip-to-branch`.
5. Check the tunnel MTU: `/interface eoip print detail` and `/interface ipip print detail`.
   ✅ `actual-mtu` below 1500.

**Reset:** remove the tunnel interfaces, their addresses, routes and the bridge by comment.

## 🔧 Configuration

### 1. Base network

```routeros
# CHR-ISP
/system identity set name=CHR-ISP
/ip address add address=192.168.56.102/24 interface=ether1
/ip address add address=172.16.1.1/30 interface=ether2 comment=to-HQ
/ip address add address=172.16.2.1/30 interface=ether3 comment=to-BRANCH

# CHR-HQ
/system identity set name=CHR-HQ
/ip address add address=192.168.56.101/24 interface=ether1
/ip address add address=172.16.1.2/30 interface=ether2 comment=WAN
/ip address add address=192.168.10.1/24 interface=ether3 comment=LAN
/ip route add dst-address=0.0.0.0/0 gateway=172.16.1.1

# CHR-BRANCH
/system identity set name=CHR-BRANCH
/ip address add address=192.168.56.103/24 interface=ether1
/ip address add address=172.16.2.2/30 interface=ether2 comment=WAN
/ip address add address=192.168.20.1/24 interface=ether3 comment=LAN
/ip route add dst-address=0.0.0.0/0 gateway=172.16.2.1
```

```text
PC1> ip 192.168.10.10/24 192.168.10.1
PC2> ip 192.168.20.10/24 192.168.20.1
PC1> ping 192.168.20.10
```

### 2. IPIP tunnel

```routeros
# CHR-HQ
/interface ipip add name=ipip-to-branch local-address=172.16.1.2 remote-address=172.16.2.2 comment=LAB07
/ip address add address=10.10.10.1/30 interface=ipip-to-branch comment=LAB07
/ip route add dst-address=192.168.20.0/24 gateway=10.10.10.2 comment=LAB07-BRANCH-LAN

# CHR-BRANCH
/interface ipip add name=ipip-to-hq local-address=172.16.2.2 remote-address=172.16.1.2 comment=LAB07
/ip address add address=10.10.10.2/30 interface=ipip-to-hq comment=LAB07
/ip route add dst-address=192.168.10.0/24 gateway=10.10.10.1 comment=LAB07-HQ-LAN

# Check
/interface ipip print detail
/ping 10.10.10.2 count=3
```

### 3. Encrypt the IPIP tunnel

```routeros
# CHR-HQ
/interface ipip set ipip-to-branch ipsec-secret=<IPSEC_SECRET>
# CHR-BRANCH
/interface ipip set ipip-to-hq ipsec-secret=<IPSEC_SECRET>

# Check
/ip ipsec active-peers print
/ip ipsec installed-sa print
```

Replace `<IPSEC_SECRET>` with your own value on both routers; never publish it in an export.

### 4. EoIP tunnel bridged with `ether4`

```routeros
# CHR-HQ
/interface eoip add name=eoip-to-branch local-address=172.16.1.2 remote-address=172.16.2.2 tunnel-id=10 comment=LAB07
/interface bridge add name=br-l2 comment=LAB07
/interface bridge port add bridge=br-l2 interface=ether4
/interface bridge port add bridge=br-l2 interface=eoip-to-branch

# CHR-BRANCH
/interface eoip add name=eoip-to-hq local-address=172.16.2.2 remote-address=172.16.1.2 tunnel-id=10 comment=LAB07
/interface bridge add name=br-l2 comment=LAB07
/interface bridge port add bridge=br-l2 interface=ether4
/interface bridge port add bridge=br-l2 interface=eoip-to-hq

# Check
/interface eoip print detail
/interface bridge host print where bridge=br-l2
```

```text
PC3> ip 192.168.50.10/24
PC4> ip 192.168.50.20/24
PC3> ping 192.168.50.20
```

## 📊 Results

To be filled after the lab run.

| Test | Expected | Recorded |
|---|---|---|
| PC1 → PC2 without tunnel | Fails | pending |
| PC1 → PC2 over IPIP | Replies, `ttl=62` | pending |
| Wireshark, IPIP without secret | Outer and inner IP headers visible | pending |
| Wireshark, IPIP with secret | ESP only | pending |
| PC3 → PC4 over EoIP | Replies, same subnet | pending |
| `actual-mtu` IPIP / EoIP | Below 1500 | pending |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Tunnel not running | `remote-address` unreachable | `/ping 172.16.2.2` from HQ; default route present |
| Tunnel running, LANs cannot talk | Route to the far LAN missing on one side | `/ip route print` on both routers |
| EoIP up but no traffic | `tunnel-id` differs | Same `tunnel-id` both ends |
| IPsec never establishes | Secret differs, or `local-address` empty | Set both; `/log print where topics~"ipsec"` |
| Ping works, larger transfers stall | MTU too big for the tunnel | Lower MTU or clamp MSS (LAB-09) |

## ⚠️ Limitations

- The "public" network is a private range on one CHR.
- IPIP and EoIP have no authentication without `ipsec-secret`; anyone who can send packets to the router can inject traffic into an open tunnel.

## 💡 Lessons learned

To be written after the lab run.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **VPN** | A private connection carried across a network you do not control. |
| **Tunnel** | Wrapping each packet inside another packet between two fixed endpoints. |
| **Site-to-site** | A tunnel joining two whole networks, router to router. |
| **IPIP** | IP packets carried inside IP packets. |
| **EoIP** | MikroTik's tunnel that carries Ethernet frames inside IP. |
| **GRE** | A standard tunnel protocol; EoIP is built on it. |
| **Bridge** | Joins interfaces into one Layer-2 network. |
| **Broadcast domain** | All devices that receive each other's broadcasts; one subnet. |
| **IPsec / ESP** | A standard for encrypting IP traffic / its encrypted packet format. |
| **MTU** | The largest packet size a link can carry. |
| **Layer 2 / Layer 3** | Ethernet frames and MAC addresses / IP packets and IP addresses. |
| **Wireshark** | A program that captures and shows packets on a link. |

## 🗂️ Files

| File | Content |
|---|---|
| `Topology.png` | GNS3 topology (after the run) |
| `LAB-07-HQ.rsc`, `LAB-07-ISP.rsc`, `LAB-07-BRANCH.rsc` | Router exports, secrets removed (after the run) |

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-06](../LAB-06%20Point-to-Point%20Addressing/) · Next: [LAB-08 — PPTP and L2TP Site-to-Site](../LAB-08%20PPTP%20and%20L2TP%20Site-to-Site/)
