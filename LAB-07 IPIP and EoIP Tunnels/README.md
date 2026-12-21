# LAB-07 — IPIP and EoIP Tunnels

**Two offices joined across a provider that does not know their networks: one routed tunnel (IPIP), the same tunnel encrypted with IPsec, and one tunnel that stretches a LAN (EoIP).**

**Status:** Completed · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.23.8, VPCS, WinBox 4, Wireshark · **Evidence:** recorded (2026-12-21): every part below was run and captured
**Skills:** MTCRE Module 3: what a VPN is, VPN types, site-to-site tunnels, IPIP, EoIP, tunnel MTU, IPsec secret on a tunnel

## 📝 Plain summary

A provider carries traffic between public addresses only; it has no idea where a company's private office networks are. A **tunnel** wraps each private packet inside a packet between the two offices' public addresses, so the provider just delivers it. This lab builds two kinds: **IPIP**, which links the two office networks as separate subnets, and **EoIP**, which makes one LAN segment exist in both offices at once. In between, the IPIP tunnel gets encrypted with one shared secret.

| Part | What is done | Recorded result |
|---|---|---|
| A | HQ, ISP, BRANCH with public links only | HQ reaches BRANCH's public address; PC1 cannot reach PC2 (5 timeouts) |
| B | IPIP tunnel and routes over it | Tunnel running, MTU 1480; Wireshark shows each ping as IP inside IP, 118 bytes |
| C | `ipsec-secret` on the IPIP tunnel | IPsec peer `established`; Wireshark shows only ESP; PC1 → PC2 replies with `ttl=62`; MTU 1438 |
| D | EoIP tunnel bridged with `ether4` on both sides | PC3 and PC4 share `192.168.50.0/24`, ping with `ttl=64`; each bridge learns the far PC on the tunnel; MTU 1458 |

## 🗺️ Topology

![LAB-07 GNS3 topology: CHR-HQ and CHR-BRANCH both connect to CHR-ISP; PC1 and PC3 sit behind HQ, PC2 and PC4 behind BRANCH](<Topology.png>)

The tunnels run between HQ and BRANCH across CHR-ISP: IPIP uses `10.10.10.0/30`, and EoIP (tunnel ID 10) joins PC3 and PC4 in `192.168.50.0/24`. This GNS3 project is shared with LAB-08.

### Addressing

| Device | Interface | Address | Purpose |
|---|---|---|---|
| CHR-HQ | `ether1` | `192.168.56.101/24` | Management |
| CHR-HQ | `ether2` | `172.16.1.2/30` | Public link to ISP |
| CHR-HQ | `ether3` | `192.168.10.1/24` | HQ LAN (PC1) |
| CHR-HQ | `ipip-to-branch` | `10.10.10.1/30` | IPIP tunnel |
| CHR-HQ | `br-l2` (`ether4` + `eoip-to-branch`) | none | Stretched LAN (PC3) |
| CHR-ISP | `ether1` / `ether2` / `ether3` | `192.168.56.102/24` / `172.16.1.1/30` / `172.16.2.1/30` | Management / to HQ / to BRANCH |
| CHR-BRANCH | `ether1` | `192.168.56.103/24` | Management |
| CHR-BRANCH | `ether2` | `172.16.2.2/30` | Public link to ISP |
| CHR-BRANCH | `ether3` | `192.168.20.1/24` | BRANCH LAN (PC2) |
| CHR-BRANCH | `ipip-to-hq` | `10.10.10.2/30` | IPIP tunnel |
| CHR-BRANCH | `br-l2` (`ether4` + `eoip-to-hq`) | none | Stretched LAN (PC4) |
| PC1 / PC2 | Ethernet | `192.168.10.10/24` gw `.1`, `192.168.20.10/24` gw `.1` | Office PCs |
| PC3 / PC4 | Ethernet | `192.168.50.10/24`, `192.168.50.20/24`, no gateway | Stretched LAN PCs |

`172.16.x.x` plays the role of public addresses here.

## 📚 Theory

The ideas each step needs are explained inside that step in [Rebuild and verify](#-rebuild-and-verify). This section holds the overview and the reference tables.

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

### The three captures side by side

All three were taken on the CHR-ISP ↔ CHR-HQ cable while a PC was pinging.

| Layer, outside to inside | IPIP (Part B) | IPIP + IPsec (Part C) | EoIP (Part D) |
|---|---|---|---|
| Ethernet between ISP and HQ | yes | yes | yes |
| Outer IP `172.16.x.x`, protocol number | 4 (IP in IP) | 50 (ESP) | 47 (GRE) |
| Tunnel header | none | ESP, with an SPI number | GRE, with the tunnel ID |
| Inner Ethernet with the PC MAC addresses | none | encrypted | readable |
| Inner IP `192.168.x.x` and the ping | readable | encrypted | readable |
| Size of one ping on the wire | 118 bytes | 166 bytes | 140 bytes |
| Tunnel overhead, from `actual-mtu` | 20 bytes (1480) | about 62 bytes (1438) | 42 bytes (1458) |

### Flags and symbols in the screenshots

| Text | Where | Meaning |
|---|---|---|
| `DAC` | Routes | Dynamic, active, connected: made by the router from its own address |
| `AS` | Routes | Active, static: typed by hand and in use |
| `DUCI` | Routes | Dynamic, unreachable, connected, inactive: the tunnel address exists, but the tunnel is not running yet |
| `USI` / `UNREACHABLE STATIC INACTIVE` | Routes, route dialog | Static route whose gateway cannot be reached; it becomes `AS` once the tunnel runs |
| `R` / `RUNNING` | Interfaces, Bridge | Running: the interface is up. On a tunnel this means keepalives are answered |
| `00:00:10,10` | Keepalive column | Send a keepalive every 10 seconds; declare the tunnel down after 10 unanswered ones |
| Actual MTU | Interface dialog | The largest packet the interface really carries after tunnel overhead |
| L2 MTU `65535` | Tunnel dialog | Largest frame the tunnel accepts before RouterOS fragments the outer packet; fixed on IPIP and EoIP |
| `D`, `DL` | Bridge Hosts | Dynamic: learned from traffic. `L` = local: an address of this router itself |
| `DA` | IPsec Policies | Dynamic, active: made by RouterOS for the tunnel and in use |
| `*T` | IPsec Policies | The default policy template; not used here |
| `D` | IPsec Peers | Dynamic peer made by RouterOS from `ipsec-secret` |
| `established` | IPsec Active Peers | Both routers agreed on keys; encrypted traffic can flow |
| `responder` | IPsec Active Peers | This router answered the negotiation; the other side started it |
| `ttl=62`, `ttl=64` | PC ping | Two routers on the way back / no router at all; the PC starts at 64 and each router takes 1 |

## 🚀 Rebuild and verify

> Run on 2026-12-21 and captured in the screenshots shown (`recorded`). The steps use WinBox; the same settings as commands are in [Configuration](#-configuration).

**You need:** three CHR VMs, built as in [LAB-00](../LAB-00%20GNS3%20and%20VirtualBox%20Setup/) and named `MTCRE-CHR-HQ`, `MTCRE-CHR-ISP` and `MTCRE-CHR-BRANCH` in VirtualBox (the GNS3 nodes are `CHR-HQ`, `CHR-ISP` and `CHR-BRANCH`), the ready-made GNS3 canvas [`GNS3/LAB-07-08-MTCRE/LAB-07-08-MTCRE.gns3`](../GNS3/LAB-07-08-MTCRE/LAB-07-08-MTCRE.gns3), WinBox, and Wireshark for the link captures (right-click a link in GNS3 → **Start capture**).

### Before you start

1. **Name each router.** System → Identity: `CHR-HQ`, `CHR-ISP`, `CHR-BRANCH`. The name shows in WinBox and in the terminal prompt, so every screenshot tells which router it is.

   | CHR-HQ | CHR-ISP | CHR-BRANCH |
   |---|---|---|
   | ![Identity CHR-HQ](<HQ - Identity.png>) | ![Identity CHR-ISP](<ISP - Identity.png>) | ![Identity CHR-BRANCH](<BRANCH - Identity.png>) |

2. **Give each router its management address.** IP → Addresses → **New**, Interface `ether1`, Comment `MGMT`: HQ `192.168.56.101/24`, ISP `.102/24`, BRANCH `.103/24`. Type the `/24`: without it RouterOS stores a `/32` and the router cannot reach the rest of the management network. If a `D` (dynamic) address is listed too, a DHCP client is running on `ether1`: remove it in IP → DHCP Client so the address stays fixed.

   | CHR-HQ | CHR-ISP | CHR-BRANCH |
   |---|---|---|
   | ![HQ management address 192.168.56.101/24 on ether1](<HQ - Management Address.png>) | ![ISP management address 192.168.56.102/24 on ether1](<ISP - Management Address.png>) | ![BRANCH management address 192.168.56.103/24 on ether1](<BRANCH - Management Address.png>) |

3. **Save a restore point** on each router, in New Terminal. The backup file is what the reset loads; the export is the readable copy.

   ```routeros
   /system backup save name=before-LAB-07-CHR-HQ
   /export file=before-LAB-07-CHR-HQ
   ```

   | CHR-HQ | CHR-ISP | CHR-BRANCH |
   |---|---|---|
   | ![CHR-HQ backup and export before LAB-07](<HQ - Restore Point.png>) | ![CHR-ISP backup and export before LAB-07](<ISP - Restore Point.png>) | ![CHR-BRANCH backup and export before LAB-07](<BRANCH - Restore Point.png>) |

### Part A: the base network, no tunnel yet

The ISP router plays the internet. It knows only the two public links. It has no route to `192.168.10.0/24` or `192.168.20.0/24`, just as a real provider never routes a customer's private addresses. Part A shows the problem the tunnels solve.

1. **Give the ISP its two public links.** On CHR-ISP: IP → Addresses → **New**.

   | Address | Interface | Comment |
   |---|---|---|
   | `172.16.1.1/30` | `ether2` | `to-HQ` |
   | `172.16.2.1/30` | `ether3` | `to-BRANCH` |

   | To HQ | To BRANCH |
   |---|---|
   | ![ISP address 172.16.1.1/30 on ether2, comment to-HQ](<ISP - Address to HQ.png>) | ![ISP address 172.16.2.1/30 on ether3, comment to-BRANCH](<ISP - Address to BRANCH.png>) |

   ✅ IP → Routes shows only connected (`DAC`) routes: the two `/30` links and management. Nothing for the office LANs.

   | Addresses | Routes |
   |---|---|
   | ![ISP addresses: 172.16.1.1/30, 172.16.2.1/30 and management](<ISP - Addresses.png>) | ![ISP routes: DAC 172.16.1.0/30 on ether2, 172.16.2.0/30 on ether3, management](<ISP - Routes.png>) |

2. **Give HQ and BRANCH a WAN address, a LAN address and a default route.** The default route `0.0.0.0/0` means "anything I do not know, send to the ISP". Each office router needs only this one route to reach the provider.

   | Setting | CHR-HQ | CHR-BRANCH |
   |---|---|---|
   | WAN: IP → Addresses, Comment `WAN` | `172.16.1.2/30` on `ether2` | `172.16.2.2/30` on `ether2` |
   | LAN: IP → Addresses, Comment `LAN` | `192.168.10.1/24` on `ether3` | `192.168.20.1/24` on `ether3` |
   | Default route: IP → Routes → **New** | Dst. `0.0.0.0/0`, Gateway `172.16.1.1` | Dst. `0.0.0.0/0`, Gateway `172.16.2.1` |

   Type the `/24` on the LAN address. Without it the router stores `192.168.10.1/32`, has no route to its own LAN, and sends the replies for its PCs out to the ISP.

   | Router | WAN | LAN | Default route |
   |---|---|---|---|
   | CHR-HQ | ![HQ WAN address 172.16.1.2/30 on ether2](<HQ - WAN Address.png>) | ![HQ LAN address 192.168.10.1/24 on ether3](<HQ - LAN Address.png>) | ![HQ default route 0.0.0.0/0 via 172.16.1.1, active static](<HQ - Default Route.png>) |
   | CHR-BRANCH | ![BRANCH WAN address 172.16.2.2/30 on ether2](<BRANCH - WAN Address.png>) | ![BRANCH LAN address 192.168.20.1/24 on ether3](<BRANCH - LAN Address.png>) | ![BRANCH default route 0.0.0.0/0 via 172.16.2.1, active static](<BRANCH - Default Route.png>) |

   ✅ The default route is `AS` and the LAN shows as a `/24` network.

   | CHR-BRANCH routes |
   |---|
   | ![BRANCH routes: AS 0.0.0.0/0 via 172.16.2.1, DAC 172.16.2.0/30, 192.168.20.0/24, management](<BRANCH - Routes.png>) |

3. **Set PC1 and PC2**, in each PC's console. `save` keeps the address after a restart.

   | PC1 | PC2 |
   |---|---|
   | ![PC1 set to 192.168.10.10/24, gateway 192.168.10.1, saved](<PC1 - Address.png>) | ![PC2 set to 192.168.20.10/24, gateway 192.168.20.1, saved](<PC2 - Address.png>) |

4. **Test the public path and the private path.** On HQ: Tools → Ping to `172.16.2.2`. On PC1: `ping 192.168.20.10`.

   ✅ HQ reaches BRANCH's public address: 5 of 5, `TTL 63` (BRANCH starts at 64, the ISP takes 1).
   ✅ PC1 gets 5 timeouts. The packet reaches the ISP, which has no route to `192.168.20.0/24` and drops it. An error reply could not come back either: the ISP has no route to `192.168.10.0/24`.

   | HQ → BRANCH public address | PC1 → PC2 |
   |---|---|
   | ![HQ ping to 172.16.2.2: 5 of 5 received, TTL 63](<HQ - Ping BRANCH WAN.png>) | ![PC1 ping to 192.168.20.10: five timeouts](<PC1 - Ping PC2 Without Tunnel.png>) |

### Part B: IPIP tunnel

**How IPIP works.** IPIP (RFC 2003) puts the whole private packet inside a second IP header addressed from HQ's public address to BRANCH's. The provider reads only that outer header, so it delivers the packet. BRANCH removes the outer header and routes the original packet to PC2 as usual. The outer header has protocol number 4, which tells BRANCH "inside is another IP packet".

```text
Original packet from PC1:
[ IP 192.168.10.10 → 192.168.20.10 | ICMP ping ]

After HQ wraps it:
[ IP 172.16.1.2 → 172.16.2.2, protocol 4 | IP 192.168.10.10 → 192.168.20.10 | ICMP ping ]
  outer header, 20 bytes                    the original packet, unchanged
```

For the routing table the tunnel is a plain interface, like a cable to BRANCH: it gets an address and routes point into it. IPIP carries only IP, not Ethernet, so ARP and broadcasts do not cross it. Each office keeps its own subnet.

1. **Create the tunnel interface on both routers.** Interfaces → **IP Tunnel** tab → **New**. Local Address is this router's public address; Remote Address is the other office's. Leave Keepalive at `10s,10`: without keepalive the tunnel stays "running" even when the far end is dead.

   | Field | CHR-HQ | CHR-BRANCH |
   |---|---|---|
   | Name | `ipip-to-branch` | `ipip-to-hq` |
   | Local Address | `172.16.1.2` | `172.16.2.2` |
   | Remote Address | `172.16.2.2` | `172.16.1.2` |
   | Comment | `LAB07` | `LAB07` |

   | CHR-HQ | CHR-BRANCH |
   |---|---|
   | ![HQ IP tunnel ipip-to-branch, local 172.16.1.2, remote 172.16.2.2, actual MTU 1480](<HQ - IPIP Interface.png>) | ![BRANCH IP tunnel ipip-to-hq, local 172.16.2.2, remote 172.16.1.2, actual MTU 1480](<BRANCH - IPIP Interface.png>) |

   ✅ Once both ends exist and answer each other's keepalives, both tunnels show `R`. Actual MTU is `1480`: the 1500-byte link minus the 20-byte outer header.

   | CHR-HQ | CHR-BRANCH |
   |---|---|
   | ![HQ IP Tunnel list: ipip-to-branch running, MTU 1480, keepalive 00:00:10,10](<HQ - IPIP Running.png>) | ![BRANCH IP Tunnel list: ipip-to-hq running, MTU 1480, keepalive 00:00:10,10](<BRANCH - IPIP Running.png>) |

2. **Number the tunnel.** IP → Addresses → **New**: HQ `10.10.10.1/30` on `ipip-to-branch`, BRANCH `10.10.10.2/30` on `ipip-to-hq`, Comment `LAB07`. This gives each end an address the other can use as a gateway.

   | CHR-HQ | CHR-BRANCH |
   |---|---|
   | ![HQ address 10.10.10.1/30 on ipip-to-branch](<HQ - Tunnel Address.png>) | ![BRANCH address 10.10.10.2/30 on ipip-to-hq](<BRANCH - Tunnel Address.png>) |

   ✅ HQ now has four addresses: tunnel, WAN, LAN (`/24`) and management.

   ![HQ addresses: 10.10.10.1/30 on ipip-to-branch, 172.16.1.2/30 on ether2, 192.168.10.1/24 on ether3, management on ether1](<HQ - Addresses.png>)

3. **Route each far LAN through the tunnel.** IP → Routes → **New**. Both directions are needed: a ping that reaches PC2 is useless if BRANCH sends the reply to the ISP.

   | Router | Dst. Address | Gateway | Comment |
   |---|---|---|---|
   | CHR-HQ | `192.168.20.0/24` | `10.10.10.2` | `LAB07-BRANCH-LAN` |
   | CHR-BRANCH | `192.168.10.0/24` | `10.10.10.1` | `LAB07-HQ-LAN` |

   | CHR-HQ, before BRANCH's tunnel was up | CHR-BRANCH |
   |---|---|
   | ![HQ route 192.168.20.0/24 via 10.10.10.2, shown unreachable and inactive because the tunnel was not running yet](<HQ - Route to BRANCH LAN.png>) | ![BRANCH route 192.168.10.0/24 via 10.10.10.1, active static](<BRANCH - Route to HQ LAN.png>) |

   The HQ route was added while the BRANCH end did not exist yet, so the tunnel was down and the route showed `UNREACHABLE STATIC INACTIVE`. It turns `AS` by itself once the tunnel runs.

   ✅ Both routers have the far LAN as `AS` via the tunnel address, next to the connected `10.10.10.0/30`.

   | CHR-HQ | CHR-BRANCH |
   |---|---|
   | ![HQ routes: AS 192.168.20.0/24 via 10.10.10.2, DAC 10.10.10.0/30 on ipip-to-branch](<HQ - Routes over IPIP.png>) | ![BRANCH routes: AS 192.168.10.0/24 via 10.10.10.1, DAC 10.10.10.0/30 on ipip-to-hq](<BRANCH - Routes over IPIP.png>) |

4. **Ping and capture.** In GNS3, right-click the CHR-ISP ↔ CHR-HQ link → **Start capture**. On PC1: `ping 192.168.20.10`.

   ✅ Every request and reply crosses the provider link as a 118-byte packet: 98 bytes of original frame plus the 20-byte outer header. The ISP link carries the PC addresses `192.168.10.10` and `192.168.20.10` although the ISP has no route to either. The two small `IPv4` packets (54 and 34 bytes) between `172.16.2.2` and `172.16.1.2` are IPIP keepalives.

   ![Wireshark on the ISP-HQ link: five ICMP echo requests and replies between 192.168.10.10 and 192.168.20.10, each 118 bytes, plus two IPv4 keepalive packets between 172.16.2.2 and 172.16.1.2](<Wireshark - IPIP Ping.png>)

   One request from the capture file, read with `tshark -V`. Two IP headers, the outer one with protocol 4:

   ```text
   Frame 25: 118 bytes on wire
   Ethernet II, Src: <HQ ether2 MAC>, Dst: <ISP ether2 MAC>
   Internet Protocol Version 4, Src: 172.16.1.2, Dst: 172.16.2.2
       Total Length: 104   Time to Live: 255   Protocol: IPv4 (4)
   Internet Protocol Version 4, Src: 192.168.10.10, Dst: 192.168.20.10
       Total Length: 84    Time to Live: 63    Protocol: ICMP (1)
   Internet Control Message Protocol
   ```

   The inner TTL is 63: only HQ has handled the original packet so far. The ISP lowers only the outer TTL, so PC1 sees `ttl=62` on the reply: HQ and BRANCH, never the ISP.

### Part C: encrypt the IPIP tunnel with IPsec

**Why.** Part B's capture shows the weakness: anyone on the provider path can read the PC addresses and the data, and could inject packets into the tunnel. **IPsec** protects IP packets. Its **ESP** format (protocol 50) encrypts the payload and adds a check value, so a changed packet is dropped.

**What `ipsec-secret` does.** The secret is a pre-shared key, typed the same on both routers. From it the two routers negotiate (IKE) the real encryption keys. RouterOS then builds the IPsec setup itself: a dynamic peer to the remote address and a dynamic transport-mode policy that says "encrypt protocol 4 between `172.16.1.2` and `172.16.2.2`". Transport mode keeps the outer addresses visible and encrypts what follows:

```text
[ IP 172.16.1.2 → 172.16.2.2, protocol 50 | ESP header | ███ IPIP header + original packet, encrypted ███ | ESP trailer and check value ]
```

**Why Fast Path goes off first.** Fast Path is a RouterOS shortcut that forwards packets with as little processing as possible. Encryption needs the full path, so the manual requires `allow-fast-path=no` before the secret is set; otherwise RouterOS refuses with `cannot enable fastpath together with ipsec yet` ([manual: IPIP CLI reference](https://manual.mikrotik.com/docs/cli-reference/interface/ipip/)).

1. **Turn off Allow Fast Path, then set the secret, on both tunnels.** Open the tunnel in Interfaces → IP Tunnel. Untick **Allow Fast Path** → **Apply**. Then type the **IPsec Secret** → **OK**. Use the same secret on both routers and never reuse a real password. The secret is covered in the screenshots.

   | CHR-HQ: Fast Path off | CHR-BRANCH: Fast Path off and secret |
   |---|---|
   | ![HQ ipip-to-branch with Allow Fast Path unticked](<HQ - Fast Path Off.png>) | ![BRANCH ipip-to-hq with Allow Fast Path unticked and the IPsec secret typed, value covered](<BRANCH - IPsec Secret.png>) |

   ✅ Actual MTU drops from 1480 to 1438 on both tunnels: ESP adds its header, padding and check value, about 42 bytes more.

   | CHR-HQ | CHR-BRANCH |
   |---|---|
   | ![HQ ipip-to-branch with secret set, actual MTU 1438](<HQ - IPIP MTU with IPsec.png>) | ![BRANCH ipip-to-hq with secret set, actual MTU 1438](<BRANCH - IPIP MTU with IPsec.png>) |

2. **Look at what RouterOS built.** IP → IPsec, tabs **Policies** and **Active Peers**.

   ✅ Policies: one `DA` policy per router for protocol 4 between the two public addresses, action `encrypt`, level `require` (unencrypted tunnel packets are refused).

   | CHR-HQ | CHR-BRANCH |
   |---|---|
   | ![HQ IPsec policy DA ipip-to-branch, 172.16.1.2 to 172.16.2.2, protocol 4, encrypt, require](<HQ - IPsec Policies.png>) | ![BRANCH IPsec policy DA ipip-to-hq, 172.16.2.2 to 172.16.1.2, protocol 4, encrypt, require](<BRANCH - IPsec Policies.png>) |

   ✅ Active Peers: state `established` on both routers. HQ is the `responder`: BRANCH started the negotiation.

   | CHR-HQ | CHR-BRANCH |
   |---|---|
   | ![HQ IPsec active peer ipip-to-branch, established, responder](<HQ - IPsec Active Peers.png>) | ![BRANCH IPsec active peer ipip-to-hq, established](<BRANCH - IPsec Active Peers.png>) |

3. **Ping and capture again.** Start a new live capture on the ISP ↔ HQ link. On PC1: `ping 192.168.20.10`.

   ✅ PC1 still gets replies with `ttl=62`: encryption does not change the path.

   ![PC1 ping to 192.168.20.10: five replies, ttl=62](<PC1 - Ping PC2 over IPIP IPsec.png>)

   ✅ The capture shows only `ESP` (166 bytes per ping) and `IKE` (134 bytes, the routers keeping their keys alive) between `172.16.1.2` and `172.16.2.2`. No `192.168.x.x` address is readable any more. Each direction has its own SPI, the number that names the key in use.

   ![Wireshark on the ISP-HQ link: ESP packets of 166 bytes with two SPI values and IKE Informational packets between 172.16.1.2 and 172.16.2.2](<Wireshark - ESP Packets.png>)

   ```text
   Internet Protocol Version 4, Src: 172.16.2.2, Dst: 172.16.1.2
       Protocol: ESP (50)
   Encapsulating Security Payload
       ESP SPI: <number>   ESP Sequence: <number>
       (nothing more can be decoded: the rest is encrypted)
   ```

### Part D: EoIP tunnel and bridge

**How EoIP works.** EoIP (Ethernet over IP) is MikroTik's tunnel for whole **Ethernet frames**, MAC addresses included. It is built on **GRE** (Generic Routing Encapsulation, protocol 47), a standard tunnel header. Because frames cross, ARP and broadcasts cross too: the two sites become one LAN.

```text
[ IP 172.16.1.2 → 172.16.2.2, protocol 47 | GRE, tunnel ID 10 | Ethernet PC3 MAC → PC4 MAC | IP 192.168.50.10 → .20 | ICMP ]
  20 bytes                                  8 bytes              14 bytes
```

The overhead is 20 + 8 + 14 = 42 bytes, so the tunnel MTU is 1500 − 42 = 1458.

| | IPIP | EoIP |
|---|---|---|
| Carries | IP packets (Layer 3) | Ethernet frames (Layer 2) |
| Subnets at the two sites | Different; routes needed | The same; no routes |
| ARP and broadcasts | Stay local | Cross the tunnel |
| Tunnel interface gets an IP | Yes | No; it joins a bridge |

**Tunnel ID.** One router may run several EoIP tunnels to the same remote address. The tunnel ID in the GRE header tells them apart, and both ends must use the same number; frames with another ID are dropped.

1. **Create the EoIP tunnel on both routers.** Interfaces → **EoIP Tunnel** tab → **New**. RouterOS generates a MAC address for the tunnel interface (covered in the screenshots).

   | Field | CHR-HQ | CHR-BRANCH |
   |---|---|---|
   | Name | `eoip-to-branch` | `eoip-to-hq` |
   | Local Address | `172.16.1.2` | `172.16.2.2` |
   | Remote Address | `172.16.2.2` | `172.16.1.2` |
   | Tunnel ID | `10` | `10` |
   | Comment | `LAB07` | `LAB07` |

   | CHR-HQ | CHR-BRANCH |
   |---|---|
   | ![HQ EoIP tunnel eoip-to-branch, local 172.16.1.2, remote 172.16.2.2, tunnel ID 10, MAC covered](<HQ - EoIP Interface.png>) | ![BRANCH EoIP tunnel eoip-to-hq, local 172.16.2.2, remote 172.16.1.2, tunnel ID 10, MAC covered](<BRANCH - EoIP Interface.png>) |

   ✅ Actual MTU `1458`, Tunnel ID `10`, keepalive `00:00:10,10` on both sides.

   | CHR-HQ | CHR-BRANCH |
   |---|---|
   | ![HQ EoIP Tunnel list: eoip-to-branch, MTU 1458, remote 172.16.2.2, tunnel ID 10](<HQ - EoIP Tunnel List.png>) | ![BRANCH EoIP Tunnel list: eoip-to-hq, MTU 1458, remote 172.16.1.2, tunnel ID 10](<BRANCH - EoIP Tunnel List.png>) |

2. **Create a bridge and join `ether4` and the tunnel to it.** A **bridge** is a switch inside the router: every port in it belongs to one Layer-2 network, and the bridge learns which MAC address sits behind which port. The tunnel alone is only a cable to the other site; the bridge connects PC3's port to that cable. The bridge gets no IP address: the router acts as a switch here, not as a gateway.

   On both routers: Bridge → **New**, Name `br-l2`, Comment `LAB07`. Then Bridge → **Ports** tab → **New** twice: `ether4` → `br-l2`, and the EoIP tunnel (`eoip-to-branch` on HQ, `eoip-to-hq` on BRANCH) → `br-l2`.

   ✅ The bridge runs with Actual MTU `1458`: a bridge takes the smallest MTU of its ports, here the tunnel's.

   | CHR-HQ | CHR-BRANCH |
   |---|---|
   | ![HQ bridge br-l2 running, actual MTU 1458, MAC covered](<HQ - Bridge.png>) | ![BRANCH bridge br-l2 running, actual MTU 1458, MAC covered](<BRANCH - Bridge.png>) |

   ✅ Each bridge has two ports: `ether4` and the EoIP tunnel.

   | CHR-HQ | CHR-BRANCH |
   |---|---|
   | ![HQ bridge ports: ether4 and eoip-to-branch in br-l2](<HQ - Bridge Ports.png>) | ![BRANCH bridge ports: ether4 and eoip-to-hq in br-l2](<BRANCH - Bridge Ports.png>) |

3. **Set PC3 and PC4 in the same subnet, without a gateway.** They need no gateway because they will talk directly, as if on one switch.

   | PC3 | PC4 |
   |---|---|
   | ![PC3 set to 192.168.50.10/24, saved](<PC3 - Address.png>) | ![PC4 set to 192.168.50.20/24, saved](<PC4 - Address.png>) |

4. **Ping across the tunnel.** On PC3: `ping 192.168.50.20`.

   ✅ 5 replies with `ttl=64`: no router lowered the TTL, so for the PCs there is no router in between. They are on one LAN.

   ![PC3 ping to 192.168.50.20: five replies, ttl=64](<PC3 - Ping PC4 over EoIP.png>)

5. **See where each bridge learned the far PC.** Keep a ping running (`ping 192.168.50.20 -t`, stop with Ctrl+C), then Bridge → **Hosts**. Hosts are forgotten after the 5-minute ageing time, so look while traffic flows. The MAC addresses are covered except their last byte; the VPCS PCs end in `:01` (PC3) and `:02` (PC4).

   ✅ HQ learned PC3 (`:01`) on `ether4` and PC4 (`:02`) on `eoip-to-branch`. BRANCH shows the mirror image. The other entries are the two tunnel interfaces and the router's own `ether4` (`DL`).

   | CHR-HQ | CHR-BRANCH |
   |---|---|
   | ![HQ bridge hosts: PC3 ending :01 on ether4, PC4 ending :02 on eoip-to-branch](<HQ - Bridge Hosts.png>) | ![BRANCH bridge hosts: PC3 ending :01 on eoip-to-hq, PC4 ending :02 on ether4](<BRANCH - Bridge Hosts.png>) |

6. **Capture the tunnel.** With the ping running, start a live capture on the ISP ↔ HQ link, filter `gre && icmp`, and open one packet.

   ✅ Four layers, outside to inside: outer IP between the public addresses, GRE marked as MikroTik EoIP, the PCs' own Ethernet header, and the PCs' IP packet. This is a reply from PC4 to PC3. The MAC addresses are covered.

   ![Wireshark packet detail: 140 bytes; outer IP 172.16.2.2 to 172.16.1.2; GRE MIKROTIK EoIP; inner Ethernet; inner IP 192.168.50.20 to 192.168.50.10](<Wireshark - EoIP Packet Detail.png>)

   A request from the capture file, read with `tshark -V`:

   ```text
   Frame 1571: 140 bytes on wire
   Ethernet II, Src: <HQ ether2 MAC>, Dst: <ISP ether2 MAC>
   Internet Protocol Version 4, Src: 172.16.1.2, Dst: 172.16.2.2
       Total Length: 126   Time to Live: 255   Protocol: GRE (47)
   Generic Routing Encapsulation (MIKROTIK EoIP)
       Protocol Type: MIKROTIK EoIP (0x6400)
       Key: 0x00620a00
   Ethernet II, Src: <PC3 MAC, ends :01>, Dst: <PC4 MAC, ends :02>
   Internet Protocol Version 4, Src: 192.168.50.10, Dst: 192.168.50.20
       Total Length: 84    Time to Live: 64    Protocol: ICMP (1)
   Internet Control Message Protocol
   ```

   The GRE key field holds two values: `0x0062` = 98, the length of the inner frame (14 + 84 bytes), and `0x0a00`, the tunnel ID 10 with its two bytes swapped. 140 bytes on the wire = 14 (outer Ethernet) + 20 (outer IP) + 8 (GRE) + 98 (inner frame). The EoIP tunnel has no `ipsec-secret`, so all of it is readable on the provider link.

   The 42-byte GRE packets that also appear in the capture are EoIP keepalives: empty, one every 10 seconds per direction.

### Export

In New Terminal on every router, then copy the files out with WinBox → Files. The export leaves out `ipsec-secret` (RouterOS hides sensitive values unless `show-sensitive` is given), and the published copies have the `system id` line removed and the generated MAC addresses replaced with documentation addresses.

| CHR-HQ | CHR-ISP | CHR-BRANCH |
|---|---|---|
| ![CHR-HQ export LAB-07-CHR-HQ](<HQ - Export.png>) | ![CHR-ISP export LAB-07-CHR-ISP](<ISP - Export.png>) | ![CHR-BRANCH export LAB-07-CHR-BRANCH](<BRANCH - Export.png>) |

**Reset:** load the restore point on each router, for example `/system backup load name=before-LAB-07-CHR-HQ.backup`.

## 🔧 Configuration

The same settings as RouterOS commands, matching the exports. They are `traced`: this run used WinBox, so the commands themselves were not typed, except the exports. The PC commands were typed as shown.

### 1. Base network

```routeros
# CHR-ISP
/ip address add address=172.16.1.1/30 interface=ether2 comment=to-HQ
/ip address add address=172.16.2.1/30 interface=ether3 comment=to-BRANCH

# CHR-HQ
/ip address add address=172.16.1.2/30 interface=ether2 comment=WAN
/ip address add address=192.168.10.1/24 interface=ether3 comment=LAN
/ip route add dst-address=0.0.0.0/0 gateway=172.16.1.1

# CHR-BRANCH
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
```

### 3. Encrypt the IPIP tunnel

```routeros
# CHR-HQ
/interface ipip set ipip-to-branch allow-fast-path=no
/interface ipip set ipip-to-branch ipsec-secret=<IPSEC_SECRET>

# CHR-BRANCH
/interface ipip set ipip-to-hq allow-fast-path=no
/interface ipip set ipip-to-hq ipsec-secret=<IPSEC_SECRET>

# Check
/ip ipsec policy print
/ip ipsec active-peers print
```

Replace `<IPSEC_SECRET>` with your own value, the same on both routers.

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
/interface bridge host print where bridge=br-l2
```

```text
PC3> ip 192.168.50.10/24
PC4> ip 192.168.50.20/24
PC3> ping 192.168.50.20
```

## 📊 Results

Recorded on 2026-12-21.

| Test | Expected | Recorded |
|---|---|---|
| Part A: HQ → `172.16.2.2` | Replies | ✅ 5/5, `TTL 63` |
| Part A: PC1 → PC2 without tunnel | Fails | ✅ 5 timeouts |
| Part B: IPIP tunnel state | Running, MTU below 1500 | ✅ `R` on both, actual MTU 1480 |
| Part B: Wireshark, IPIP | Outer and inner IP headers visible | ✅ Outer `172.16.1.2 → 172.16.2.2` protocol 4, inner `192.168.10.10 → 192.168.20.10`, 118 bytes |
| Part C: IPsec peer | Established | ✅ `established` on both; policy `DA` protocol 4, `encrypt`, `require` |
| Part C: Wireshark, IPIP with secret | ESP only | ✅ ESP (166 bytes per ping) and IKE only; no inner address readable |
| Part C: PC1 → PC2 | Replies, `ttl=62` | ✅ 5/5, `ttl=62` |
| Part C: tunnel MTU | Lower than without IPsec | ✅ 1480 → 1438 |
| Part D: EoIP tunnel | MTU 1500 − 42 | ✅ actual MTU 1458, tunnel ID 10 |
| Part D: PC3 → PC4 | Replies, same subnet | ✅ 5/5, `ttl=64` |
| Part D: bridge hosts on HQ | PC4 learned on the tunnel | ✅ PC4 (`:02`) on `eoip-to-branch`, PC3 (`:01`) on `ether4` |
| Part D: Wireshark, EoIP | Ethernet frame inside GRE | ✅ 140 bytes: outer IP, GRE (MikroTik EoIP), inner Ethernet, inner IP |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Tunnel not running (`R` missing) | Remote address unreachable, or the other end not built yet | Ping the remote public address from the router; default route present on both sides |
| Route via the tunnel `UNREACHABLE` | The tunnel is down, so its address is inactive | Fix the tunnel first; the route turns `AS` by itself |
| Tunnel running, PCs cannot talk | Route to the far LAN missing on one side | IP → Routes on both routers; each needs the other's LAN via the tunnel |
| Requests cross, replies never reach the PC; Wireshark shows each reply twice on the provider link, once wrapped and once bare | The LAN address was typed without its prefix and became `/32`, so the router has no route to its own LAN and sends the reply to the ISP | IP → Addresses: the LAN address must be `/24`; IP → Routes must show `DAC 192.168.10.0/24` |
| Setting the IPsec secret fails | Allow Fast Path still on | Untick Allow Fast Path, Apply, then set the secret |
| IPsec never reaches `established` | Secret differs between the routers | Type the same secret on both; `/log print where topics~"ipsec"` |
| EoIP running, no traffic | Tunnel ID differs | Same tunnel ID on both ends |
| EoIP PCs cannot ping | Tunnel or `ether4` not in the bridge | Bridge → Ports must list both on both routers |
| Bridge Hosts shows no PC | Host entries aged out (5 minutes) | Keep a ping running while looking |
| Ping works, larger transfers stall | MTU too big for the tunnel | Lower MTU or clamp MSS (LAB-09) |

## ⚠️ Limitations

- The "public" network is a private range on one CHR, with no NAT or firewall on the way.
- Only ICMP ping was tested through the tunnels; no large transfers, so the MTU effects were read from `actual-mtu`, not provoked.
- EoIP was run without `ipsec-secret`, and IPIP without one in Part B: both are readable and open to injected packets on a real provider path.

## 💡 Lessons learned

- A tunnel does not need the provider to know your networks; it needs only the two public addresses to reach each other.
- A tunnel interface behaves like a cable: IPIP needs an address and routes in both directions, EoIP needs a bridge.
- IPIP joins two different subnets (TTL drops at each router); EoIP makes one subnet (TTL stays 64, the far PC's MAC is learned on the tunnel).
- `ipsec-secret` turns a readable tunnel into ESP with one setting per side, but only after Fast Path is off, and it costs MTU (1480 → 1438).
- The prefix length on a LAN address matters: without `/24` the router has no route to its own LAN.
- Wireshark on the provider link shows exactly what an outsider can read: everything for plain IPIP and EoIP, only the public addresses for ESP.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **VPN** | A private connection carried across a network you do not control. |
| **Tunnel** | Wrapping each packet inside another packet between two fixed endpoints. |
| **Encapsulation** | Putting one packet inside another; removing the outer one again is decapsulation. |
| **Site-to-site** | A tunnel joining two whole networks, router to router. |
| **IPIP** | IP packets carried inside IP packets (protocol 4). |
| **EoIP** | MikroTik's tunnel that carries Ethernet frames inside IP, built on GRE. |
| **GRE** | Generic Routing Encapsulation, a standard tunnel header (protocol 47). |
| **Tunnel ID** | The number in the EoIP header that pairs two tunnel ends. |
| **Keepalive** | A small packet a tunnel end sends regularly to check that the other end answers. |
| **IPsec** | A standard for protecting IP traffic with encryption and integrity checks. |
| **ESP** | Encapsulating Security Payload, IPsec's encrypted packet format (protocol 50). |
| **IKE** | Internet Key Exchange, the conversation in which IPsec peers agree on keys. |
| **Pre-shared key / secret** | A password typed the same on both peers, from which IPsec keys are made. |
| **SPI** | Security Parameter Index, the number in an ESP packet that names the key used. |
| **Transport mode** | IPsec mode that keeps the original outer addresses and encrypts what follows. |
| **Fast Path** | A RouterOS shortcut that forwards packets with minimal processing; incompatible with IPsec on a tunnel. |
| **Bridge** | A switch inside the router that joins interfaces into one Layer-2 network. |
| **Broadcast domain** | All devices that receive each other's broadcasts; one subnet. |
| **MAC address** | The hardware address of a network interface, used inside one Layer-2 network. |
| **MTU** | The largest packet a link can carry; tunnel headers take room from it. |
| **TTL** | Time to live: a counter in each packet that every router lowers by 1. |
| **Default route** | `0.0.0.0/0`, the route used when no other route matches. |
| **Layer 2 / Layer 3** | Ethernet frames and MAC addresses / IP packets and IP addresses. |
| **Wireshark / tshark** | Programs that capture and decode packets, with a window / on the command line. |

## 🗂️ Files

| File | Content |
|---|---|
| [`Topology.png`](Topology.png) | GNS3 topology, shared with LAB-08 |
| [`LAB-07-CHR-HQ.rsc`](LAB-07-CHR-HQ.rsc) | HQ export after the run |
| [`LAB-07-CHR-ISP.rsc`](LAB-07-CHR-ISP.rsc) | ISP export after the run |
| [`LAB-07-CHR-BRANCH.rsc`](LAB-07-CHR-BRANCH.rsc) | BRANCH export after the run |
| `*.png` | Screenshots of each step, named `<device> - <what it shows>.png` |

The packet captures stay local: they hold the routers' MAC addresses.

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-06](../LAB-06%20Point-to-Point%20Addressing/) · Next: [LAB-08 — PPTP and L2TP Site-to-Site](../LAB-08%20PPTP%20and%20L2TP%20Site-to-Site/)
