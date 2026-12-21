# LAB-08 — PPTP and L2TP Site-to-Site

**The branch router dials the head office over PPP tunnels, first with legacy PPTP, then with L2TP protected by IPsec.**

**Status:** Planned · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.23.8, VPCS, WinBox, Wireshark · **Evidence:** traced (commands written from the RouterOS 7 manual, not run yet)
**Skills:** MTCRE Module 3: PPP-based tunnels, PPTP, L2TP, L2TP/IPsec, server bindings, routing to the remote LAN over a PPP interface

## 📝 Plain summary

In LAB-07 both routers were configured as equals. With **PPP tunnels** one router is a server that waits for calls and the other is a client that logs in with a username and password, like a phone call between offices. This lab makes HQ the server and BRANCH the caller. It first uses **PPTP**, an old method that is easy but no longer safe, and then **L2TP with IPsec**, which encrypts the call properly.

| Part | What is done | Expected result |
|---|---|---|
| A | Remove the LAB-07 tunnels; PPP profile and secret on HQ | HQ ready to accept `branch` |
| B | PPTP server on HQ, PPTP client on BRANCH, routes to each LAN | PC1 ↔ PC2 over `pptp`; Wireshark shows GRE and TCP 1723 |
| C | Switch to L2TP with `use-ipsec=required` | PC1 ↔ PC2 over `l2tp`; Wireshark shows only IKE and ESP |
| D | Static interface names with server bindings | Route on HQ uses a fixed interface name that survives reconnects |

## 🗺️ Topology

Same three routers as [LAB-07](../LAB-07%20IPIP%20and%20EoIP%20Tunnels/): HQ `172.16.1.2`, ISP, BRANCH `172.16.2.2`, LANs `192.168.10.0/24` (PC1) and `192.168.20.0/24` (PC2).

![LAB-08 GNS3 topology, same as LAB-07: CHR-HQ and CHR-BRANCH both connect to CHR-ISP](<../LAB-07 IPIP and EoIP Tunnels/Topology.png>)

The PPP tunnel runs from CHR-BRANCH (client) to CHR-HQ (server) across CHR-ISP: HQ `10.20.20.1`, BRANCH `10.20.20.2`. PC3 and PC4 are not used.

### Addressing

| Device | Item | Value |
|---|---|---|
| CHR-HQ | Public / LAN | `172.16.1.2/30` / `192.168.10.1/24` |
| CHR-HQ | PPP local address | `10.20.20.1` |
| CHR-BRANCH | Public / LAN | `172.16.2.2/30` / `192.168.20.1/24` |
| CHR-BRANCH | PPP address (given by HQ) | `10.20.20.2` |
| CHR-HQ | Server binding names | `pptp-branch`, `l2tp-branch` |
| CHR-BRANCH | Client interface names | `pptp-to-hq`, `l2tp-to-hq` |
| PPP user | Name / password | `branch` / `<PPP_PASSWORD>` |

## 📚 Theory

### PPP in a tunnel

**PPP** (Point-to-Point Protocol) brings login (authentication), address assignment and optional encryption to a link. PPTP, L2TP, SSTP and PPPoE all carry PPP, differing in what carries it. RouterOS keeps the PPP parts in one place:

| Part | Holds |
|---|---|
| `/ppp profile` | Shared settings: local and remote address, DNS, encryption |
| `/ppp secret` | One user: name, password, allowed service, profile, addresses |
| `/ppp active` | Who is connected now |

### PPTP

PPTP uses a control connection on **TCP 1723** and carries data in **GRE** (IP protocol 47). Its usual login method MS-CHAPv2 and its encryption MPPE are considered broken. Use it only to learn; never for real traffic.

### L2TP and L2TP/IPsec

L2TP carries PPP in **UDP 1701**. L2TP alone does not encrypt. With IPsec, the routers first build an encrypted channel (IKE on UDP 500, data as ESP or UDP 4500 through NAT), and L2TP runs inside it. In RouterOS, `use-ipsec=required` on the server refuses clients without IPsec.

### Dynamic interfaces and server bindings

Each PPP connection creates an interface on the server, normally with a generated name such as `<pptp-branch>`, which disappears when the call ends. A **server binding** (`/interface pptp-server add name=pptp-branch user=branch`) gives that user's connection a fixed interface, so routes and firewall rules can point at it.

### Routing over a PPP link

A PPP link is point-to-point, so a route may use the **interface** as its gateway (`gateway=pptp-branch`); there is no ARP to resolve. The PPP addresses are `/32` with a peer, like LAB-06.

The PPP secret also has a `routes` property that adds a route on the server when the user connects (format `dst-address gateway metric`). The manual pages read for this lab did not confirm the format, so this lab uses static routes and lists `routes=` as an optional extra.

## 🚀 Rebuild and verify

> Steps and expected results are `traced`: written from the RouterOS 7 manual, not yet run.

**You need:** the LAB-07 network after section 1, on the same GNS3 canvas [`GNS3/LAB-07-08-MTCRE/LAB-07-08-MTCRE.gns3`](../GNS3/LAB-07-08-MTCRE/LAB-07-08-MTCRE.gns3); Wireshark on the HQ–ISP link.

1. Apply section 1 (remove LAB-07 tunnels) and section 2 (PPP user on HQ).
   ✅ PC1 → PC2 fails again. `/ppp secret print` on HQ lists `branch`.
2. Apply section 3 (PPTP).
   ✅ `/ppp active print` on HQ shows `branch` with service `pptp` and address `10.20.20.2`. PC1 ↔ PC2 works. Wireshark: TCP 1723 and GRE.
3. Disable the PPTP client, apply section 4 (L2TP/IPsec).
   ✅ `/ppp active print` shows service `l2tp`; `/ip ipsec active-peers print` shows BRANCH. Wireshark: UDP 500 and ESP only.
4. Disable and enable the L2TP client.
   ✅ Interface `l2tp-branch` on HQ keeps its name; the HQ route becomes active again without changes.

**Reset:** disable the clients and servers, remove bindings, secret and routes by comment.

## 🔧 Configuration

### 1. Remove the LAB-07 tunnels (HQ and BRANCH)

```routeros
/interface bridge remove [find name=br-l2]
/interface eoip remove [find comment=LAB07]
/ip route remove [find comment~"LAB07"]
/ip address remove [find comment=LAB07]
/interface ipip remove [find comment=LAB07]
```

### 2. PPP user (HQ)

```routeros
/ppp profile add name=S2S-PROFILE local-address=10.20.20.1 use-encryption=required comment=LAB08
/ppp secret add name=branch password=<PPP_PASSWORD> service=any profile=S2S-PROFILE \
    remote-address=10.20.20.2 comment=LAB08
/ppp secret print
```

### 3. PPTP

```routeros
# CHR-HQ
/interface pptp-server server set enabled=yes default-profile=S2S-PROFILE
/interface pptp-server add name=pptp-branch user=branch comment=LAB08
/ip route add dst-address=192.168.20.0/24 gateway=pptp-branch comment=LAB08-BRANCH-LAN

# CHR-BRANCH
/interface pptp-client add name=pptp-to-hq connect-to=172.16.1.2 user=branch \
    password=<PPP_PASSWORD> disabled=no comment=LAB08
/ip route add dst-address=192.168.10.0/24 gateway=pptp-to-hq comment=LAB08-HQ-LAN

# Check (HQ)
/ppp active print
/interface print where name~"pptp"
/ip route print where dst-address=192.168.20.0/24
```

> [!WARNING]
> PPTP's login and encryption are broken by modern standards. This part exists because it is in the MTCRE outline. Disable PPTP when the test is done.

### 4. L2TP with IPsec

```routeros
# CHR-BRANCH: stop PPTP
/interface pptp-client disable pptp-to-hq

# CHR-HQ
/interface pptp-server server set enabled=no
/interface l2tp-server server set enabled=yes default-profile=S2S-PROFILE \
    use-ipsec=required ipsec-secret=<IPSEC_SECRET>
/interface l2tp-server add name=l2tp-branch user=branch comment=LAB08
/ip route set [find comment=LAB08-BRANCH-LAN] gateway=l2tp-branch

# CHR-BRANCH
/interface l2tp-client add name=l2tp-to-hq connect-to=172.16.1.2 user=branch \
    password=<PPP_PASSWORD> use-ipsec=yes ipsec-secret=<IPSEC_SECRET> disabled=no comment=LAB08
/ip route set [find comment=LAB08-HQ-LAN] gateway=l2tp-to-hq

# Check
/ppp active print
/ip ipsec active-peers print
/interface l2tp-client monitor l2tp-to-hq once
```

### 5. Optional: route from the PPP secret (HQ)

```routeros
/ip route disable [find comment=LAB08-BRANCH-LAN]
/ppp secret set [find name=branch] routes="192.168.20.0/24 10.20.20.2 1"
# Reconnect BRANCH, then:
/ip route print where dst-address=192.168.20.0/24
```

Expected: a dynamic route appears while BRANCH is connected. Record whether this build accepts the format.

## 📊 Results

To be filled after the lab run.

| Test | Expected | Recorded |
|---|---|---|
| `/ppp active` with PPTP | `branch`, service `pptp`, `10.20.20.2` | pending |
| PC1 ↔ PC2 over PPTP | Replies | pending |
| Wireshark PPTP | TCP 1723 + GRE | pending |
| `/ppp active` with L2TP | service `l2tp`, IPsec peer present | pending |
| Wireshark L2TP/IPsec | UDP 500 + ESP only | pending |
| Route after reconnect | `l2tp-branch` route active again | pending |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Client stuck at `connecting` | Server disabled, or HQ unreachable | `/ping 172.16.1.2` from BRANCH; server `enabled=yes` |
| `authentication failed` | Wrong password or `service` on the secret | `/log print where topics~"ppp"` |
| L2TP refused | Client without IPsec while server requires it | `use-ipsec=yes` and same `ipsec-secret` |
| Connected but no LAN traffic | Route still points at the old interface | `/ip route print detail` |
| Route to `<pptp-branch>` vanishes | No server binding: dynamic interface | Section 3 binding |

## ⚠️ Limitations

- Encryption strength is not measured; the lab only shows that traffic is unreadable in Wireshark.
- PPTP is included for the outline only.

## 💡 Lessons learned

To be written after the lab run.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **PPP** | A protocol for point-to-point links that adds login, addressing and optional encryption. |
| **PPTP** | An old PPP tunnel using TCP 1723 and GRE; insecure. |
| **L2TP** | A PPP tunnel over UDP 1701, without encryption of its own. |
| **IPsec, IKE, ESP** | Encryption standard / its key exchange / its encrypted packet format. |
| **PPP profile / secret** | Shared settings / one user's login and options. |
| **Server binding** | A fixed interface name for one PPP user on the server. |
| **MS-CHAPv2, MPPE** | PPTP's usual login method and encryption; both weak. |
| **GRE** | A tunnel protocol (IP protocol 47). |
| **Port (TCP/UDP)** | A number that identifies a service on a device. |

## 🗂️ Files

| File | Content |
|---|---|
| [`Topology.png`](../LAB-07%20IPIP%20and%20EoIP%20Tunnels/Topology.png) | GNS3 topology, stored in the LAB-07 folder |
| `LAB-08-HQ.rsc`, `LAB-08-BRANCH.rsc` | Router exports, secrets removed (after the run) |

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-07](../LAB-07%20IPIP%20and%20EoIP%20Tunnels/) · Next: [LAB-09 — SSTP and PPPoE Links](../LAB-09%20SSTP%20and%20PPPoE%20Links/)
