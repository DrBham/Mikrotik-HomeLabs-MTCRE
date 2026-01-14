# LAB-14 — OSPF Stub, NSSA, Virtual Link and Filters

**Shrinking what small areas must know, rescuing an area cut off from the backbone, running OSPF without multicast, and seeing what OSPF filters can and cannot hide.**

**Status:** Planned · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.21.5, VPCS, WinBox, Wireshark · **Evidence:** traced (commands written from the RouterOS 7 manual, not run yet)
**Skills:** MTCRE Module 4: area ranges (route aggregation), stub and totally stubby areas, NSSA and type 7 LSAs, virtual links and their limits, NBMA and multicast problems, OSPF routing filters and their limits

<!-- Add Topology.png from GNS3 after the lab run -->

## 📝 Plain summary

This lab finishes the OSPF module on the LAB-13 network. A border router first sums four networks into one advertisement. A small area is then told it does not need the outside world's details, only a default route. That same area is next allowed to bring in its own outside routes anyway (NSSA). A new area that is not connected to the backbone is rescued with a **virtual link**. One link is switched to a mode without multicast, and finally a filter shows that OSPF can stop a route being used but cannot stop it being known.

| Part | What is done | Expected result |
|---|---|---|
| A | Area range `192.168.16.0/22` on R2 | R3 sees one `/22` instead of four `/24` |
| B | Area 1 stub, then totally stubby | R1 loses the type 5 routes, then the type 3 routes too; keeps a default via R2 |
| C | Area 1 as NSSA; R1 redistributes `172.21.1.0/24` | Type 7 in area 1, translated to type 5 by R2 |
| D | R6 in area 3 behind R5; virtual link R4–R5 across area 2 | Area 3 reachable only after the virtual link is up |
| E | R2–R3 link as `nbma` with static neighbors | Unicast hellos in Wireshark; adjacency `Full` |
| F | In-filter on R1 rejects `192.168.5.0/24` | Route gone from R1's table, LSA still in R1's LSDB |

## 🗺️ Topology

The [LAB-13](../LAB-13%20OSPF%20Multi-Area%20and%20Redistribution/) chain plus R6 in area 3.

```text
  Area 1            Area 0                    Area 2                   Area 3
 CHR-R1 ---- CHR-R2 ---- CHR-R3 ---- CHR-R4 ---- CHR-R5 ---- 10.3.56.0/30 ---- CHR-R6
 LANs 192.168.16-19   ABR        PC3      ABR      ABR via vlink           PC6 192.168.6.0/24
                                              <== virtual link (transit area 2) ==>
```

### Addressing

Same as LAB-13, plus:

| Router | Item | Value |
|---|---|---|
| CHR-R5 | `ether3` | `10.3.56.1/30` (area 3) |
| CHR-R6 | `ether1` | `192.168.56.106/24` management |
| CHR-R6 | `loopback` / router ID | `10.255.255.6/32` |
| CHR-R6 | `ether2` | `10.3.56.2/30` (area 3) |
| CHR-R6 | `ether4` | `192.168.6.1/24` (PC6 `.10`) |
| CHR-R1 | Static stand-in for part C | `172.21.1.0/24 blackhole` |

## 📚 Theory

### Area range (route aggregation)

An ABR normally sends one type 3 LSA per prefix. An **area range** on the ABR replaces all prefixes inside it with one summary. `192.168.16.0/24` to `19.0/24` fit in `192.168.16.0/22`. Fewer LSAs and fewer route changes reach other areas: if `192.168.18.0/24` flaps, the `/22` stays. Ranges work only on the ABR and only for that area's routes. `advertise=no` hides the whole range instead.

### Stub areas

| Area type | Type 3 (other areas) | Type 5 (external) | Default route |
|---|---|---|---|
| Normal | Yes | Yes | Only if originated |
| **Stub** | Yes | No | ABR injects one as type 3 |
| **Totally stubby** (`no-summaries` on the ABR) | No (except default) | No | ABR injects one as type 3 |
| **NSSA** | Yes | No, but own externals as type 7 | Optional |

All routers in the area must agree on the stub/NSSA setting, or they will not become neighbors. Stub areas cannot contain an ASBR and cannot be transit for a virtual link.

### NSSA and type 7

An **NSSA** (Not-So-Stubby Area) blocks type 5 from outside but lets a local ASBR inject externals as **type 7** LSAs, which stay inside the NSSA. The ABR **translates** them into type 5 for the rest of the domain.

### Virtual link

Every area must touch area 0. If area 3 is attached only to area 2, its routes do not reach the rest. A **virtual link** is a logical backbone connection between two ABRs across a **transit area** (here area 2), making R5 part of area 0. Limits: the transit area cannot be stub or NSSA; it is a repair tool, not a design goal.

### NBMA and multicast

OSPF finds neighbors with multicast hellos. Some networks cannot carry multicast (old Frame Relay, some wireless and VPN services). Interface type **`nbma`** sends hellos by **unicast** to neighbors configured by hand (`/routing ospf static-neighbor`, address written as `IP%interface`); DR election still happens. `ptmp` is the alternative without DR election.

### What OSPF filters can do

All routers in an area must hold the same LSDB, so OSPF cannot filter LSAs inside an area. RouterOS 7 offers:

| Filter point | Effect | Limit |
|---|---|---|
| Instance input filter | Stops OSPF routes being **installed** on this router | LSAs still flooded and known; other routers unaffected |
| Instance `out-filter-chain` | Controls which routes are **redistributed** | Only external routes |
| Area range `advertise=no` | Hides prefixes at the ABR | Only between areas |

The input filter property is named `in-filter-chain` in many 7.x builds; the manual's reference lists `in-filter`. Check with `/routing ospf instance set ospf-1 ` and the Tab key.

## 🚀 Rebuild and verify

> Steps and expected results are `traced`: written from the RouterOS 7 manual, not yet run.

**You need:** the LAB-13 network (sections 1–4 done), a sixth CHR for R6, PC6, Wireshark.

1. Section 1 (area range on R2). R3 `/ip route print where dst-address in 192.168.16.0/20`.
   ✅ One route `192.168.16.0/22`; no `/24` entries.
2. Section 2 (stub, then totally stubby).
   ✅ Stub: R1 has no `172.20.x.x` routes, has `0.0.0.0/0` via R2. Totally stubby: R1 has only area 1 routes and the default.
3. Section 3 (NSSA with R1 as ASBR).
   ✅ R1 LSDB shows type `nssa` for `172.21.1.0/24`; R3 LSDB shows it as `external`; R3 routes it via R2.
4. Section 4: add R6 and area 3 without the virtual link.
   ✅ R5 ↔ R6 `Full`, but R3 has no `192.168.6.0/24`.
5. Add the virtual link.
   ✅ `/routing ospf neighbor print` on R4 shows R5 over the virtual link; R3 learns `192.168.6.0/24`; PC3 pings PC6.
6. Section 5 (NBMA) with Wireshark on the R2–R3 link.
   ✅ Hellos to `10.0.23.2` / `10.0.23.1` instead of `224.0.0.5`; neighbors `Full`.
7. Section 6 (filter on R1).
   ✅ R1 has no route to `192.168.5.0/24`, `/routing ospf lsa print` on R1 still lists R5's LSAs. R2 still routes to it.

**Reset:** undo each section in reverse order, or restore the LAB-13 exports.

## 🔧 Configuration

### 1. Area range on the ABR (R2)

```routeros
/routing ospf area range add area=area1 prefix=192.168.16.0/22 advertise=yes
# CHR-R3
/ip route print where dst-address in 192.168.16.0/20
```

### 2. Stub, then totally stubby (R1 and R2)

```routeros
# CHR-R1 and CHR-R2
/routing ospf area set area1 type=stub
# CHR-R1
/ip route print where ospf

# Totally stubby: only on the ABR (R2)
/routing ospf area set area1 no-summaries
# CHR-R1
/ip route print where ospf
```

### 3. NSSA with a local ASBR (R1 and R2)

```routeros
# CHR-R2: undo totally stubby
/routing ospf area set area1 !no-summaries
# CHR-R1 and CHR-R2
/routing ospf area set area1 type=nssa

# CHR-R1
/ip route add dst-address=172.21.1.0/24 blackhole comment=NSSA-EXT
/routing ospf instance set ospf-1 redistribute=static

# Checks
/routing ospf lsa print
```

If `!no-summaries` is not accepted, use `/routing ospf area set area1 no-summaries=no` or untick it in WinBox.

### 4. Area 3 and the virtual link

```routeros
# CHR-R6
/system identity set name=CHR-R6
/interface bridge add name=loopback
/ip address add address=192.168.56.106/24 interface=ether1
/ip address add address=10.255.255.6/32 interface=loopback
/ip address add address=10.3.56.2/30 interface=ether2
/ip address add address=192.168.6.1/24 interface=ether4
/routing ospf instance add name=ospf-1 version=2 router-id=10.255.255.6
/routing ospf area add name=area3 area-id=0.0.0.3 instance=ospf-1
/routing ospf interface-template add area=area3 interfaces=ether2 type=ptp
/routing ospf interface-template add area=area3 interfaces=loopback,ether4 passive

# CHR-R5
/ip address add address=10.3.56.1/30 interface=ether3
/routing ospf area add name=area3 area-id=0.0.0.3 instance=ospf-1
/routing ospf interface-template add area=area3 interfaces=ether3 type=ptp

# Before the virtual link: R3 cannot see 192.168.6.0/24
# Virtual link, R5 side (needs a backbone area)
/routing ospf area add name=backbone area-id=0.0.0.0 instance=ospf-1
/routing ospf interface-template add area=backbone type=virtual-link \
    vlink-transit-area=area2 vlink-neighbor-id=10.255.255.4

# Virtual link, R4 side
/routing ospf interface-template add area=backbone type=virtual-link \
    vlink-transit-area=area2 vlink-neighbor-id=10.255.255.5

# Check (R4, R3)
/routing ospf neighbor print
/ip route print where dst-address=192.168.6.0/24
```

### 5. NBMA on the R2–R3 link

```routeros
# CHR-R2
/routing ospf interface-template set [find interfaces=ether3] type=nbma
/routing ospf static-neighbor add address=10.0.23.2%ether3 area=backbone
# CHR-R3
/routing ospf interface-template set [find interfaces=ether2] type=nbma
/routing ospf static-neighbor add address=10.0.23.1%ether2 area=backbone

# Check
/routing ospf neighbor print
/routing ospf interface print
```

R3's `ether2` and `ether3` share one template from LAB-13. Split it first so only `ether2` changes:

```routeros
# CHR-R3
/routing ospf interface-template set [find interfaces~"ether2"] interfaces=ether3
/routing ospf interface-template add area=backbone interfaces=ether2 type=nbma
```

Return both sides to `type=ptp` and remove the static neighbors after the test.

### 6. Input filter (R1)

```routeros
/routing filter rule add chain=ospf-in rule="if (dst == 192.168.5.0/24) { reject }"
/routing filter rule add chain=ospf-in rule="accept"
/routing ospf instance set ospf-1 in-filter-chain=ospf-in

/ip route print where dst-address=192.168.5.0/24
/routing ospf lsa print
```

If `in-filter-chain` is rejected, use `in-filter=ospf-in` and note it in this README. In a totally stubby or NSSA area R1 may only have a default route to `192.168.5.0/24`; set area 1 back to `type=default` before this test to see the specific route disappear.

## 📊 Results

To be filled after the lab run.

| Test | Expected | Recorded |
|---|---|---|
| R3 view of R1's LANs with range | One `/22` | pending |
| R1 in stub area | No `172.20.x.x`, default via R2 | pending |
| R1 in totally stubby area | Only area 1 routes + default | pending |
| NSSA external on R3 | `172.21.1.0/24` via R2, type 5 | pending |
| Area 3 without / with virtual link | Missing / reachable | pending |
| NBMA hellos | Unicast, neighbors `Full` | pending |
| R1 in-filter | Route gone, LSA still present | pending |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| R1 and R2 lose adjacency after stub change | Area type set on one side only | Same `type=` on every router in the area |
| Range has no effect | Range set on a non-ABR, or wrong area | Configure on R2 for `area1` |
| Virtual link stays down | Transit area is stub/NSSA, or neighbor ID wrong | Area 2 must be `default`; use router IDs, not interface addresses |
| NBMA neighbor never forms | Static neighbor missing on one side, or wrong `%interface` | Both sides need a static neighbor |
| Filter removes route on other routers | Not possible: input filters act locally | Check where the filter is attached |

## ⚠️ Limitations

- External networks are blackhole routes.
- NBMA is simulated on Ethernet, which does carry multicast; the lab shows the mechanism, not a network that needs it.
- The order of parts matters: area 1 cannot be stub and NSSA at the same time.

## 💡 Lessons learned

To be written after the lab run.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **Area range** | One summary route advertised by an ABR instead of many smaller ones. |
| **Aggregation / summarization** | Combining several prefixes into one shorter prefix. |
| **Stub area** | An area that receives no external (type 5) routes, only a default. |
| **Totally stubby** | A stub area that also receives no inter-area (type 3) routes. |
| **NSSA** | A stub-like area that may still inject its own external routes as type 7. |
| **Type 7 / translation** | NSSA external LSA / the ABR turning it into type 5. |
| **Virtual link** | A logical backbone link between two ABRs through another area. |
| **Transit area** | The area a virtual link passes through. |
| **NBMA** | A network type without broadcast or multicast; neighbors set by hand. |
| **Static neighbor** | A neighbor address configured manually for NBMA. |
| **Unicast / multicast** | Sent to one address / to a group address. |
| **In-filter** | A filter that decides which OSPF routes this router installs. |

## 🗂️ Files

| File | Content |
|---|---|
| `Topology.png` | GNS3 topology (after the run) |
| `LAB-14-R1.rsc` … `LAB-14-R6.rsc` | Router exports (after the run) |

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-13](../LAB-13%20OSPF%20Multi-Area%20and%20Redistribution/)
