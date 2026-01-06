# LAB-06 — Point-to-Point Addressing

**Router links numbered with single `/32` addresses instead of whole subnets, saving addresses without losing reachability.**

**Status:** Planned · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.21.5, VPCS, WinBox · **Evidence:** traced (commands written from the RouterOS 7 manual, not run yet)
**Skills:** MTCRE Module 2: point-to-point address configuration (`/32` with `network=`), address reuse across links, static routes over point-to-point links

<!-- Add Topology.png from GNS3 after the lab run -->

## 📝 Plain summary

A cable between two routers only ever has two devices on it, yet a normal `/30` subnet spends four addresses on it. RouterOS can number such a link with one address per side and a note saying "the other end is this address". This lab numbers a chain of three routers that way, reuses one address on two links, and checks that all offices still reach each other.

| Part | What is done | Expected result |
|---|---|---|
| A | R1–R2 link with `/32` addresses and `network=` set to the peer | Connected `/32` route to the peer; ping works |
| B | R2 uses the **same** address on its link to R3 | Two connected `/32` routes on R2, one per peer |
| C | Static routes between the LANs over these links | PC1, PC2, PC3 reach each other |
| D | Compare address use with `/30` | 2 addresses per link with `/32` pairs, versus 4 with `/30` |

## 🗺️ Topology

```text
 PC1 -- ether4 CHR-R1 ether2 ----- ether2 CHR-R2 ether3 ----- ether2 CHR-R3 ether4 -- PC3
                 10.255.0.1/32    10.255.0.2/32   10.255.0.2/32    10.255.0.3/32
                 network=.2       network=.1      network=.3       network=.2
                                        ether4
                                          |
                                         PC2
```

### Addressing

| Device | Interface | Address | `network=` | Purpose |
|---|---|---|---|---|
| CHR-R1 | `ether1` | `192.168.56.101/24` | | Management |
| CHR-R1 | `ether2` | `10.255.0.1/32` | `10.255.0.2` | to R2 |
| CHR-R1 | `ether4` | `192.168.1.1/24` | | LAN 1 |
| CHR-R2 | `ether1` | `192.168.56.102/24` | | Management |
| CHR-R2 | `ether2` | `10.255.0.2/32` | `10.255.0.1` | to R1 |
| CHR-R2 | `ether3` | `10.255.0.2/32` | `10.255.0.3` | to R3 (same address reused) |
| CHR-R2 | `ether4` | `192.168.2.1/24` | | LAN 2 |
| CHR-R3 | `ether1` | `192.168.56.103/24` | | Management |
| CHR-R3 | `ether2` | `10.255.0.3/32` | `10.255.0.2` | to R2 |
| CHR-R3 | `ether4` | `192.168.3.1/24` | | LAN 3 |
| PC1 / PC2 / PC3 | Ethernet | `192.168.1.10/24`, `192.168.2.10/24`, `192.168.3.10/24` | | Gateway `.1` of each LAN |

## 📚 Theory

### What `network=` does

A normal address such as `10.0.12.1/30` tells the router "the network `10.0.12.0/30` is on this interface" and creates a connected route to it. A `/32` address covers only itself. Setting `network=` to the peer's address makes RouterOS create a connected route to exactly that one peer address. The RouterOS manual's VLAN page shows this form: `/ip address add address=10.22.0.1/32 interface=vlan1 network=10.23.0.1`.

### Why it works on Ethernet

The connected route says "`10.255.0.2` is directly on `ether2`". To send a packet, R1 asks with ARP "who has `10.255.0.2`?" on `ether2`, and R2 answers. The two addresses do not need to share a subnet.

### Address reuse

Because each `/32` route points to one peer on one interface, R2 can use the same address `10.255.0.2` on several links. Each link gets its own connected route (`10.255.0.1` on `ether2`, `10.255.0.3` on `ether3`). This is how PPP servers number many tunnels with one local address (seen again in LAB-08 and LAB-09).

### Address cost

| Method | Addresses per link | For 50 links |
|---|---|---|
| `/30` subnet | 4 (network, 2 hosts, broadcast) | 200 |
| `/32` pair with `network=` | 2 | 100 |
| Shared local address on a hub | 1 per spoke + 1 shared | 51 |

### Limits

- Exactly two devices per link. A switch with a third router on it needs a real subnet.
- Some features expect a subnet on the interface (for example a DHCP server); use normal addressing there.
- In OSPF (LAB-12 onward) such links should use interface type `ptp`.

## 🚀 Rebuild and verify

> Steps and expected results are `traced`: written from the RouterOS 7 manual, not yet run.

**You need:** three fresh CHR routers in GNS3, three VPCS, the management Cloud.

1. Apply section 1 on R1 and R2 (link A).
   ✅ `/ip route print` on R1 shows `DAc 10.255.0.2/32 ether2`. `/ping 10.255.0.2` replies.
2. Apply section 2 on R2 and R3 (link B with reused address).
   ✅ R2 `/ip route print` shows `10.255.0.1/32` on `ether2` and `10.255.0.3/32` on `ether3`. R2 pings both.
3. Apply section 3 (LANs and static routes).
   ✅ PC1 → PC3 replies with `ttl=61`; `/ip arp print` on R2 lists both peers.
4. Optional, section 4: try a `/31` on a spare link and record what RouterOS does.

**Reset:** `/system reset-configuration no-defaults=yes skip-backup=yes` and set management again, or restore a backup from the start.

## 🔧 Configuration

### 1. Link R1–R2

```routeros
# CHR-R1
/system identity set name=CHR-R1
/ip address add address=192.168.56.101/24 interface=ether1 comment=MGMT
/ip address add address=10.255.0.1/32 network=10.255.0.2 interface=ether2 comment=p2p-R2

# CHR-R2
/system identity set name=CHR-R2
/ip address add address=192.168.56.102/24 interface=ether1 comment=MGMT
/ip address add address=10.255.0.2/32 network=10.255.0.1 interface=ether2 comment=p2p-R1

# Check
/ip address print
/ip route print
/ping 10.255.0.2 count=3
```

### 2. Link R2–R3 with the same R2 address

```routeros
# CHR-R2
/ip address add address=10.255.0.2/32 network=10.255.0.3 interface=ether3 comment=p2p-R3

# CHR-R3
/system identity set name=CHR-R3
/ip address add address=192.168.56.103/24 interface=ether1 comment=MGMT
/ip address add address=10.255.0.3/32 network=10.255.0.2 interface=ether2 comment=p2p-R2

# CHR-R2 check
/ip route print where dst-address in 10.255.0.0/24
/ping 10.255.0.1 count=3
/ping 10.255.0.3 count=3
```

### 3. LANs and static routes

```routeros
# CHR-R1
/ip address add address=192.168.1.1/24 interface=ether4 comment=LAN1
/ip route add dst-address=192.168.2.0/24 gateway=10.255.0.2
/ip route add dst-address=192.168.3.0/24 gateway=10.255.0.2

# CHR-R2
/ip address add address=192.168.2.1/24 interface=ether4 comment=LAN2
/ip route add dst-address=192.168.1.0/24 gateway=10.255.0.1
/ip route add dst-address=192.168.3.0/24 gateway=10.255.0.3

# CHR-R3
/ip address add address=192.168.3.1/24 interface=ether4 comment=LAN3
/ip route add dst-address=192.168.1.0/24 gateway=10.255.0.2
/ip route add dst-address=192.168.2.0/24 gateway=10.255.0.2
```

```text
PC1> ip 192.168.1.10/24 192.168.1.1
PC2> ip 192.168.2.10/24 192.168.2.1
PC3> ip 192.168.3.10/24 192.168.3.1
PC1> ping 192.168.3.10
PC1> trace 192.168.3.10
```

### 4. Optional experiment: `/31`

RFC 3021 defines `/31` for point-to-point links (two addresses, no network or broadcast address). Whether RouterOS 7.21.5 forwards correctly with it is not confirmed in this README. Try it on a spare link and record the result:

```routeros
# CHR-R1, spare ether5 to R2 ether5
/ip address add address=10.255.1.0/31 interface=ether5 comment=test-31
# CHR-R2
/ip address add address=10.255.1.1/31 interface=ether5 comment=test-31
# CHR-R1
/ping 10.255.1.1 count=3
```

## 📊 Results

To be filled after the lab run.

| Test | Expected | Recorded |
|---|---|---|
| R1 connected route to peer | `DAc 10.255.0.2/32 ether2` | pending |
| R2 with one address on two links | Two connected `/32` routes, both peers answer | pending |
| PC1 → PC3 | Replies, `ttl=61` | pending |
| `/31` experiment | Unknown, to be recorded | pending |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| No connected route to the peer | `network=` missing or wrong | `/ip address print detail` |
| Ping to peer fails, route present | Peer's `network=` points to the wrong address | Each side's `network=` must be the other side's address |
| R2 answers R1 but not R3 | Second `/32` entry missing on `ether3` | One address entry per interface, even when the address repeats |
| Static route not active | Gateway not one of the `/32` peers | Use the peer address as gateway |

## ⚠️ Limitations

- Only Ethernet links between two CHR routers are tested.
- The `/31` result is unknown until the lab is run.

## 💡 Lessons learned

To be written after the lab run.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **Point-to-point link** | A link with exactly two devices on it. |
| **`/32`** | A prefix covering exactly one address. |
| **`/30`, `/31`** | Prefixes with four and two addresses. |
| **`network=`** | In RouterOS, the address the router treats as directly reachable on this interface. |
| **Connected route** | A route the router creates for addresses on its own interfaces. |
| **ARP** | Finds a neighbour's hardware address from its IP address. |
| **Peer** | The router at the other end of the link. |
| **Hub** | A router with links to many others. |
| **TTL** | A hop counter; `ttl=61` means three routers on the path. |

## 🗂️ Files

| File | Content |
|---|---|
| `Topology.png` | GNS3 topology (after the run) |
| `LAB-06-R1.rsc`, `LAB-06-R2.rsc`, `LAB-06-R3.rsc` | Router exports (after the run) |

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-05](../LAB-05%20Recursive%20Next-Hop%20and%20Scope/) · Next: [LAB-07 — IPIP and EoIP Tunnels](../LAB-07%20IPIP%20and%20EoIP%20Tunnels/)
