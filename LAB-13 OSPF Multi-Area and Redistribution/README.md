# LAB-13 — OSPF Multi-Area and Redistribution

**Five routers in three areas, with border routers summarizing between areas and one router injecting outside routes as type 1 and type 2 externals.**

**Status:** Planned · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.21.5, VPCS, WinBox · **Evidence:** traced (commands written from the RouterOS 7 manual, not run yet)
**Skills:** MTCRE Module 4: OSPF network structure, areas, router types (internal, backbone, ABR, ASBR), LSA types 3, 4, 5, external route distribution (type 1 and type 2), default route origination, routing filters

<!-- Add Topology.png from GNS3 after the lab run -->

## 📝 Plain summary

One big OSPF area works, but every router must know every link, and any change anywhere makes every router recalculate. **Areas** split the network into parts; only short summaries cross between them. This lab builds three areas in a chain, then lets one router bring in routes that did not come from OSPF (**redistribution**) and compares the two ways OSPF can price those outside routes.

| Part | What is done | Expected result |
|---|---|---|
| A | Area 1 (R1, R2), backbone area 0 (R2, R3, R4), area 2 (R4, R5) | All LANs reachable; R2 and R4 are ABRs |
| B | Read the LSDB on R1, R3 and R5 | Type 1 and 2 inside each area, type 3 summaries from ABRs |
| C | R5 redistributes static routes `172.20.1.0/24` (type 1) and `172.20.2.0/24` (type 2) | R5 is an ASBR: type 5 LSAs everywhere, type 4 from ABRs |
| D | Compare metrics on R1 | Type 1 metric grows with distance from R5; type 2 stays 20 |
| E | R3 originates a default route | `0.0.0.0/0` via OSPF on all routers |

## 🗺️ Topology

```text
  Area 1                Area 0 (backbone)                 Area 2
  PC1                         PC3                         PC5
   |                           |                           |
 CHR-R1 ---- 10.1.12.0/30 ---- CHR-R2 ---- 10.0.23.0/30 ---- CHR-R3 ---- 10.0.34.0/30 ---- CHR-R4 ---- 10.2.45.0/30 ---- CHR-R5
 internal                      ABR 0/1                     backbone                        ABR 0/2                  ASBR
                                                           (default origin)                                     172.20.1.0/24, 172.20.2.0/24
```

### Addressing

| Router | Router ID / `loopback` | Links (all `ptp`) | LANs | Role |
|---|---|---|---|---|
| CHR-R1 | `10.255.255.1` | `ether2` `10.1.12.1/30` | `ether4` `192.168.16.1/24` (PC1), bridges `lan17`–`lan19` `192.168.17-19.1/24` | Internal, area 1 |
| CHR-R2 | `10.255.255.2` | `ether2` `10.1.12.2/30` (area 1), `ether3` `10.0.23.1/30` (area 0) | | ABR |
| CHR-R3 | `10.255.255.3` | `ether2` `10.0.23.2/30`, `ether3` `10.0.34.1/30` | `ether4` `192.168.3.1/24` (PC3) | Backbone, default route origin |
| CHR-R4 | `10.255.255.4` | `ether2` `10.0.34.2/30` (area 0), `ether3` `10.2.45.1/30` (area 2) | | ABR |
| CHR-R5 | `10.255.255.5` | `ether2` `10.2.45.2/30` | `ether4` `192.168.5.1/24` (PC5) | Area 2, ASBR |

Management: `ether1` `192.168.56.10N/24` (N = router number), not in OSPF. ABR loopbacks go in area 0. The four R1 LANs `192.168.16.0`–`19.0/24` are used for summarization in LAB-14.

## 📚 Theory

### Why areas

Every router in an area holds the full LSDB of that area and runs SPF when it changes. Areas limit that work: a change in area 2 reaches area 1 only as a changed summary, and routers in area 1 do not run a full SPF for it. All areas must touch **area 0** (the backbone); traffic between areas goes through it.

### Router types

| Type | Definition | Here |
|---|---|---|
| Internal | All interfaces in one area | R1, R5, R3 (backbone internal) |
| Backbone | At least one interface in area 0 | R2, R3, R4 |
| ABR (Area Border Router) | Interfaces in area 0 and another area | R2, R4 |
| ASBR (AS Boundary Router) | Injects routes from outside OSPF | R5 (and R3 for the default route) |

### LSA types across areas

| Type | Name | Created by | Flooded in |
|---|---|---|---|
| 1 | Router | Every router | Own area |
| 2 | Network | DR | Own area |
| 3 | Summary (network) | ABR | Into other areas: one per prefix, with cost |
| 4 | Summary (ASBR) | ABR | Tells other areas how to reach the ASBR |
| 5 | AS External | ASBR | Whole OSPF domain (except stub areas, LAB-14) |
| 7 | NSSA External | ASBR inside an NSSA | Only that NSSA (LAB-14) |

### External route types

| Type | Metric seen by other routers | Use |
|---|---|---|
| **Type 2** (`E2`, default) | Only the external metric set by the ASBR | One exit; internal distance does not matter |
| **Type 1** (`E1`) | External metric **plus** internal cost to the ASBR | Several exits; the nearest should win |

A type 1 route is preferred over a type 2 route to the same prefix, whatever the metrics.

### Redistribution in RouterOS 7

The OSPF instance property `redistribute=` lists the route sources to export (`connected`, `static`, `bgp` and others). `originate-default=always|if-installed|never` advertises a default route. The external type and metric are set with a **routing filter** attached as `out-filter-chain`:

```text
if (dst == 172.20.1.0/24) { set ospf-ext-type type1; set ospf-ext-metric 20; accept }
```

The property names come from the RouterOS manual (Route Selection and Filters); confirm them on the router.

## 🚀 Rebuild and verify

> Steps and expected results are `traced`: written from the RouterOS 7 manual, not yet run.

**You need:** five CHR routers in a chain, PC1, PC3, PC5, the management Cloud.

1. Apply section 1 (addresses) and section 2 (areas, templates) on all routers.
   ✅ Every neighbor `Full` (all links `ptp`, no DR). PC1 `ping 192.168.5.10` replies.
2. On R1: `/routing ospf lsa print`.
   ✅ Type `router` LSAs from R1 and R2 only; type `summary-network` (type 3) LSAs from R2 for backbone and area 2 prefixes.
3. Apply section 3 (redistribution and filter on R5).
   ✅ R1 `/ip route print where dst-address in 172.20.0.0/16` shows both routes. LSDB on R1 has `external` (type 5) LSAs and a `summary-asbr` (type 4) for R5 from R2.
4. Compare `/ip route print detail where dst-address in 172.20.0.0/16` on R4 and on R1.
   ✅ `172.20.2.0/24` (type 2): metric 20 on both. `172.20.1.0/24` (type 1): higher on R1 than on R4.
5. Apply section 4 (default route from R3).
   ✅ `/ip route print where dst-address=0.0.0.0/0` on R1 and R5 shows an OSPF default via the path to R3.

**Reset:** remove the filter rules, then the templates, areas and instance on each router.

## 🔧 Configuration

### 1. Addresses (example R2; others follow the table)

```routeros
/system identity set name=CHR-R2
/interface bridge add name=loopback
/ip address add address=192.168.56.102/24 interface=ether1 comment=MGMT
/ip address add address=10.255.255.2/32 interface=loopback
/ip address add address=10.1.12.2/30 interface=ether2 comment=to-R1
/ip address add address=10.0.23.1/30 interface=ether3 comment=to-R3
```

Extra LANs on R1:

```routeros
/ip address add address=192.168.16.1/24 interface=ether4 comment=LAN16
:foreach n in={17;18;19} do={
  /interface bridge add name=("lan" . $n)
  /ip address add address=("192.168.$n.1/24") interface=("lan" . $n)
}
```

### 2. Areas and interface templates

```routeros
# Every router: instance with its own router-id
/routing ospf instance add name=ospf-1 version=2 router-id=10.255.255.N

# CHR-R1
/routing ospf area add name=area1 area-id=0.0.0.1 instance=ospf-1
/routing ospf interface-template add area=area1 interfaces=ether2 type=ptp
/routing ospf interface-template add area=area1 interfaces=loopback,ether4,lan17,lan18,lan19 passive

# CHR-R2 (ABR)
/routing ospf area add name=backbone area-id=0.0.0.0 instance=ospf-1
/routing ospf area add name=area1 area-id=0.0.0.1 instance=ospf-1
/routing ospf interface-template add area=area1 interfaces=ether2 type=ptp
/routing ospf interface-template add area=backbone interfaces=ether3 type=ptp
/routing ospf interface-template add area=backbone interfaces=loopback passive

# CHR-R3
/routing ospf area add name=backbone area-id=0.0.0.0 instance=ospf-1
/routing ospf interface-template add area=backbone interfaces=ether2,ether3 type=ptp
/routing ospf interface-template add area=backbone interfaces=loopback,ether4 passive

# CHR-R4 (ABR)
/routing ospf area add name=backbone area-id=0.0.0.0 instance=ospf-1
/routing ospf area add name=area2 area-id=0.0.0.2 instance=ospf-1
/routing ospf interface-template add area=backbone interfaces=ether2 type=ptp
/routing ospf interface-template add area=area2 interfaces=ether3 type=ptp
/routing ospf interface-template add area=backbone interfaces=loopback passive

# CHR-R5
/routing ospf area add name=area2 area-id=0.0.0.2 instance=ospf-1
/routing ospf interface-template add area=area2 interfaces=ether2 type=ptp
/routing ospf interface-template add area=area2 interfaces=loopback,ether4 passive

# Check
/routing ospf neighbor print
/routing ospf lsa print
```

### 3. Redistribution with type 1 and type 2 (R5)

```routeros
/ip route add dst-address=172.20.1.0/24 blackhole comment=EXT-E1
/ip route add dst-address=172.20.2.0/24 blackhole comment=EXT-E2

/routing filter rule add chain=ospf-out rule="if (dst == 172.20.1.0/24) { set ospf-ext-type type1; set ospf-ext-metric 20; accept }"
/routing filter rule add chain=ospf-out rule="if (dst == 172.20.2.0/24) { set ospf-ext-type type2; set ospf-ext-metric 20; accept }"
/routing filter rule add chain=ospf-out rule="reject"

/routing ospf instance set ospf-1 redistribute=static out-filter-chain=ospf-out
```

The two **blackhole** routes stand in for networks behind a partner; packets to them are dropped at R5, which is fine for checking routes. The final `reject` stops any other static route from leaking into OSPF.

```routeros
# CHR-R1 and CHR-R4
/ip route print detail where dst-address in 172.20.0.0/16
/routing ospf lsa print where type=external
```

### 4. Default route from R3

```routeros
# CHR-R3
/ip route add dst-address=0.0.0.0/0 blackhole comment=DEFAULT-STANDIN
/routing ospf instance set ospf-1 originate-default=if-installed

# CHR-R1
/ip route print where dst-address=0.0.0.0/0
```

`if-installed` advertises the default only while R3 itself has one; the blackhole stands in for a real internet uplink.

## 📊 Results

To be filled after the lab run.

| Test | Expected | Recorded |
|---|---|---|
| All neighbors | `Full` | pending |
| PC1 → PC5 | Replies | pending |
| R1 LSDB before redistribution | Types 1 and 3 only | pending |
| R1 LSDB after redistribution | Types 1, 3, 4, 5 | pending |
| `172.20.2.0/24` (E2) metric on R4 / R1 | 20 / 20 | pending |
| `172.20.1.0/24` (E1) metric on R4 / R1 | Lower on R4, higher on R1 | pending |
| Default route on R1 and R5 | Learned via OSPF | pending |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| ABR neighbor stuck | Area ID differs between the two ends of a link | Same `area-id` on both routers of each link |
| Area 2 routes missing in area 1 | ABR loopback or link not in area 0 | ABRs need an interface in the backbone |
| External routes not advertised | `redistribute` missing or filter rejects them | `/routing filter rule print`; `/routing ospf instance print` |
| Filter rule rejected | Property name differs in this build | Open **Routing → Filters → Rules** in WinBox and check the property list; record the right name here |
| Default route not sent | `if-installed` and no default on R3 | Add the stand-in route |

## ⚠️ Limitations

- External networks are blackhole routes, not real partner networks.
- All links are `ptp`; DR behaviour was covered in LAB-12.

## 💡 Lessons learned

To be written after the lab run.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **Area** | A group of OSPF routers that share one detailed map. |
| **Backbone (area 0)** | The central area every other area must connect to. |
| **ABR** | A router with interfaces in the backbone and another area. |
| **ASBR** | A router that brings routes from outside OSPF into it. |
| **Redistribution** | Advertising routes learned another way (static, connected) inside OSPF. |
| **LSA type 3, 4, 5** | Summary of a network / route to an ASBR / external route. |
| **E1 / E2** | External route whose metric includes / ignores the internal distance. |
| **Routing filter** | RouterOS rules that accept, reject or change routes. |
| **Blackhole route** | A route that silently drops matching packets. |
| **Default route** | The route used when nothing more specific matches (`0.0.0.0/0`). |
| **Metric / cost** | The number OSPF uses to compare paths; lower wins. |

## 🗂️ Files

| File | Content |
|---|---|
| `Topology.png` | GNS3 topology (after the run) |
| `LAB-13-R1.rsc` … `LAB-13-R5.rsc` | Router exports (after the run) |

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-12](../LAB-12%20OSPF%20Single%20Area/) · Next: [LAB-14 — OSPF Stub, NSSA, Virtual Link and Filters](../LAB-14%20OSPF%20Stub%2C%20NSSA%2C%20Virtual%20Link%20and%20Filters/)
