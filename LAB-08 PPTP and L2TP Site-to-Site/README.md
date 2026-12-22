# LAB-08 — PPTP and L2TP Site-to-Site

**The branch router dials the head office and logs in, first over legacy PPTP, then over L2TP protected by IPsec, and the route recovers by itself after the call drops.**

**Status:** Completed · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.23.8, VPCS, WinBox 4, Wireshark · **Evidence:** recorded (2026-12-22): every part below was run and captured
**Skills:** MTCRE Module 3: PPP-based tunnels, PPTP, L2TP, L2TP/IPsec, server bindings, routing to the remote LAN over a PPP interface

## 📝 Plain summary

In LAB-07 both routers were configured as equals. With **PPP tunnels** one router is a server that waits for calls, and the other is a client that logs in with a username and password, like a phone call between offices. Here the head office (HQ) is the server and the branch office (BRANCH) is the caller. The first call uses **PPTP**, an old method that is easy but no longer safe. The second uses **L2TP with IPsec**, which hides everything from the provider in between.

| Part | What is done | Recorded result |
|---|---|---|
| A | Disable the LAB-07 tunnels; create one PPP profile and one user on HQ | HQ reaches BRANCH's public address; PC1 cannot reach PC2 (5 timeouts) |
| B | PPTP server on HQ, PPTP client on BRANCH, a route on each side | PC1 → PC2 replies with `ttl=62`; Wireshark shows TCP 1723 and GRE |
| C | L2TP with `use-ipsec=required` | PC1 → PC2 replies with `ttl=62`; Wireshark shows IKE and ESP, no readable L2TP |
| D | Drop the call and dial again | `l2tp-branch` keeps its name, and the ping works again with no route change |

## 🗺️ Topology

![LAB-08 GNS3 topology, same as LAB-07: CHR-HQ and CHR-BRANCH both connect to CHR-ISP; PC1 sits behind HQ, PC2 behind BRANCH](<../LAB-07 IPIP and EoIP Tunnels/Topology.png>)

The PPP tunnel runs from CHR-BRANCH (client) to CHR-HQ (server) across CHR-ISP. The GNS3 project is shared with LAB-07; PC3 and PC4 are not used here.

### Addressing

| Device | Item | Value |
|---|---|---|
| CHR-HQ | `ether1` management / `ether2` public / `ether3` LAN | `192.168.56.101/24` / `172.16.1.2/30` / `192.168.10.1/24` |
| CHR-HQ | PPP address inside the tunnel | `10.20.20.1` |
| CHR-HQ | Server binding names | `pptp-branch`, `l2tp-branch` |
| CHR-ISP | `ether1` / `ether2` / `ether3` | `192.168.56.102/24` / `172.16.1.1/30` / `172.16.2.1/30` |
| CHR-BRANCH | `ether1` management / `ether2` public / `ether3` LAN | `192.168.56.103/24` / `172.16.2.2/30` / `192.168.20.1/24` |
| CHR-BRANCH | PPP address, given by HQ | `10.20.20.2` |
| CHR-BRANCH | Client interface names | `pptp-to-hq`, `l2tp-to-hq` |
| PC1 / PC2 | Ethernet | `192.168.10.10/24` gw `.1` / `192.168.20.10/24` gw `.1` |
| PPP user | Name / password | `branch` / `<PPP_PASSWORD>` |

`172.16.x.x` plays the role of public addresses here.

## 📚 Theory

The ideas each step needs are explained inside that step in [Rebuild and verify](#-rebuild-and-verify). This section holds the overview and the reference tables.

### PPP: the part both tunnels share

**PPP** (Point-to-Point Protocol) sets up a link between exactly two ends. It works in a fixed order, and the PPTP capture in Part B shows each stage:

| Stage | Protocol | What is agreed |
|---|---|---|
| 1 | LCP (Link Control Protocol) | Basic link rules, such as packet size and login method |
| 2 | CHAP, here MS-CHAPv2 | The client proves it knows the password. The password itself is never sent, only an answer calculated from it |
| 3 | IPCP (IP Control Protocol) | The addresses inside the tunnel |
| 3 | CCP (Compression Control Protocol) | Encryption with MPPE, when PPP does the encrypting |

PPP cannot cross the internet by itself, so something has to carry it. That carrier is the only difference between the PPP tunnels:

| | PPTP | L2TP | L2TP with IPsec |
|---|---|---|---|
| Call control | TCP port 1723 | UDP port 1701 | UDP 1701, inside ESP |
| Data | GRE (IP protocol 47) | UDP port 1701 | UDP 1701, inside ESP |
| Encryption | MPPE, weak | None of its own | IPsec ESP |
| What the provider sees | PPTP, login name, encrypted data | Everything | IKE on UDP 500, and ESP |

### Where RouterOS keeps the PPP settings

| WinBox tab under PPP | Holds |
|---|---|
| Profiles | Settings shared by many users: addresses, encryption |
| Secrets | One entry per user: name, password, allowed service, address |
| Interface | Clients, server bindings, and the PPTP and L2TP server switches (**Configuration** panel) |
| Active Connections | Who is connected now |
| L2TP Secrets | Secrets for the L2TP tunnel itself, by client address. Not used here |

When the same setting exists in several places, the secret wins over its profile, and that profile wins over the server's default profile.

### Flags and symbols in the screenshots

| Text | Where | Meaning |
|---|---|---|
| `X`, `XS` | Interfaces, Routes | Disabled (`X`); `S` = static for a route, slave (bridge port) for the EoIP interface |
| `DAC` | Routes | Dynamic, active, connected: made by the router from its own address |
| `AS` | Routes | Active, static: typed by hand and in use |
| `USI` / `UNREACHABLE STATIC INACTIVE` | Routes, route dialog | Static route whose gateway is down; it turns `AS` once the tunnel runs |
| `R` | Interfaces, IPsec Active Peers | Interface: running, the call is connected. Active peer: this router is the responder |
| `L` | Active Connections | Local: the user was checked in this router's own Secrets list |
| `*` | Profiles | Built-in profile that cannot be removed |
| Caller ID | Active Connections | The public address the client calls from |
| Encoding `MPPE1...` / `cbc(aes...` | Active Connections | How the link is encrypted: PPP's own MPPE / IPsec with AES (names cut off by the column) |
| `*12`, `unknown` | Immediate Gateway | Placeholder while the gateway interface is down or not looked up yet |
| `DA` | IPsec Policies | Dynamic, active: made by RouterOS for the L2TP server and in use |
| `*T` | IPsec Policies | The default policy template |
| `l2tp-in-server` | IPsec | Name of the peer RouterOS makes for the L2TP server |
| `established`, `responder` | IPsec Active Peers | Keys agreed; this router answered, the other side started |
| `17 (u...` | IPsec Policies | IP protocol 17, UDP |
| `unique` | IPsec Policies, Level | This policy gets keys of its own, not shared with another policy |
| Red text about PPTP | Interface list | RouterOS warns that PPTP is unsafe |
| `ttl=62` | PC ping | Two routers on the way back, HQ and BRANCH: the PC starts at 64 and each router takes 1 |

## 🚀 Rebuild and verify

> Run on 2026-12-22 and captured in the screenshots shown (`recorded`). The steps use WinBox; the same settings as commands are in [Configuration](#-configuration). Passwords and secrets are covered in the screenshots.

**You need:** the network from [LAB-07](../LAB-07%20IPIP%20and%20EoIP%20Tunnels/) (its Part A builds the ISP links, LAN addresses and default routes), on the GNS3 canvas [`GNS3/LAB-07-08-MTCRE/LAB-07-08-MTCRE.gns3`](../GNS3/LAB-07-08-MTCRE/LAB-07-08-MTCRE.gns3), WinBox, and Wireshark for the link captures.

### Before you start

**Save a restore point** on each router, in New Terminal. Change the name for `CHR-ISP` and `CHR-BRANCH`. The backup is what the reset loads; the export is the readable copy.

```routeros
/system backup save name=before-LAB-08-CHR-HQ
/export file=before-LAB-08-CHR-HQ
```

### Part A: prepare HQ for callers

1. **Disable the LAB-07 routes and tunnels on both routers.** Disable, do not remove: one click on **Enable** brings LAB-07 back. Three entries per router are enough:
   - The LAB-07 route has the same destination as the new one, so it could carry the test traffic instead.
   - The IPIP tunnel has an IPsec secret, and its automatic IPsec policy would mix with the L2TP one in Part C.
   - The EoIP tunnel sends GRE keepalives, which would mix with PPTP's GRE in Wireshark.

   | Menu | CHR-HQ | CHR-BRANCH |
   |---|---|---|
   | IP → Routes | `192.168.20.0/24` via `10.10.10.2` | `192.168.10.0/24` via `10.10.10.1` |
   | Interfaces → IP Tunnel | `ipip-to-branch` | `ipip-to-hq` |
   | Interfaces → EoIP Tunnel | `eoip-to-branch` | `eoip-to-hq` |

   ✅ Each entry turns grey with an `X`.

   | Entry | CHR-HQ | CHR-BRANCH |
   |---|---|---|
   | Route | ![HQ routes: LAB07-BRANCH-LAN 192.168.20.0/24 disabled, flag XS](<HQ - LAB-07 Route Disabled.png>) | ![BRANCH routes: LAB07-HQ-LAN 192.168.10.0/24 disabled, flag XS](<BRANCH - LAB-07 Route Disabled.png>) |
   | IPIP | ![HQ IP Tunnel list: ipip-to-branch disabled, secret covered](<HQ - IPIP Disabled.png>) | ![BRANCH IP Tunnel list: ipip-to-hq disabled, secret covered](<BRANCH - IPIP Disabled.png>) |
   | EoIP | ![HQ EoIP Tunnel list: eoip-to-branch disabled, flag XS](<HQ - EoIP Disabled.png>) | ![BRANCH EoIP Tunnel list: eoip-to-hq disabled, flag XS](<BRANCH - EoIP Disabled.png>) |

2. **Check the starting point.** On HQ: Tools → Ping to `172.16.2.2`. On PC1: `ping 192.168.20.10`.

   ✅ HQ reaches BRANCH's public address, 5 of 5. PC1 gets 5 timeouts: the ISP has no route to the office LANs. This is the problem the tunnel solves.

   | HQ → BRANCH public address | PC1 → PC2 |
   |---|---|
   | ![HQ ping to 172.16.2.2: 5 of 5 received, TTL 63](<HQ - Ping BRANCH WAN.png>) | ![PC1 ping to 192.168.20.10: five timeouts](<PC1 - Ping PC2 Without Tunnel.png>) |

3. **Create the PPP profile on HQ.** PPP → **Profiles** → **New**. The profile holds the rules for the call; both PPTP and L2TP will use it.

   | Field | Value | Why |
   |---|---|---|
   | Name | `S2S-PROFILE` | Site-to-site |
   | Local Address | `10.20.20.1` | HQ's own address inside the tunnel |
   | Protocols → Use Encryption | `required` | A call without encryption is refused. `yes` would still accept one |
   | Comment | `LAB08` | |

   | General | Protocols |
   |---|---|
   | ![HQ PPP profile S2S-PROFILE with local address 10.20.20.1](<HQ - PPP Profile.png>) | ![HQ PPP profile, Protocols tab: Use Encryption required](<HQ - PPP Profile Encryption.png>) |

4. **Create the PPP user on HQ.** PPP → **Secrets** → **New**. Only HQ needs it, because HQ is the side that checks the login.

   | Field | Value | Why |
   |---|---|---|
   | Name | `branch` | The login name BRANCH will use |
   | Password | `<PPP_PASSWORD>` | Your own value; never reuse a real password |
   | Service | `any` | The same user logs in over PPTP and later over L2TP |
   | Profile | `S2S-PROFILE` | |
   | Remote Address | `10.20.20.2` | BRANCH always gets this address. "Remote" is seen from HQ |
   | Comment | `LAB08` | |

   ✅ `branch` is listed with service `any`.

   | New user | Secrets list |
   |---|---|
   | ![HQ PPP secret branch, service any, profile S2S-PROFILE, remote address 10.20.20.2, password covered](<HQ - PPP Secret.png>) | ![HQ secrets list with user branch, password covered](<HQ - PPP Secrets List.png>) |

### Part B: PPTP

**How PPTP works.** PPTP (Point-to-Point Tunneling Protocol) uses two channels. A **TCP connection to port 1723** opens, watches and closes the call. The data travels separately in **GRE** (Generic Routing Encapsulation, IP protocol 47), which carries the PPP frames:

```text
[ IP 172.16.1.2 → 172.16.2.2, protocol 47 | GRE | PPP | ███ packet from PC1 to PC2, encrypted with MPPE ███ ]
```

> [!WARNING]
> PPTP's login (MS-CHAPv2) and encryption (MPPE) are weak by current standards. It is here because it is in the MTCRE outline. Turn it off after the test.

1. **Turn on the PPTP server on HQ.** PPP → Interface → **PPTP Server**, in the Configuration panel on the right. Tick **Enabled**, Default Profile `S2S-PROFILE`, Authentication only `mschap2`, the strongest method offered. MPPE needs an MS-CHAP login.

   ![HQ PPTP server enabled, default profile S2S-PROFILE, authentication mschap2 only](<HQ - PPTP Server.png>)

2. **Give the caller a fixed interface on HQ.** Without this, RouterOS makes a dynamic interface named `<pptp-branch>` for each call and deletes it when the call ends, so no route can rely on it. A **server binding** is a permanent interface reserved for one user. PPP → Interface → **New** → **PPTP Server Binding**: Name `pptp-branch`, User `branch`, Comment `LAB08`.

   ![HQ PPTP server binding pptp-branch for user branch](<HQ - PPTP Server Binding.png>)

3. **Route BRANCH's LAN into the binding.** On HQ: IP → Routes → **New**, Dst. Address `192.168.20.0/24`, Comment `LAB08-BRANCH-LAN`. For Gateway, leave the address empty and choose the interface `pptp-branch`. An interface is enough as gateway because a PPP link has only one other end, so there is no MAC address to look up.

   The route shows `UNREACHABLE STATIC INACTIVE` until BRANCH calls.

   ![HQ route 192.168.20.0/24 via interface pptp-branch, unreachable and inactive before the call](<HQ - Route via PPTP Binding.png>)

4. **Start the capture before the call.** In GNS3, right-click the CHR-ISP ↔ CHR-HQ link → **Start capture**, with the filter `tcp.port == 1723 || gre`. The start of the call is seen only once.

5. **Dial from BRANCH.** PPP → Interface → **New** → **PPTP Client**. Connect To is HQ's public address, because the tunnel does not exist yet.

   | Tab | Field | Value |
   |---|---|---|
   | General | Name / Comment | `pptp-to-hq` / `LAB08` |
   | Dial Out | Connect To | `172.16.1.2` |
   | Dial Out | User / Password | `branch` / the password from Part A |
   | Dial Out | Profile | `default-encryption` |
   | Dial Out | Add Default Route | off: only the office traffic goes into the tunnel |

   | General | Dial Out |
   |---|---|
   | ![BRANCH PPTP client pptp-to-hq, General tab](<BRANCH - PPTP Client.png>) | ![BRANCH PPTP client dialling 172.16.1.2 as user branch, password covered](<BRANCH - PPTP Client Dial Out.png>) |

   ✅ Both ends show `R` with Actual MTU `1450`, the default for PPTP.

   | CHR-BRANCH | CHR-HQ |
   |---|---|
   | ![BRANCH pptp-to-hq running, MTU 1450](<BRANCH - PPTP Running.png>) | ![HQ pptp-branch running, MTU 1450](<HQ - PPTP Binding Running.png>) |

6. **Route HQ's LAN on BRANCH.** IP → Routes → **New**: Dst. Address `192.168.10.0/24`, Gateway interface `pptp-to-hq`, Comment `LAB08-HQ-LAN`. Without it the replies from PC2 would go to the ISP.

   ✅ The new route is `AS`. PPP itself added only `10.20.20.1/32`, the other end of the tunnel; it does not know the LAN behind it.

   ![BRANCH routes: AS 192.168.10.0/24 via pptp-to-hq, DAC 10.20.20.1/32 on pptp-to-hq](<BRANCH - Routes over PPTP.png>)

7. **Check the call and ping.** On HQ: PPP → **Active Connections**. On PC1: `ping 192.168.20.10`.

   ✅ `branch` is connected with service `pptp`, from `172.16.2.2`, with address `10.20.20.2` and MPPE encryption. PC1 gets 5 replies with `ttl=62`.

   | HQ Active Connections | PC1 → PC2 |
   |---|---|
   | ![HQ active connection: branch, service pptp, caller ID 172.16.2.2, address 10.20.20.2](<HQ - PPTP Active Connection.png>) | ![PC1 ping to 192.168.20.10: five replies, ttl=62](<PC1 - Ping PC2 over PPTP.png>) |

8. **Read the capture.**

   ✅ The call is set up in the order from the [PPP table](#ppp-the-part-both-tunnels-share): TCP handshake to port 1723, PPTP call request and reply, LCP, then the CHAP login. The login name `branch` is readable. The challenge and response values are covered here, because a weak password can be guessed from them offline.

   ![Wireshark: TCP handshake to port 1723, PPTP Start-Control-Connection and Outgoing-Call, LCP, CHAP challenge, response and success with values covered](<Wireshark - PPTP Call Setup.png>)

   The next packets give out the address. BRANCH asks for `0.0.0.0`, meaning "I have none". HQ answers with a `Nak` that carries `10.20.20.2`, BRANCH asks for that address, and HQ confirms:

   | Packet | From | IPCP message | Address |
   |---|---|---|---|
   | 131 | BRANCH | Configuration Request | `0.0.0.0` |
   | 138 | HQ | Configuration Nak | `10.20.20.2` |
   | 143 | BRANCH | Configuration Request | `10.20.20.2` |
   | 144 | HQ | Configuration Ack | `10.20.20.2` |

   ✅ Each ping crosses as a 142-byte packet, 44 bytes more than the original 98-byte frame. Wireshark calls the content `Compressed data` because MPPE is negotiated through PPP's compression protocol; it is encrypted. The 46-byte `Encapsulated PPP` packets are GRE acknowledgements without data.

   ![Wireshark: 142-byte PPP compressed data packets for each ping request and reply, and 46-byte GRE acknowledgements](<Wireshark - PPTP Data.png>)

### Part C: L2TP with IPsec

**How L2TP works.** L2TP (Layer 2 Tunneling Protocol) puts control and data on one port, **UDP 1701**. It has no encryption of its own, so **IPsec** goes around it. First **IKE** (Internet Key Exchange, UDP 500) lets both routers prove they know the same secret and agree on keys. Then **ESP** (Encapsulating Security Payload, IP protocol 50) carries everything encrypted, including the L2TP and PPP headers and the PPP login:

```text
[ IP 172.16.1.2 → 172.16.2.2, protocol 50 | ESP | ███ UDP 1701 | L2TP | PPP | packet from PC1 to PC2 ███ ]
```

Two different secrets are in use:

| Secret | Proves | Where it is set |
|---|---|---|
| PPP password | Who the **user** is | HQ: PPP → Secrets. BRANCH: client, Password |
| IPsec secret | That the **router** is trusted, before any login | HQ: L2TP Server. BRANCH: client, IPsec Secret |

1. **Stop PPTP.** On BRANCH disable `pptp-to-hq`; on HQ open PPTP Server and untick **Enabled**. With only one tunnel up, the test result has only one explanation.

   | CHR-BRANCH | CHR-HQ |
   |---|---|
   | ![BRANCH pptp-to-hq disabled, flag X](<BRANCH - PPTP Disabled.png>) | ![HQ PPTP server with Enabled unticked](<HQ - PPTP Server Off.png>) |

2. **Turn on the L2TP server on HQ.** PPP → Interface → **L2TP Server**. Tick **Enabled**, Default Profile `S2S-PROFILE`, Authentication only `mschap2`, Use IPsec `required`, and type an IPsec Secret different from the PPP password. `required` refuses a client without IPsec; `yes` would accept it unencrypted.

   ![HQ L2TP server enabled, profile S2S-PROFILE, mschap2, Use IPsec required, secret covered](<HQ - L2TP Server.png>)

3. **Add the L2TP binding and move the route.** On HQ: PPP → Interface → **New** → **L2TP Server Binding**, Name `l2tp-branch`, User `branch`, Comment `LAB08`. Then open the route `LAB08-BRANCH-LAN` and change its gateway from `pptp-branch` to `l2tp-branch`.

   | Binding | Route, before the call |
   |---|---|
   | ![HQ L2TP server binding l2tp-branch for user branch](<HQ - L2TP Server Binding.png>) | ![HQ route 192.168.20.0/24 via l2tp-branch, unreachable until the call](<HQ - Route via L2TP Binding.png>) |

4. **Start a new capture** on the CHR-ISP ↔ CHR-HQ link, with the filter `udp.port == 500 || udp.port == 4500 || esp || udp.port == 1701`. For the start of the call, the shorter `isakmp || esp` shows the same packets; `isakmp` is the filter name for IKE.

5. **Dial from BRANCH.** PPP → Interface → **New** → **L2TP Client**: Name `l2tp-to-hq`, Connect To `172.16.1.2`, User `branch`, the PPP password, Profile `default-encryption`. Tick **Use IPsec** and type the same IPsec Secret as on HQ. Leave **Allow Fast Path** off: this forwarding shortcut must be disabled when IPsec is used.

   | General | Dial Out |
   |---|---|
   | ![BRANCH L2TP client l2tp-to-hq, General tab](<BRANCH - L2TP Client.png>) | ![BRANCH L2TP client dialling 172.16.1.2 as branch with Use IPsec ticked, password and secret covered](<BRANCH - L2TP Client Dial Out.png>) |

   ✅ `l2tp-to-hq` shows `R`, MTU 1450.

   ![BRANCH l2tp-to-hq running, pptp-to-hq still disabled](<BRANCH - L2TP Running.png>)

6. **Move BRANCH's route.** Open `LAB08-HQ-LAN` and change its gateway to `l2tp-to-hq`.

   ✅ Both routers have the far LAN as `AS` through the L2TP interface.

   | CHR-HQ | CHR-BRANCH |
   |---|---|
   | ![HQ routes: AS 192.168.20.0/24 via l2tp-branch, DAC 10.20.20.2/32](<HQ - Routes over L2TP.png>) | ![BRANCH routes: AS 192.168.10.0/24 via l2tp-to-hq, DAC 10.20.20.1/32](<BRANCH - Routes over L2TP.png>) |

7. **Check the call and the IPsec that RouterOS built.** On HQ: PPP → Active Connections, then IP → IPsec → **Active Peers** and **Policies**.

   ✅ `branch` is connected with service `l2tp`, and Encoding now names IPsec's AES instead of MPPE. The peer is `established`.

   | Active Connections | IPsec Active Peers |
   |---|---|
   | ![HQ active connection: branch, service l2tp, caller ID 172.16.2.2, encoding cbc(aes](<HQ - L2TP Active Connection.png>) | ![HQ IPsec active peer l2tp-in-server, established, responder](<HQ - IPsec Active Peer.png>) |

   ✅ RouterOS made one `DA` policy: encrypt UDP between `172.16.1.2` port 1701 and `172.16.2.2` port 1701. Tunnel is `no`, which means transport mode: the public addresses stay visible, and what follows is encrypted.

   ![HQ IPsec policy DA l2tp-in-server, 172.16.1.2:1701 to 172.16.2.2:1701, protocol 17, encrypt, unique](<HQ - IPsec Policy.png>)

8. **Ping and read the capture.** On PC1: `ping 192.168.20.10`.

   ✅ 5 replies with `ttl=62`: the same path as with PPTP.

   ![PC1 ping to 192.168.20.10: five replies, ttl=62](<PC1 - Ping PC2 over L2TP IPsec.png>)

   ✅ IKE comes first: six `Main Mode` packets (the routers check each other), then three `Quick Mode` packets (keys for the data). After that everything is ESP. Compared with PPTP, no login name and no PPP stage can be read.

   ![Wireshark: IKE Main Mode and Quick Mode between 172.16.2.2 and 172.16.1.2, followed by ESP packets](<Wireshark - IKE and ESP.png>)

   ✅ Each ping is a 182-byte ESP packet. The filter also asked for UDP 1701 and UDP 4500 and found neither: L2TP is hidden inside ESP, and port 4500 is used only when there is NAT on the way.

   ![Wireshark: 182-byte ESP packets for each ping request and reply, and IKE Informational packets](<Wireshark - ESP Ping.png>)

### Part D: drop the call and dial again

The point of a server binding is that the interface outlives the call. This part checks it without touching any route.

1. **Drop the call.** On BRANCH disable `l2tp-to-hq`, then ping from PC1.

   ✅ `l2tp-branch` is still listed on HQ, without `R`. PC1 gets 5 timeouts.

   | CHR-BRANCH | CHR-HQ | PC1 → PC2 |
   |---|---|---|
   | ![BRANCH l2tp-to-hq disabled](<BRANCH - L2TP Client Disabled.png>) | ![HQ l2tp-branch still listed but not running](<HQ - L2TP Binding Down.png>) | ![PC1 ping to 192.168.20.10: five timeouts](<PC1 - Ping PC2 Tunnel Down.png>) |

   The capture was still running and shows where those five pings went: out to the ISP, **unencrypted**, with the private addresses readable.

   ```text
   No.  Length  Source         Destination    Info
   299  98      192.168.10.10  192.168.20.10  Echo (ping) request, ttl=63
   300  98      192.168.10.10  192.168.20.10  Echo (ping) request, ttl=63
   (and three more)
   ```

   When the tunnel is down, its route is inactive, so HQ falls back to the default route `0.0.0.0/0` towards the ISP. IPsec protects the tunnel, not the traffic that misses it. A common cure, not run in this lab, is a `blackhole` route to the far LAN with a higher distance, which drops the traffic instead.

2. **Dial again.** On BRANCH enable `l2tp-to-hq`, then ping from PC1.

   ✅ `l2tp-branch` shows `R` again under the same name, and PC1 gets 5 replies. Nobody edited a route.

   | CHR-HQ | PC1 → PC2 |
   |---|---|
   | ![HQ l2tp-branch running again](<HQ - L2TP Binding Reconnected.png>) | ![PC1 ping to 192.168.20.10: five replies, ttl=62](<PC1 - Ping PC2 After Reconnect.png>) |

### Export

In New Terminal on both routers, then copy the files out with WinBox → Files. The export leaves out passwords and secrets (RouterOS hides them unless `show-sensitive` is given). The published copies have the `system id` line removed and the generated EoIP MAC addresses replaced with documentation addresses. CHR-ISP did not change in this lab, so its LAB-07 export still applies.

| CHR-HQ | CHR-BRANCH |
|---|---|
| ![CHR-HQ export LAB-08-CHR-HQ](<HQ - Export.png>) | ![CHR-BRANCH export LAB-08-CHR-BRANCH](<BRANCH - Export.png>) |

**Reset:** load the restore point on each router, for example `/system backup load name=before-LAB-08-CHR-HQ.backup`. To return to LAB-07 only, disable the entries with comment `LAB08` and enable the three LAB-07 entries from Part A.

## 🔧 Configuration

The same settings as RouterOS commands, matching the exports. They are `traced`: this run used WinBox, so the commands themselves were not typed, except the exports. Replace `<PPP_PASSWORD>` and `<IPSEC_SECRET>` with your own two values.

### 1. Disable the LAB-07 tunnels (HQ and BRANCH)

```routeros
/ip route disable [find comment~"LAB07"]
/interface ipip disable [find]
/interface eoip disable [find]
```

### 2. PPP profile and user (HQ)

```routeros
/ppp profile add name=S2S-PROFILE local-address=10.20.20.1 use-encryption=required comment=LAB08
/ppp secret add name=branch password=<PPP_PASSWORD> service=any profile=S2S-PROFILE \
    remote-address=10.20.20.2 comment=LAB08
```

### 3. PPTP

```routeros
# CHR-HQ
/interface pptp-server server set enabled=yes default-profile=S2S-PROFILE authentication=mschap2
/interface pptp-server add name=pptp-branch user=branch comment=LAB08
/ip route add dst-address=192.168.20.0/24 gateway=pptp-branch comment=LAB08-BRANCH-LAN

# CHR-BRANCH
/interface pptp-client add name=pptp-to-hq connect-to=172.16.1.2 user=branch \
    password=<PPP_PASSWORD> disabled=no comment=LAB08
/ip route add dst-address=192.168.10.0/24 gateway=pptp-to-hq comment=LAB08-HQ-LAN

# Check (HQ)
/ppp active print
```

### 4. L2TP with IPsec

```routeros
# CHR-BRANCH: stop PPTP
/interface pptp-client disable pptp-to-hq

# CHR-HQ
/interface pptp-server server set enabled=no
/interface l2tp-server server set enabled=yes default-profile=S2S-PROFILE authentication=mschap2 \
    use-ipsec=required ipsec-secret=<IPSEC_SECRET>
/interface l2tp-server add name=l2tp-branch user=branch comment=LAB08
/ip route set [find comment=LAB08-BRANCH-LAN] gateway=l2tp-branch

# CHR-BRANCH
/interface l2tp-client add name=l2tp-to-hq connect-to=172.16.1.2 user=branch \
    password=<PPP_PASSWORD> use-ipsec=yes ipsec-secret=<IPSEC_SECRET> disabled=no comment=LAB08
/ip route set [find comment=LAB08-HQ-LAN] gateway=l2tp-to-hq

# Check (HQ)
/ppp active print
/ip ipsec active-peers print
/ip ipsec policy print
```

### 5. Optional: let the PPP user bring its own route (HQ, not run)

RouterOS can add the route itself while the user is connected. The [PPP secret reference](https://manual.mikrotik.com/docs/cli-reference/ppp/secret/) gives the format as `dst-address gateway metric`.

```routeros
/ip route disable [find comment=LAB08-BRANCH-LAN]
/ppp secret set [find name=branch] routes="192.168.20.0/24 10.20.20.2 1"
```

## 📊 Results

Recorded on 2026-12-22.

| Test | Expected | Recorded |
|---|---|---|
| Part A: PC1 → PC2 without tunnel | Fails | ✅ 5 timeouts; HQ → `172.16.2.2` works, 5/5 |
| Part B: Active Connections | `branch`, `pptp`, `10.20.20.2` | ✅ As expected, caller ID `172.16.2.2`, MPPE |
| Part B: PC1 → PC2 | Replies | ✅ 5/5, `ttl=62` |
| Part B: Wireshark | TCP 1723 and GRE | ✅ Both; login name readable, 142 bytes per ping |
| Part C: Active Connections | `branch`, `l2tp` | ✅ As expected, encoding `cbc(aes...` |
| Part C: IPsec on HQ | Peer established, policy for L2TP | ✅ `established`; `DA` policy, UDP 1701 to 1701, `encrypt` |
| Part C: PC1 → PC2 | Replies | ✅ 5/5, `ttl=62` |
| Part C: Wireshark | IKE and ESP only | ✅ No packet on UDP 1701 or 4500; 182 bytes per ping |
| Part C: `use-encryption=required` with IPsec | Not covered by the manual pages read | ✅ The call connects; IPsec is shown as the encoding |
| Part D: call dropped | Ping fails, binding stays | ✅ 5 timeouts, `l2tp-branch` listed without `R`; the pings left unencrypted by the default route |
| Part D: call restored | Ping works, no route edits | ✅ `l2tp-branch` `R`, 5/5 |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Client never gets `R` | Server not enabled, or HQ unreachable | PPTP Server or L2TP Server → Enabled; ping `172.16.1.2` from BRANCH |
| `authentication failed` in HQ's log | Wrong user or password, or Service on the secret excludes this tunnel type | PPP → Secrets: `branch`, Service `any` |
| L2TP refused, log says no IPsec encryption while it was required | Use IPsec is off on the client | Tick Use IPsec on `l2tp-to-hq` |
| L2TP stays down, no `established` peer | IPsec secrets differ | Type the same secret on both; `/log print where topics~"ipsec"` |
| Tunnel is `R`, PCs cannot talk | A route is missing or still points at the old interface | IP → Routes on **both** routers |
| Route breaks after every reconnect | It points at a dynamic interface such as `<l2tp-branch>` | Use a server binding |

## ⚠️ Limitations

- The "public" network is a private range on one CHR, with no NAT or firewall on the way. A real HQ firewall must accept TCP 1723 and GRE for PPTP, or UDP 500, UDP 4500, ESP and IPsec-protected UDP 1701 for L2TP.
- Only ping was tested. The L2TP MTU of 1450 plus the L2TP and IPsec headers is more than 1500 bytes, so full-size packets would be split on the provider link; this was not measured.
- PPTP's weakness is stated from the manual, not demonstrated.
- A pre-shared IPsec secret is only as strong as its length: use a long random value outside a lab.

## 💡 Lessons learned

- PPP does the login, addresses and PPP encryption. PPTP and L2TP only carry it, so one profile and one user served both.
- PPTP hides the data but shows the login name and the challenge and response. With L2TP/IPsec the outsider sees only two public addresses, IKE and ESP.
- PPP installs a route to the far tunnel address only. Each LAN behind it needs its own route, on both sides.
- A server binding gives the caller a fixed interface name, so routes survive a reconnect.
- A VPN that is down can leak: without its route, private traffic follows the default route to the provider in clear.
- Caller ID in Active Connections is the quickest check of who is really calling.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **PPP** | A protocol for links with two ends that adds login, addressing and optional encryption. |
| **PPTP** | An old PPP tunnel using TCP 1723 and GRE; insecure. |
| **L2TP** | A PPP tunnel over UDP 1701, without encryption of its own. |
| **Site-to-site** | A tunnel joining two whole networks, router to router. |
| **Client / server** | The side that calls / the side that waits for calls. |
| **PPP profile / secret** | Shared settings for calls / one user's login and options. |
| **Server binding** | A fixed interface on the server for one PPP user. |
| **LCP, IPCP, CCP** | The PPP stages that agree on the link, the addresses, and the encryption. |
| **CHAP, MS-CHAPv2** | Login by challenge and response, so the password is not sent / Microsoft's version of it, now weak. |
| **MPPE** | The encryption used inside PPP; weak. |
| **GRE** | Generic Routing Encapsulation, a standard tunnel header (IP protocol 47). |
| **IPsec** | A standard for protecting IP traffic with encryption and integrity checks. |
| **IKE** | Internet Key Exchange, the conversation in which IPsec peers agree on keys (UDP 500). |
| **Main Mode / Quick Mode** | IKE's first phase, checking the peer / its second phase, making the data keys. |
| **ESP** | Encapsulating Security Payload, IPsec's encrypted packet format (IP protocol 50). |
| **SPI** | Security Parameter Index, the number in an ESP packet that names the key used. |
| **AES** | A strong, widely used encryption method. |
| **Transport mode** | IPsec mode that keeps the public addresses visible and encrypts what follows. |
| **Pre-shared key / secret** | A password typed the same on both routers. |
| **NAT** | Network Address Translation: a router replacing addresses in packets that pass it. |
| **Fast Path** | A RouterOS shortcut that forwards packets with minimal processing. |
| **Port (TCP/UDP)** | A number that identifies a service on a device. |
| **MTU** | The largest packet a link can carry; tunnel headers take room from it. |
| **TTL** | Time to live: a counter in each packet that every router lowers by 1. |
| **Default route** | `0.0.0.0/0`, the route used when no other route matches. |
| **Blackhole route** | A route that silently drops the packets it matches. |

## 🗂️ Files

| File | Content |
|---|---|
| [`Topology.png`](../LAB-07%20IPIP%20and%20EoIP%20Tunnels/Topology.png) | GNS3 topology, stored in the LAB-07 folder |
| [`LAB-08-CHR-HQ.rsc`](LAB-08-CHR-HQ.rsc) | HQ export after the run |
| [`LAB-08-CHR-BRANCH.rsc`](LAB-08-CHR-BRANCH.rsc) | BRANCH export after the run |
| `*.png` | Screenshots of each step, named `<device> - <what it shows>.png` |

The packet captures stay local: they hold the routers' MAC addresses and the PPTP login exchange.

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-07](../LAB-07%20IPIP%20and%20EoIP%20Tunnels/) · Next: [LAB-09 — SSTP and PPPoE Links](../LAB-09%20SSTP%20and%20PPPoE%20Links/)
