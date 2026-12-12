# LAB-01 — Static Routing and More Specific Routes

**Three routers in a triangle, where the most specific route always wins and a summary route catches the rest.**

**Status:** Completed · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.23.8, VPCS, WinBox 4 · **Evidence:** recorded (2026-12-11): every step below was run and captured
**Skills:** MTCRE Module 1: static routes, longest prefix match, summary routes, administrative distance, route flags

## 📝 Plain summary

A router sends each packet using the route that describes the destination most exactly. This lab builds three routers joined in a triangle, gives router R1 a broad "summary" route and a narrow "specific" route to the same office, and shows that the narrow one is used until it is removed. It then adds a backup route with a worse distance and shows when that backup takes over.

| Stage | What is done | Recorded result |
|---|---|---|
| Addresses | Address the triangle and the three LANs | Every router sees its own networks as connected routes |
| Static routes | Routes so all LANs reach each other | PC1, PC2, PC3 ping each other, `ttl=62` |
| Summary vs specific | Summary `/16` and specific `/24` to the same LAN | Traffic uses the `/24`; with the `/24` disabled, the `/16` sends it via R2 |
| Distance | Same destination, distance 1 and distance 10 | Distance 1 is active; distance 10 takes over only while the first is disabled |

## 🗺️ Topology

![LAB-01 GNS3 topology: CHR-R1, CHR-R2 and CHR-R3 in a triangle, one VPCS on each LAN](<Topology.png>)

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

**Why 12, 13, then 23?** The third number of each link subnet names the two routers at its ends: `10.0.12.0/30` joins R1 and R2, `10.0.13.0/30` joins R1 and R3, `10.0.23.0/30` joins R2 and R3. The lower-numbered router takes `.1` and the other takes `.2`. So `10.0.23.1` reads as "R2, on its link to R3" without looking anything up. Any unique, non-overlapping subnets would work just as well; this numbering only makes routing tables easier to read.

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

WinBox 4 shows the same flags in capitals in the first column: `DAC` for a connected route, `AS` for an active static route, `S` for a static route that is valid but not used, `XS` for a disabled static route.

### Symbols in the ping and trace output

The PCs print short codes. This line from PC1, before any static route, uses most of them:

```text
*192.168.1.1 icmp_seq=1 ttl=64 time=8.173 ms (ICMP type:3, code:0, Destination network unreachable)
```

| Symbol | Meaning |
|---|---|
| `*` before an address | Not a normal reply: the device with this address sent back an ICMP message about the packet. Here `192.168.1.1` (R1) reports the problem |
| `*` alone in a trace | No answer arrived in time for that try (not seen in this lab) |
| `icmp_seq=1` | Number of the ping: first, second, third and so on |
| `ttl=64` | Hops the reply had left when it arrived. RouterOS and VPCS start at 64, so `64` means no router in between and `62` means two |
| `time=8.173 ms` | Time for the packet to go out and the answer to come back |
| `1`, `2`, `3` at the start of a trace line | Hop number: 1 is the PC's own gateway, 2 the next router, the last one is the destination |
| Three times on one trace line | Each hop is tried three times |
| `type:3` | "Destination unreachable"; the code says why |
| `code:0` | **Network** unreachable: that router has no route to the destination network |
| `code:1` | **Host** unreachable: the router knows the network, but the host does not answer (not seen in this lab) |
| `code:3` | **Port** unreachable: the packet reached the destination, but nothing listens on that port. Normal at the end of a trace |

To read an error line, look up the address after `*` in the [Addressing](#addressing) table. That device reports the problem, and the message is about the destination you typed.

### Symbols in the commands

| Symbol | Meaning |
|---|---|
| `#` | Comment; the router ignores the line |
| `[find comment=LAN3-via-R3]` | Selects the entry with that comment, so no item number is needed |
| `.10N`, `CHR-RN` | `N` stands for the router number: 1, 2 or 3 |
| `PC1>` | Prompt of the VPCS console; type only what follows it |
| `<SYSTEM_ID>` | Placeholder for a private value that was removed |

### RouterOS v6 versus v7

The outline was written for v6. In v7 the commands for static routes are the same, but `/ip route print` shows the routing table with more columns and the flag `H` for hardware-offloaded routes. Use `/ip route print detail` to see distance, scope and target-scope.

## 🚀 Rebuild and verify

> Every step on this page was run on 2026-12-11 and captured in the screenshots shown (`recorded`). The steps use WinBox; the same settings as RouterOS commands are in [Configuration](#-configuration).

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

### Part B: run the lab (recorded 2026-12-11)

1. **Add the link and LAN addresses.** On each router open IP → Addresses → **New**, fill in Address, Interface and Comment, then **OK**. Use the [Addressing](#addressing) table.

   | Router | Address | Interface | Comment |
   |---|---|---|---|
   | CHR-R1 | `10.0.12.1/30`, `10.0.13.1/30`, `192.168.1.1/24` | `ether2`, `ether3`, `ether4` | `to-R2`, `to-R3`, `LAN1` |
   | CHR-R2 | `10.0.12.2/30`, `10.0.23.1/30`, `192.168.2.1/24` | `ether2`, `ether3`, `ether4` | `to-R1`, `to-R3`, `LAN2` |
   | CHR-R3 | `10.0.13.2/30`, `10.0.23.2/30`, `192.168.3.1/24` | `ether2`, `ether3`, `ether4` | `to-R1`, `to-R2`, `LAN3` |

   | Before (only the management address) | New address |
   |---|---|
   | ![CHR-R1 addresses before: only 192.168.56.101/24](<R1 - Addresses Before.png>) | ![CHR-R1 new address 10.0.12.1/30 on ether2, comment to-R2](<R1 - New Address.png>) |
   | ![CHR-R2 addresses before: only 192.168.56.102/24](<R2 - Addresses Before.png>) | ![CHR-R2 new address 10.0.12.2/30 on ether2, comment to-R1](<R2 - New Address.png>) |
   | ![CHR-R3 addresses before: only 192.168.56.103/24](<R3 - Addresses Before.png>) | |

   ✅ Each router now has four addresses:

   | CHR-R1 | CHR-R2 | CHR-R3 |
   |---|---|---|
   | ![CHR-R1 addresses after: to-R2, to-R3, LAN1, MGMT](<R1 - Addresses After.png>) | ![CHR-R2 addresses after: to-R1, to-R3, LAN2, MGMT](<R2 - Addresses After.png>) | ![CHR-R3 addresses after: to-R1, to-R2, LAN3, MGMT](<R3 - Addresses After.png>) |

2. **Check the connected routes.** Open IP → Routes on each router.

   ✅ Four `DAC` routes per router, distance `0`: the management network, the two links and the LAN.

   | CHR-R1 |
   |---|
   | ![CHR-R1 routes: four DAC routes](<R1 - Connected Routes.png>) |
   | **CHR-R2** |
   | ![CHR-R2 routes: four DAC routes](<R2 - Connected Routes.png>) |
   | **CHR-R3** |
   | ![CHR-R3 routes: four DAC routes](<R3 - Connected Routes.png>) |

3. **Give the PCs their addresses.** In each VPCS console:

   ```text
   PC1> ip 192.168.1.10/24 192.168.1.1
   PC2> ip 192.168.2.10/24 192.168.2.1
   PC3> ip 192.168.3.10/24 192.168.3.1
   ```

   | PC1 | PC2 | PC3 |
   |---|---|---|
   | ![PC1 show ip: 192.168.1.10/24, gateway 192.168.1.1](<PC1 - IP.png>) | ![PC2 show ip: 192.168.2.10/24, gateway 192.168.2.1](<PC2 - IP.png>) | ![PC3 show ip: 192.168.3.10/24, gateway 192.168.3.1](<PC3 - IP.png>) |

   ✅ Before any static route, each PC reaches its own gateway, but another LAN fails with *Destination network unreachable*: the router has no route to it yet.

   | PC1 | PC2 |
   |---|---|
   | ![PC1 pings 192.168.1.1 fine; 192.168.3.10 gets Destination network unreachable](<PC1 - Ping Before Routes.png>) | ![PC2 pings 192.168.2.1 fine; 192.168.1.10 gets Destination network unreachable](<PC2 - Ping Before Routes.png>) |

4. **Add the static routes.** On each router open IP → Routes → **New**, fill in Dst. Address, Gateway and Comment, then **OK**. Leave Distance empty (default `1`).

   | Router | Dst. Address | Gateway | Comment |
   |---|---|---|---|
   | CHR-R1 | `192.168.2.0/24` | `10.0.12.2` | `LAN2-via-R2` |
   | CHR-R1 | `192.168.3.0/24` | `10.0.13.2` | `LAN3-via-R3` |
   | CHR-R2 | `192.168.1.0/24` | `10.0.12.1` | `LAN1-via-R1` |
   | CHR-R2 | `192.168.3.0/24` | `10.0.23.2` | `LAN3-via-R3` |
   | CHR-R3 | `192.168.1.0/24` | `10.0.13.1` | `LAN1-via-R1` |
   | CHR-R3 | `192.168.2.0/24` | `10.0.23.1` | `LAN2-via-R2` |

   The route `LAN2-via-R2` on CHR-R1, opened again after **OK**. The green labels at the bottom say it is active and static; Distance `1`, Scope `30` and Target Scope `10` are the defaults:

   ![CHR-R1 route 192.168.2.0/24 via 10.0.12.2, comment LAN2-via-R2, status ACTIVE STATIC](<R1 - New Route.png>)

   ✅ Two `AS` routes per router, distance `1`:

   | CHR-R1 |
   |---|
   | ![CHR-R1 routes: LAN2-via-R2 and LAN3-via-R3 active static](<R1 - Static Routes.png>) |
   | **CHR-R2** |
   | ![CHR-R2 routes: LAN1-via-R1 and LAN3-via-R3 active static](<R2 - Static Routes.png>) |
   | **CHR-R3** |
   | ![CHR-R3 routes: LAN1-via-R1 and LAN2-via-R2 active static](<R3 - Static Routes.png>) |

5. **Test end to end.** Ping each other PC from every PC, then trace from PC1 to PC3.

   ✅ Every ping replies with `ttl=62`: the PC sends 64, and each of the two routers on the path lowers it by one.

   | PC1 | PC2 | PC3 |
   |---|---|---|
   | ![PC1 pings PC2 and PC3, ttl=62](<PC1 - Ping PC2 and PC3.png>) | ![PC2 pings PC1 and PC3, ttl=62](<PC2 - Ping PC1 and PC3.png>) | ![PC3 pings PC1 and PC2, ttl=62](<PC3 - Ping PC1 and PC2.png>) |

   ✅ `trace 192.168.3.10` goes `192.168.1.1` (R1) → `10.0.13.2` (R3) → PC3, the direct link:

   ![PC1 trace to 192.168.3.10: 192.168.1.1, 10.0.13.2, 192.168.3.10](<PC1 - Trace via R3.png>)

   > [!NOTE]
   > The last hop shows `ICMP type:3, code:3, Destination port unreachable`. That is normal: VPCS traces with UDP to an unused port, and PC3 answers "port unreachable" when the packet arrives. That answer is how the trace knows it reached the end. `trace 192.168.3.10 -P 1` traces with ICMP instead.

6. **Add a summary route on CHR-R1.** IP → Routes → **New**: Dst. Address `192.168.0.0/16`, Gateway `10.0.12.2`, Comment `SUMMARY-via-R2`. The `/16` covers all three LANs and points to R2.

   | New route | Routes after |
   |---|---|
   | ![CHR-R1 new route 192.168.0.0/16 via 10.0.12.2, comment SUMMARY-via-R2](<R1 - New Summary Route.png>) | ![CHR-R1 routes: SUMMARY-via-R2 /16 and LAN3-via-R3 /24 both active](<R1 - Summary and Specific Routes.png>) |

   ✅ Both routes are active, and the trace to PC3 still goes through R3 (`10.0.13.2`): the `/24` is more specific than the `/16`, so it wins.

   ![PC1 trace with the summary route present: still 192.168.1.1, 10.0.13.2, PC3](<PC1 - Trace with Summary.png>)

7. **Disable the specific route.** Select `LAN3-via-R3` and click **Disable**.

   ✅ The route shows `XS`. The trace now goes `192.168.1.1` → `10.0.12.2` (R2) → `10.0.13.2` → PC3: the `/16` sends the packet to R2, and R2 uses its own `/24` to R3.

   | Routes | Trace |
   |---|---|
   | ![CHR-R1 routes: LAN3-via-R3 disabled (XS), summary still active](<R1 - Specific Route Disabled.png>) | ![PC1 trace via the summary: 192.168.1.1, 10.0.12.2, 10.0.13.2, PC3](<PC1 - Trace via Summary.png>) |

   Hop 3 shows `10.0.13.2`, not `10.0.23.2`. R3 answers from the address of the interface it uses to send its reply back to LAN 1, which is its direct link to R1. The packet went R1 → R2 → R3, but the reply goes R3 → R1: the path is **asymmetric**.

   Select `LAN3-via-R3` and click **Enable** before the next step.

8. **Add a backup route with a higher distance.** IP → Routes → **New**: Dst. Address `192.168.3.0/24`, Gateway `10.0.12.2`, **Distance `10`**, Comment `LAN3-backup-via-R2`.

   | New route | Routes after |
   |---|---|
   | ![CHR-R1 new route 192.168.3.0/24 via 10.0.12.2, distance 10, comment LAN3-backup-via-R2](<R1 - New Backup Route.png>) | ![CHR-R1 routes: LAN3-backup-via-R2 shows S (inactive), LAN3-via-R3 shows AS](<R1 - Backup Route Inactive.png>) |

   ✅ The backup shows only `S`: same prefix as `LAN3-via-R3`, but distance 10 loses to distance 1, so it waits.

9. **Disable the main route.** Select `LAN3-via-R3` and click **Disable**.

   ✅ The backup becomes `AS` and the trace goes through R2 (`10.0.12.2`). It is the backup `/24` that is used here, not the summary: both point to R2, but the `/24` is more specific.

   | Routes | Trace |
   |---|---|
   | ![CHR-R1 routes: LAN3-via-R3 disabled, LAN3-backup-via-R2 now AS](<R1 - Backup Route Active.png>) | ![PC1 trace via the backup: 192.168.1.1, 10.0.12.2, 10.0.13.2, PC3](<PC1 - Trace via Backup.png>) |

10. **Enable the main route again.**

    ✅ `LAN3-via-R3` is `AS` again and the backup drops back to `S`, with no change to the backup itself:

    ![CHR-R1 routes: LAN3-via-R3 active again, LAN3-backup-via-R2 back to S](<R1 - Main Route Restored.png>)

11. **Export each router.** In New Terminal:

    ```routeros
    /export file=LAB-01-CHR-R1
    ```

    | CHR-R1 | CHR-R2 | CHR-R3 |
    |---|---|---|
    | ![CHR-R1 export LAB-01-CHR-R1](<R1 - Export.png>) | ![CHR-R2 export LAB-01-CHR-R2](<R2 - Export.png>) | ![CHR-R3 export LAB-01-CHR-R3](<R3 - Export.png>) |

    Copy the `.rsc` files out with WinBox → Files (drag them to a folder). The exports are in this folder, with the `system id` line replaced by `<SYSTEM_ID>`.

**Reset:** `/system reset-configuration no-defaults=yes skip-backup=yes` on a CHR, then set `ether1` management again, or load the restore point from Part A step 4 (`/system backup load name=before-LAB-01-CHR-R1.backup`, one per router).

## 🔧 Configuration

The same settings as RouterOS commands, for readers who prefer the terminal. The run on this page used WinBox and the VPCS `trace`; the saved exports are in [Files](#-files).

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

With both enabled, only `LAN3-via-R3` has flag `A`. With it disabled, `LAN3-backup-via-R2` becomes active (recorded in Part B steps 8 to 10).

## 📊 Results

Recorded on 2026-12-11 (Part B screenshots).

| Test | Expected | Recorded |
|---|---|---|
| Ping between any two PCs, all routes | Replies | ✅ Replies on all 6 pairs, `ttl=62` |
| PC1 trace to PC3, `/24` enabled | Hop 2 `10.0.13.2` | ✅ `192.168.1.1` → `10.0.13.2` → PC3 |
| Same, with the `/16` summary added | Still via R3 | ✅ Unchanged: longest prefix wins |
| PC1 trace to PC3, `/24` disabled | Hop 2 `10.0.12.2` (via `/16`) | ✅ `192.168.1.1` → `10.0.12.2` → `10.0.13.2` → PC3 |
| Backup `/24` distance 10 added | Inactive | ✅ Flag `S`, not `AS` |
| Distance-1 route disabled | Distance-10 route becomes active | ✅ Backup `AS`, trace hop 2 `10.0.12.2` |
| Distance-1 route enabled again | Backup inactive again | ✅ Backup back to `S` |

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

- Prefix length beats distance. Adding a `/16` with distance 1 did not move traffic for `192.168.3.10`, because the `/24` covers it more exactly.
- Distance only compares routes with the same prefix. The backup `/24` with distance 10 sat as `S` until the distance-1 `/24` was disabled, then took over at once and stepped back when it returned.
- Traceroute shows the reply path too. While traffic went R1 → R2 → R3, hop 3 still showed R3's address on the R1 link, because R3 sends its replies straight back to R1. One trace can reveal asymmetric routing.
- VPCS `trace` ends with *Destination port unreachable*. That message is the sign of success, not an error.
- A *Destination network unreachable* from the gateway means the router has no route. Checking that before adding routes gives a clean before/after.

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
| **Hop** | One router (or the final device) on the path of a packet. |
| **ICMP** | The protocol devices use for ping and for reporting delivery problems. |
| **UDP / port** | A simple way to send data / the number that says which program on a device should get it. |
| **Ping / trace** | Test whether a device answers / list the routers on the way to it. |
| **CHR / GNS3 / VPCS** | Virtual MikroTik router / network simulator / tiny simulated PC. |

## 🗂️ Files

| File | Content |
|---|---|
| `Topology.png` | GNS3 topology |
| `R1 - Neighbor Print.png`, `R2 - …`, `R3 - …` | `/ip neighbor print` on each router (Part A step 3) |
| `R1 - Backup & Export.png`, `R2 - …`, `R3 - …` | Restore point saved on each router (Part A step 4) |
| `R1 - Addresses Before.png` … `R3 - Addresses After.png`, `R1 - New Address.png`, `R2 - New Address.png` | Link and LAN addresses (Part B step 1) |
| `R1 - Connected Routes.png`, `R2 - …`, `R3 - …` | Connected routes (step 2) |
| `PC1 - IP.png` … `PC3 - IP.png`, `PC1 - Ping Before Routes.png`, `PC2 - Ping Before Routes.png` | PC addresses and the failed ping before routes (step 3) |
| `R1 - New Route.png`, `R1 - Static Routes.png`, `R2 - …`, `R3 - …` | Static routes (step 4) |
| `PC1 - Ping PC2 and PC3.png`, `PC2 - …`, `PC3 - …`, `PC1 - Trace via R3.png` | End-to-end test (step 5) |
| `R1 - New Summary Route.png`, `R1 - Summary and Specific Routes.png`, `PC1 - Trace with Summary.png`, `R1 - Specific Route Disabled.png`, `PC1 - Trace via Summary.png` | Summary versus specific route (steps 6 and 7) |
| `R1 - New Backup Route.png`, `R1 - Backup Route Inactive.png`, `R1 - Backup Route Active.png`, `PC1 - Trace via Backup.png`, `R1 - Main Route Restored.png` | Backup route with distance 10 (steps 8 to 10) |
| `R1 - Export.png`, `R2 - …`, `R3 - …` | Exports (step 11) |
| `LAB-01-CHR-R1.rsc`, `LAB-01-CHR-R2.rsc`, `LAB-01-CHR-R3.rsc` | Final configuration of each router, `system id` hidden |

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-00 — GNS3 and VirtualBox Setup](../LAB-00%20GNS3%20and%20VirtualBox%20Setup/) · Next: [LAB-02 — ECMP and Gateway via Interface](../LAB-02%20ECMP%20and%20Gateway%20via%20Interface/)
