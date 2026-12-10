# LAB-01 — Static Routing and More Specific Routes

**Three routers in a triangle, where the most specific route always wins and a summary route catches the rest.**

**Status:** Planned · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.23.8, VPCS, WinBox · **Evidence:** topology and routers recorded (2026-12-11); lab steps traced (commands written from the RouterOS 7 manual, not run yet)
**Skills:** MTCRE Module 1: static routes, longest prefix match, summary routes, administrative distance, route flags

![LAB-01 GNS3 topology: CHR-R1, CHR-R2 and CHR-R3 in a triangle, one VPCS on each LAN](<Topology.png>)

## 📝 Plain summary

A router sends each packet using the route that describes the destination most exactly. This lab builds three routers joined in a triangle, gives router R1 a broad "summary" route and a narrow "specific" route to the same office, and shows that the narrow one is used until it is removed. It then adds a backup route with a worse distance and shows when that backup takes over.

| Part | What is done | Expected result |
|---|---|---|
| A | Address the triangle and the three LANs | Every router sees its own networks as connected routes |
| B | Static routes so all LANs reach each other | PC1, PC2, PC3 ping each other |
| C | Summary `/16` and specific `/24` to the same LAN | Traffic uses the `/24`; the `/16` only catches what the `/24` does not cover |
| D | Same destination, two distances | Distance 1 is active; distance 10 waits and takes over when the first is disabled |

## 🗺️ Topology

```text
                 PC2 192.168.2.10
                       |
                    ether4
                   CHR-R2
            ether2 /      \ ether3
      10.0.12.0/30          10.0.23.0/30
            ether2/          \ether3
     CHR-R1 ------------------- CHR-R3
      ether4  ether3  10.0.13.0/30  ether2  ether4
        |                                   |
  PC1 192.168.1.10                   PC3 192.168.3.10
```

### Addressing

| Device | Interface | Address | Link |
|---|---|---|---|
| CHR-R1 | `ether1` | `192.168.56.101/24` | Management (VirtualBox host-only, see LAB-00) |
| CHR-R1 | `ether2` | `10.0.12.1/30` | to R2 |
| CHR-R1 | `ether3` | `10.0.13.1/30` | to R3 |
| CHR-R1 | `ether4` | `192.168.1.1/24` | LAN 1 |
| CHR-R2 | `ether1` | `192.168.56.102/24` | Management |
| CHR-R2 | `ether2` | `10.0.12.2/30` | to R1 |
| CHR-R2 | `ether3` | `10.0.23.1/30` | to R3 |
| CHR-R2 | `ether4` | `192.168.2.1/24` | LAN 2 |
| CHR-R3 | `ether1` | `192.168.56.103/24` | Management |
| CHR-R3 | `ether2` | `10.0.13.2/30` | to R1 |
| CHR-R3 | `ether3` | `10.0.23.2/30` | to R2 |
| CHR-R3 | `ether4` | `192.168.3.1/24` | LAN 3 |
| PC1 / PC2 / PC3 | Ethernet | `192.168.1.10/24`, `192.168.2.10/24`, `192.168.3.10/24` | Gateway `.1` of each LAN |

The same triangle is reused in LAB-02 and LAB-03.

## 📚 Theory

### Connected and static routes

A router knows the networks on its own interfaces as **connected routes** (flags `DAc`: dynamic, active, connected). Every other network needs a route. A **static route** is written by hand: a destination prefix and a **gateway** (next-hop router). Flag `As` means active static.

### Longest prefix match (more specific route)

When several routes cover a destination, the router uses the one with the **longest prefix** (largest `/` number), whatever its distance. `192.168.3.0/24` is more specific than `192.168.0.0/16`, so a packet to `192.168.3.10` uses the `/24`. The `/16` is used only for addresses the `/24` does not cover, such as `192.168.7.1`.

### Administrative distance

**Distance** decides between routes with the **same** prefix. Lower wins: connected `0`, static `1` by default. A static route with `distance=10` stays inactive while a distance-1 route to the same prefix is usable. This is the simplest **floating (backup) route**.

### Order of decision

1. Longest prefix first.
2. Among equal prefixes: lowest distance.
3. Among equal prefix and distance: all of them are used together (ECMP, LAB-02).

### Route flags in RouterOS 7

| Flag | Meaning |
|---|---|
| `A` | Active: used for forwarding |
| `D` | Dynamic: created by the router, not by hand |
| `c` / `s` | Connected / static |
| `X` | Disabled |
| `+` | One of several ECMP routes |

### RouterOS v6 versus v7

The outline was written for v6. In v7 the commands for static routes are the same, but `/ip route print` shows the routing table with more columns and the flag `H` for hardware-offloaded routes. Use `/ip route print detail` to see distance, scope and target-scope.

## 🚀 Rebuild and verify

> Part A (topology and routers) is `recorded`: built and captured on 2026-12-11. Part B (the lab itself) is `traced`: written from the RouterOS 7 manual, not yet run.

**You need:** the three routers CHR-R1 to CHR-R3 built as in [LAB-00 — GNS3 and VirtualBox Setup](../LAB-00%20GNS3%20and%20VirtualBox%20Setup/) (VMs, GNS3 templates, management addresses `.101` to `.103`), WinBox, and three VPCS nodes on the GNS3 VM.

### Part A: topology and routers (recorded 2026-12-11)

1. **Build the canvas.** Place CHR-R1, CHR-R2, CHR-R3 and PC1 to PC3, then cable them as in the table below. The result is the topology image at the top of this page.

   | From | To |
   |---|---|
   | CHR-R1 `ether2` | CHR-R2 `ether2` |
   | CHR-R1 `ether3` | CHR-R3 `ether2` |
   | CHR-R2 `ether3` | CHR-R3 `ether3` |
   | CHR-R1 / R2 / R3 `ether4` | PC1 / PC2 / PC3 |

2. **Set up management** on each router as in [LAB-00 step 7](../LAB-00%20GNS3%20and%20VirtualBox%20Setup/#7-name-the-routers-and-set-their-management-address): identity `CHR-RN`, address `192.168.56.10N/24` on `ether1`, DHCP client removed.

3. **Check the cabling from RouterOS.** On each router:

   ```routeros
   /ip neighbor print
   ```

   ✅ Every router sees the other two on `ether1` (management) and one neighbour on each of `ether2` and `ether3`, matching the table above.

   | CHR-R1 |
   |---|
   | ![CHR-R1 neighbors: CHR-R2 on ether2, CHR-R3 on ether3](<R1 - Neighbor Print.png>) |
   | **CHR-R2** |
   | ![CHR-R2 neighbors: CHR-R1 on ether2, CHR-R3 on ether3](<R2 - Neighbor Print.png>) |
   | **CHR-R3** |
   | ![CHR-R3 neighbors: CHR-R1 on ether2, CHR-R2 on ether3](<R3 - Neighbor Print.png>) |

4. **Save a restore point** on each router. The file names carry the router name:

   ```routeros
   /system backup save name=before-LAB-01-CHR-R1
   /export file=before-LAB-01-CHR-R1
   ```

   | CHR-R1 | CHR-R2 | CHR-R3 |
   |---|---|---|
   | ![CHR-R1 backup and export](<R1 - Backup & Export.png>) | ![CHR-R2 backup and export](<R2 - Backup & Export.png>) | ![CHR-R3 backup and export](<R3 - Backup & Export.png>) |

   To go back to this point later: `/system backup load name=before-LAB-01-CHR-R1.backup`.

### Part B: run the lab (traced)

1. Apply sections 1 and 2 on all routers.
   ✅ `/ip route print` shows three `DAc` routes plus the static routes as `As`.
2. From PC1: `ping 192.168.2.10` and `ping 192.168.3.10`.
   ✅ Replies with `ttl=62` (two routers on the path).
3. Apply section 3 on R1, then `/ip route print where dst-address in 192.168.0.0/16` and `trace 192.168.3.10` from PC1.
   ✅ The `/24` route to R3 is used: second hop `10.0.13.2`.
4. Disable the `/24` route and trace again.
   ✅ Traffic follows the `/16` via R2: second hop `10.0.12.2`, then R3.
5. Apply section 4 and disable the distance-1 route.
   ✅ The distance-10 route becomes `As`; enable the first one again and it goes back to inactive.

**Reset:** `/system reset-configuration no-defaults=yes skip-backup=yes` on a CHR, then set `ether1` management again, or load the restore point from Part A step 4 (`/system backup load name=before-LAB-01-CHR-R1.backup`, one per router).

## 🔧 Configuration

### 1. Identity and addresses

```routeros
# CHR-R1
/system identity set name=CHR-R1
/ip address add address=192.168.56.101/24 interface=ether1 comment=MGMT
/ip address add address=10.0.12.1/30 interface=ether2 comment=to-R2
/ip address add address=10.0.13.1/30 interface=ether3 comment=to-R3
/ip address add address=192.168.1.1/24 interface=ether4 comment=LAN1

# CHR-R2
/system identity set name=CHR-R2
/ip address add address=192.168.56.102/24 interface=ether1 comment=MGMT
/ip address add address=10.0.12.2/30 interface=ether2 comment=to-R1
/ip address add address=10.0.23.1/30 interface=ether3 comment=to-R3
/ip address add address=192.168.2.1/24 interface=ether4 comment=LAN2

# CHR-R3
/system identity set name=CHR-R3
/ip address add address=192.168.56.103/24 interface=ether1 comment=MGMT
/ip address add address=10.0.13.2/30 interface=ether2 comment=to-R1
/ip address add address=10.0.23.2/30 interface=ether3 comment=to-R2
/ip address add address=192.168.3.1/24 interface=ether4 comment=LAN3
```

```text
PC1> ip 192.168.1.10/24 192.168.1.1
PC2> ip 192.168.2.10/24 192.168.2.1
PC3> ip 192.168.3.10/24 192.168.3.1
```

### 2. Static routes between all LANs

Each router reaches the other two LANs over the direct link.

```routeros
# CHR-R1
/ip route add dst-address=192.168.2.0/24 gateway=10.0.12.2 comment=LAN2-via-R2
/ip route add dst-address=192.168.3.0/24 gateway=10.0.13.2 comment=LAN3-via-R3
# CHR-R2
/ip route add dst-address=192.168.1.0/24 gateway=10.0.12.1 comment=LAN1-via-R1
/ip route add dst-address=192.168.3.0/24 gateway=10.0.23.2 comment=LAN3-via-R3
# CHR-R3
/ip route add dst-address=192.168.1.0/24 gateway=10.0.13.1 comment=LAN1-via-R1
/ip route add dst-address=192.168.2.0/24 gateway=10.0.23.1 comment=LAN2-via-R2

# Check
/ip route print
```

### 3. Summary route versus more specific route (R1)

R1 gets a summary of all `192.168.x.x` networks through R2. R2 already knows how to reach LAN 3.

```routeros
# CHR-R1
/ip route add dst-address=192.168.0.0/16 gateway=10.0.12.2 comment=SUMMARY-via-R2

# Which route does 192.168.3.10 use?
/ip route print where dst-address in 192.168.0.0/16
/tool traceroute 192.168.3.10 src-address=192.168.1.1 count=1

# Remove the specific route from use
/ip route disable [find comment=LAN3-via-R3]
/tool traceroute 192.168.3.10 src-address=192.168.1.1 count=1
/ip route enable [find comment=LAN3-via-R3]
```

Return traffic from R3 to LAN 1 still uses R3's own route to R1, so the path is **asymmetric** while the `/24` is disabled. That is normal and harmless here.

### 4. Backup route with a higher distance (R1)

```routeros
# CHR-R1: a second route to LAN 3, via R2, distance 10
/ip route add dst-address=192.168.3.0/24 gateway=10.0.12.2 distance=10 comment=LAN3-backup-via-R2
/ip route print detail where dst-address=192.168.3.0/24

/ip route disable [find comment=LAN3-via-R3]
/ip route print where dst-address=192.168.3.0/24
/ip route enable [find comment=LAN3-via-R3]
```

Expected: with both enabled, only `LAN3-via-R3` has flag `A`. With it disabled, `LAN3-backup-via-R2` becomes active.

## 📊 Results

To be filled after the lab run. Expected values are listed so the run can be compared against them.

| Test | Expected | Recorded |
|---|---|---|
| PC1 → PC3 with all routes | Replies, path R1 → R3 | pending |
| PC1 trace to PC3, `/24` enabled | Hop 2 `10.0.13.2` | pending |
| PC1 trace to PC3, `/24` disabled | Hop 2 `10.0.12.2` (via `/16`) | pending |
| Distance-1 route disabled | Distance-10 route becomes `A` | pending |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Ping across fails one way only | Return route missing on the far router | `/ip route print` on both ends |
| Static route shown without `A` | Gateway not reachable through a connected route | `/ping 10.0.13.2` from R1; check the cable and address |
| Trace still uses R3 after disabling the `/24` | Wrong route disabled | `/ip route print detail where comment~"LAN3"` |
| Disabling a link in GNS3 does not activate the backup | The local interface stays running, so the route stays active | Expected here; LAB-03 fixes it with `check-gateway` |

## ⚠️ Limitations

- Everything runs on virtual routers; the free CHR licence limits each interface to about 1 Mbps, which does not affect ping and traceroute tests.
- Failure is simulated by disabling a route, not by cutting a link. Link failure behaviour is covered in LAB-03.

## 💡 Lessons learned

To be written after the lab run.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **Route** | A rule saying "to reach this network, send to that next router". |
| **Prefix, `/24`, `/16`** | A network address and how many bits are fixed; a bigger number means a smaller, more specific network. |
| **Gateway / next hop** | The neighbour router a packet is handed to. |
| **Connected route** | A route the router creates itself for a network on its own interface. |
| **Static route** | A route typed in by hand. |
| **Summary route** | One broad route that covers many smaller networks. |
| **Longest prefix match** | The rule that the most specific matching route is used. |
| **Distance** | A preference number for routes with the same prefix; lower wins. |
| **Floating route** | A backup route with a higher distance that becomes active only when the main one is gone. |
| **Asymmetric routing** | Traffic going one way takes a different path than the replies. |
| **TTL** | A hop counter in each packet; each router lowers it by one. |
| **CHR / GNS3 / VPCS** | Virtual MikroTik router / network simulator / tiny simulated PC. |

## 🗂️ Files

| File | Content |
|---|---|
| `Topology.png` | GNS3 topology |
| `R1 - Neighbor Print.png`, `R2 - …`, `R3 - …` | `/ip neighbor print` on each router (Part A step 3) |
| `R1 - Backup & Export.png`, `R2 - …`, `R3 - …` | Restore point saved on each router (Part A step 4) |
| `LAB-01-R1.rsc`, `LAB-01-R2.rsc`, `LAB-01-R3.rsc` | Router exports (after the run) |

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-00 — GNS3 and VirtualBox Setup](../LAB-00%20GNS3%20and%20VirtualBox%20Setup/) · Next: [LAB-02 — ECMP and Gateway via Interface](../LAB-02%20ECMP%20and%20Gateway%20via%20Interface/)
