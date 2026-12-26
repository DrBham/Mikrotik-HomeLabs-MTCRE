# LAB-12 — OSPF Single Area

**Four routers that find each other, elect a leader on their shared segment and build their routes by themselves.**

**Status:** Planned · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.23.8, VPCS, WinBox, Wireshark · **Evidence:** traced (commands written from the RouterOS 7 manual, not run yet)
**Skills:** MTCRE Module 4: what OSPF is, Hello protocol, neighbor states, DR and BDR election, LSA types 1 and 2, interface cost and types (broadcast, ptp), SPF calculation, passive interfaces

## 📝 Plain summary

With static routes, every new network means editing every router. **OSPF** lets routers tell each other which networks they have, so each one works out the best path by itself and adapts when a link fails. This lab puts four routers on one shared switch plus one direct cable, turns OSPF on, and watches them meet, choose a leader for the shared switch, and fill their routing tables.

| Part | What is done | Expected result |
|---|---|---|
| A | Loopbacks, addresses, OSPF instance and backbone area on R1–R4 | Neighbors reach `Full`; each router learns all LANs and loopbacks |
| B | Priorities: R4 highest, R3 second | R4 is DR, R3 is BDR; R1 and R2 stay `2-Way` with each other |
| C | R1–R2 direct link as `ptp` and interface costs | R1 → LAN 2 first uses both paths (ECMP), then only the cheaper one |
| D | Wireshark on the switch; break a link | Hellos to `224.0.0.5` every 10 s; neighbor drops after 40 s dead interval and routes move |

## 🗺️ Topology

CHR-R1 to CHR-R4 share one broadcast segment on the switch SW1. CHR-R1 and CHR-R2 also have a direct `ptp` link, and every router has its own LAN with one PC.

![LAB-12 GNS3 topology: CHR-R1 to CHR-R4 connect to switch SW1, CHR-R1 and CHR-R2 also connect directly on ether3, and each router has one PC on ether4](<Topology.png>)

### Addressing

| Router | Router ID / `loopback` | `ether2` (switch) | `ether3` | `ether4` LAN | Management `ether1` |
|---|---|---|---|---|---|
| CHR-R1 | `10.255.255.1/32` | `10.0.0.1/24` | `10.0.12.1/30` to R2 | `192.168.1.1/24` (PC1 `.10`) | `192.168.56.81` |
| CHR-R2 | `10.255.255.2/32` | `10.0.0.2/24` | `10.0.12.2/30` to R1 | `192.168.2.1/24` (PC2 `.10`) | `192.168.56.82` |
| CHR-R3 | `10.255.255.3/32` | `10.0.0.3/24` | | `192.168.3.1/24` (PC3 `.10`) | `192.168.56.83` |
| CHR-R4 | `10.255.255.4/32` | `10.0.0.4/24` | | `192.168.4.1/24` (PC4 `.10`) | `192.168.56.84` |

Management (`ether1`) is **not** in OSPF.

## 📚 Theory

### What OSPF is

**OSPF** (Open Shortest Path First, RFC 2328) is a **link-state** routing protocol. Each router describes its own links in **LSAs** (Link-State Advertisements), floods them to all routers in the area, and every router builds the same map, the **LSDB** (Link-State Database). From that map each router computes a shortest-path tree with **Dijkstra's SPF** algorithm, with itself at the root, and installs the best routes.

### Hello protocol

Routers send **Hello** packets on OSPF interfaces to the multicast address `224.0.0.5` (all OSPF routers). Default timers on broadcast links: hello every **10 s**, neighbor declared dead after **40 s** without hellos. Two routers become neighbors only if area ID, hello and dead intervals, subnet, authentication and MTU match.

### Neighbor states

| State | Meaning |
|---|---|
| Down | No hellos seen |
| Init | Hello received, my ID not in it yet |
| 2-Way | Both see each other; on broadcast links, DROthers stop here with each other |
| ExStart / Exchange | Agreeing who leads, swapping database summaries |
| Loading | Requesting missing LSAs |
| Full | Databases in sync: an **adjacency** |

### DR and BDR

On a broadcast segment with many routers, full adjacency between everyone would mean many copies of every update. One **DR** (Designated Router) and one **BDR** (backup) are elected; all others (**DROther**) form full adjacencies only with DR and BDR, and send updates to `224.0.0.6`. Election: highest **priority** (default 128, `0` = never), then highest router ID. The election is **not preemptive**: a new router with higher priority does not take over until the DR is gone or OSPF restarts.

### LSA types in one area

| Type | Name | Created by | Describes |
|---|---|---|---|
| 1 | Router LSA | Every router | Its own links and costs |
| 2 | Network LSA | The DR of a broadcast segment | Which routers are on that segment |

Types 3, 4, 5 and 7 appear with several areas and external routes (LAB-13, LAB-14).

### Cost and interface types

Each OSPF interface has a **cost**; a path's cost is the sum along it, and the lowest wins. Equal totals form ECMP. RouterOS 7 sets the cost per interface template (`cost=`, default 10 on most interfaces).

| Type | DR election | Typical link |
|---|---|---|
| `broadcast` | Yes | Ethernet with a switch |
| `ptp` | No | Cable between exactly two routers, PPP |
| `nbma` | Yes, neighbors set by hand | Networks without multicast (LAB-14) |
| `ptmp` | No | Hub and spoke without full mesh |

### Passive interface

A **passive** interface is advertised in OSPF but sends no hellos. Use it for LANs and loopbacks, where no OSPF router should appear.

### RouterOS v6 versus v7

v6 used `/routing ospf network` to enable OSPF by subnet. v7 uses `/routing ospf instance`, `/routing ospf area` and `/routing ospf interface-template`, which matches interfaces or networks and holds type, cost, priority and timers.

## 🚀 Rebuild and verify

> Steps and expected results are `traced`: written from the RouterOS 7 manual, not yet run.

**You need:** the GNS3 project [`GNS3/LAB-12-MTCRE/LAB-12-MTCRE.gns3`](../GNS3/LAB-12-MTCRE/LAB-12-MTCRE.gns3) with four CHR routers, a GNS3 switch and PC1 to PC4. The routers use the VirtualBox VMs `OSPF-R1` to `OSPF-R4`, and `ether1` is attached to the host-only network for management.

1. Apply section 1 on all routers (addresses), then section 2 (OSPF) **with R4 last**.
   ✅ `/routing ospf neighbor print` on R1 shows R2 (`ptp`), R3, R4 with state `Full`, and R2 on the switch as `2-Way`.
2. `/routing ospf interface print` on each router.
   ✅ On the switch segment: R4 `dr`, R3 `bdr`, R1 and R2 `dr-other`. If not, see the restart note in section 3.
3. `/ip route print where ospf` on R1.
   ✅ `192.168.2.0/24`, `.3.0/24`, `.4.0/24` and the other loopbacks with flag `o`. To LAN 2 two paths (ECMP): via `10.0.12.2` and `10.0.0.2`.
4. Apply section 4 (cost 5 on the `ptp` link).
   ✅ R1 now reaches LAN 2 only via `10.0.12.2`.
5. `/routing ospf lsa print`.
   ✅ Four `router` LSAs and one `network` LSA (from the DR).
6. Start Wireshark on R3's switch link, then disable R2 `ether2`.
   ✅ Hellos every 10 s; after about 40 s R3 removes R2 as neighbor; R1 still reaches LAN 2 over the `ptp` link.
7. PC1 `ping 192.168.4.10`.
   ✅ Replies.

**Reset:** `/routing ospf interface-template remove [find]`, then areas and instance; or roll back to a backup.

## 🔧 Configuration

### 1. Addresses (example R1; R2–R4 follow the table)

```routeros
/system identity set name=CHR-R1
/interface bridge add name=loopback
/ip address add address=192.168.56.81/24 interface=ether1 comment=MGMT
/ip address add address=10.255.255.1/32 interface=loopback
/ip address add address=10.0.0.1/24 interface=ether2 comment=SWITCH
/ip address add address=10.0.12.1/30 interface=ether3 comment=PTP-R2
/ip address add address=192.168.1.1/24 interface=ether4 comment=LAN1
```

R3 and R4 have no `ether3` address.

### 2. OSPF instance, area and interfaces

```routeros
# On every router, with its own router-id (10.255.255.N)
/routing ospf instance add name=ospf-1 version=2 router-id=10.255.255.1
/routing ospf area add name=backbone area-id=0.0.0.0 instance=ospf-1
/routing ospf interface-template add area=backbone interfaces=ether2 type=broadcast comment=SWITCH
/routing ospf interface-template add area=backbone interfaces=loopback,ether4 passive comment=PASSIVE

# Only R1 and R2
/routing ospf interface-template add area=backbone interfaces=ether3 type=ptp comment=PTP
```

### 3. DR and BDR priorities

```routeros
# CHR-R4
/routing ospf interface-template set [find comment=SWITCH] priority=200
# CHR-R3
/routing ospf interface-template set [find comment=SWITCH] priority=150
# CHR-R1 and CHR-R2
/routing ospf interface-template set [find comment=SWITCH] priority=10
```

The election is not preemptive. If roles do not match, restart OSPF on all four routers, R4 first:

```routeros
/routing ospf instance disable ospf-1
/routing ospf instance enable ospf-1
```

### 4. Cost on the point-to-point link (R1 and R2)

```routeros
/ip route print where dst-address=192.168.2.0/24
/routing ospf interface-template set [find comment=PTP] cost=5
/ip route print where dst-address=192.168.2.0/24
```

### Useful checks

```routeros
/routing ospf neighbor print
/routing ospf interface print
/routing ospf lsa print
/ip route print where ospf
```

## 📊 Results

To be filled after the lab run.

| Test | Expected | Recorded |
|---|---|---|
| R1 neighbors | R2 `Full` (ptp), R3 and R4 `Full`, R2 on switch `2-Way` | pending |
| Roles on switch | R4 DR, R3 BDR | pending |
| R1 to LAN 2, equal cost | ECMP via `10.0.12.2` and `10.0.0.2` | pending |
| R1 to LAN 2, ptp cost 5 | Only via `10.0.12.2` | pending |
| LSDB | 4 router LSAs, 1 network LSA | pending |
| Hello interval in Wireshark | 10 s | pending |
| R2 switch link down | Neighbor lost after about 40 s, LAN 2 still reachable | pending |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| No neighbors | Interface not matched by a template, or passive | `/routing ospf interface print` |
| Stuck in `ExStart` / `Exchange` | MTU differs between neighbors | Same MTU on both sides |
| Neighbor never appears | Hello or dead interval, area or subnet differs | Compare templates on both routers |
| Wrong DR | Election is not preemptive | Restart OSPF, highest priority first |
| Duplicate router ID warning | Same `router-id` on two routers | Unique loopback address per router |

## ⚠️ Limitations

- One area only; multi-area behaviour is in LAB-13.
- No OSPF authentication is configured.

## 💡 Lessons learned

To be written after the lab run.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **OSPF** | A routing protocol where routers share a map of links and each computes best paths. |
| **Link-state** | Routers share descriptions of their links, not finished routes. |
| **LSA / LSDB** | One link description / the database of all of them. |
| **SPF (Dijkstra)** | The algorithm that finds the shortest paths in the map. |
| **Hello / dead interval** | How often hellos are sent / how long silence means a neighbor is gone. |
| **Neighbor / adjacency** | A router seen via hellos / one with a synchronized database (`Full`). |
| **DR / BDR / DROther** | Leader / backup leader / other routers on a shared segment. |
| **Router ID** | A unique 32-bit number naming each OSPF router, written like an IP address. |
| **Area / backbone** | A group of routers sharing one LSDB / area `0.0.0.0`. |
| **Cost** | OSPF's per-link metric; the lowest total wins. |
| **Passive interface** | Advertised in OSPF but sends no hellos. |
| **Multicast `224.0.0.5` / `.6`** | All OSPF routers / DR and BDR only. |
| **Loopback** | A virtual interface that is always up; holds the router ID address. |

## 🗂️ Files

| File | Content |
|---|---|
| `Topology.png` | GNS3 topology |
| `LAB-12-R1.rsc` … `LAB-12-R4.rsc` | Router exports (after the run) |

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-11](../LAB-11%20VLAN%20and%20Switch%20Chip%20on%20hAP%20lite/) · Next: [LAB-13 — OSPF Multi-Area and Redistribution](../LAB-13%20OSPF%20Multi-Area%20and%20Redistribution/)
