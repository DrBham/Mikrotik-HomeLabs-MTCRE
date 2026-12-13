# LAB-02 — ECMP and Gateway via Interface

**Two equal paths used at the same time, and a route pinned to one exact interface when the next hop sits behind two.**

**Status:** Completed · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.23.8, VPCS, WinBox 4, Wireshark · **Evidence:** recorded (2026-12-12): every step below was run and captured
**Skills:** MTCRE Module 1: ECMP (Equal-Cost Multi-Path), multipath hashing, gateway pinned to an interface, packet capture

## 📝 Plain summary

When a router has two equally good roads to the same place, it can use both at once and spread the traffic. This lab gives router R1 two equal routes to the same office network (LAN 3), one direct and one through R2, and uses packet captures to show the traffic splitting between them. It then adds a second cable between R1 and R3, so the same neighbour can be reached through two ports, and shows how to tell R1 which port to use.

| Part | What is done | Recorded result |
|---|---|---|
| A | Two routes to LAN 3 with the same distance | Both active and marked `+` (ECMP) |
| B | Ping five LAN 3 addresses from PC1 and capture both paths | Two addresses go via R2, three go straight to R3 |
| C | One route with two gateways in a single `set` command | Rejected by RouterOS 7.23.8; two separate routes are the way to do it |
| D | Second R1–R3 cable, then choose the port in the route | R1 picks `ether5` by itself; selecting `ether3` in the route overrides that |

## 🗺️ Topology

The LAB-01 triangle plus one extra cable, CHR-R1 `ether5` to CHR-R3 `ether5`, used only in Part D.

![LAB-02 GNS3 topology: the LAB-01 triangle with a second cable between CHR-R1 ether5 and CHR-R3 ether5](<Topology.png>)

### Addressing

Already in place from [LAB-01](../LAB-01%20Static%20Routing%20and%20More%20Specific%20Routes/):

| Device | Interface | Address | Link |
|---|---|---|---|
| CHR-R1 | `ether2` / `ether3` / `ether4` | `10.0.12.1/30` / `10.0.13.1/30` / `192.168.1.1/24` | to R2 / to R3 / LAN 1 |
| CHR-R2 | `ether2` / `ether3` / `ether4` | `10.0.12.2/30` / `10.0.23.1/30` / `192.168.2.1/24` | to R1 / to R3 / LAN 2 |
| CHR-R3 | `ether2` / `ether3` / `ether4` | `10.0.13.2/30` / `10.0.23.2/30` / `192.168.3.1/24` | to R1 / to R2 / LAN 3 |
| PC1 / PC3 | Ethernet | `192.168.1.10/24` / `192.168.3.10/24` | LAN 1 / LAN 3 |

Added in this lab:

| Device | Interface | Address | Purpose |
|---|---|---|---|
| CHR-R3 | `ether4` | `192.168.3.2/24` to `192.168.3.5/24` | Extra ping targets (Part B) |
| CHR-R1 | `ether5` | `10.0.13.1/32`, network `10.0.13.2` | Second R1–R3 cable (Part D) |
| CHR-R3 | `ether5` | `10.0.13.2/32`, network `10.0.13.1` | Second R1–R3 cable (Part D) |

## 📚 Theory

### ECMP

**ECMP** (Equal-Cost Multi-Path) happens when two or more routes have the same prefix and the same distance. RouterOS 7 keeps all of them active and marks them with `+`.

The router does not take turns packet by packet. It runs a **hash**, a calculation over some fields of the packet, and the result picks the path. The same fields always give the same result, so one conversation stays on one path and its packets do not overtake each other.

### Which fields the hash uses

`/ip settings ipv4-multipath-hash-policy` chooses them:

| Value | Fields used | Effect |
|---|---|---|
| `l3` (default) | Source and destination IP address | One PC talking to one server always uses one path |
| `l3-inner` | Like `l3`, but for the packet inside a tunnel | For tunnel traffic |
| `l4` | Addresses, protocol and ports | Different connections between the same two devices can split |

This is why pinging a single address never shows load sharing, and why Part B pings five.

### Gateway via a specific interface

A route normally holds only the IP address of the next router. R1 then looks up which port leads to that address, using the same longest-prefix rule as in LAB-01.

In Part D, `10.0.13.2` can be reached through the `/30` on `ether3` and through the `/32` on `ether5`. The `/32` is more specific, so R1 chooses `ether5`. Adding the interface to the gateway (`10.0.13.2%ether3`) removes the choice. This is useful when the same next-hop address is reachable on two interfaces, or when it is an IPv6 link-local address, which exists on every interface.

### Route flags

| WinBox | Terminal | Meaning |
|---|---|---|
| `DAC` | `DAc` | Dynamic, active, connected: created by the router for its own network |
| `AS` | `As` | Active, static: typed by hand and in use |
| `AS+` | `As +` | Active, static, and part of an ECMP group |
| `XS` | `Xs` | Disabled static route; kept, but not used |

### Symbols in the commands and output

| Symbol | Meaning |
|---|---|
| `%` in `10.0.13.2%ether3` | "Through this interface": next router `10.0.13.2`, sent out of `ether3` |
| `immediate-gw` / Immediate Gateway | The next router **and** port that R1 really uses, after its own lookup |
| `;;;` | Start of the comment of an entry |
| `[find comment=LAN3-via-R3]` | Selects the entry with that comment, so no item number is needed |
| `:for i from=2 to=5 do={ }` | Repeats the command inside `{ }` with `i` = 2, 3, 4 and 5 |
| `$i` and `.` | The current value of `i`, and the sign that joins pieces of text |
| `scope`, `target-scope` | Numbers that limit which routes may be used to find a gateway; defaults here, covered in LAB-05 |
| Address without `/` in the Addresses list | A `/32`; WinBox and the export leave the `/32` out |
| `<SYSTEM_ID>` | Placeholder for a private value that was removed |

### Reading Wireshark

One line is one packet.

| Part of the window | Meaning |
|---|---|
| Title, `CHR-R1 ether2 to CHR-R2 ether2` | The cable being recorded |
| Source / Destination | Who sent the packet / who it is for |
| Info: `request` | The ping on its way out (ICMP type 8) |
| Info: `reply` | The answer on its way back (ICMP type 0) |
| `(no response found!)` | This capture has no matching reply. The reply may have used another cable |
| `icmp.type == 8` | Display filter: show only ping requests |
| `icmp && ip.addr == 192.168.3.2` | Display filter: ICMP packets **and** (`&&`) this address as source or destination |

### RouterOS v6 versus v7

In v6, ECMP was one route with several gateways. In v7 the [manual](https://manual.mikrotik.com/docs/user-guides/routing-and-networking-protocols/routing-decision.md) shows it as separate routes with the same distance, which RouterOS groups into one ECMP route. Part C shows what happens when the v6 style is used.

## 🚀 Rebuild and verify

> Every step was run on 2026-12-12 (topology and restore points on 2026-12-11) and captured in the screenshots shown (`recorded`). The steps use WinBox where possible; the same settings as commands are in [Configuration](#-configuration).

**You need:** the finished [LAB-01](../LAB-01%20Static%20Routing%20and%20More%20Specific%20Routes/) routers, WinBox, and Wireshark. The ready-made GNS3 canvas is [`GNS3/LAB-02-03-MTCRE/LAB-02-03-MTCRE.gns3`](../GNS3/LAB-02-03-MTCRE/LAB-02-03-MTCRE.gns3).

### Before you start

1. **Add the second cable** in GNS3: CHR-R1 `ether5` to CHR-R3 `ether5`. Check it with IP → Neighbors.

   ✅ Each router sees the other on `ether5`.

   | CHR-R1 | CHR-R3 |
   |---|---|
   | ![CHR-R1 neighbors: CHR-R3 on ether5](<R1 - Neighbors ether5.png>) | ![CHR-R3 neighbors: CHR-R1 on ether5](<R3 - Neighbors ether5.png>) |

2. **Save a restore point** on each router (`/system backup save name=before-LAB-02-CHR-R1` and `/export file=before-LAB-02-CHR-R1`, with the router's own name).

   | CHR-R1 | CHR-R2 | CHR-R3 |
   |---|---|---|
   | ![CHR-R1 backup and export](<R1 - Backup & Export.png>) | ![CHR-R2 backup and export](<R2 - Backup & Export.png>) | ![CHR-R3 backup and export](<R3 - Backup & Export.png>) |

### Part A: two equal routes

1. **Switch off the LAB-01 extras on CHR-R1.** IP → Routes, select `SUMMARY-via-R2` and `LAN3-backup-via-R2`, click **Disable**. Disabling keeps them for a later repeat of LAB-01.

   ✅ Both show `XS`. Only `LAN3-via-R3` leads to LAN 3.

   ![CHR-R1 routes before ECMP: LAN3-via-R3 active, summary and backup disabled](<R1 - Routes Before ECMP.png>)

2. **Add the second route on CHR-R1.** IP → Routes → **New**: Dst. Address `192.168.3.0/24`, Gateway `10.0.12.2`, Distance `1`, Comment `LAB02-LAN3-via-R2`, then **OK**.

   | New route | Routes after |
   |---|---|
   | ![CHR-R1 new route 192.168.3.0/24 via 10.0.12.2, distance 1](<R1 - Add ECMP Route.png>) | ![CHR-R1 routes: LAB02-LAN3-via-R2 shows AS+, LAN3-via-R3 shows AS](<R1 - ECMP Routes WinBox.png>) |

3. **Check in New Terminal.** WinBox showed `+` on only one of the two routes in this run, so the terminal is the safer check:

   ```routeros
   /ip route print detail where dst-address=192.168.3.0/24
   ```

   ✅ Both routes show `As +`, one leaving on `ether3` and one on `ether2`:

   ![CHR-R1 terminal: LAN3-via-R3 and LAB02-LAN3-via-R2 both As +](<R1 - ECMP Routes Terminal.png>)

### Part B: watch the traffic split

1. **Add four test addresses on CHR-R3.** In New Terminal:

   ```routeros
   :for i from=2 to=5 do={ /ip address add address=("192.168.3." . $i . "/24") interface=ether4 comment=LAB02-test }
   /ip address print where comment=LAB02-test
   ```

   ![CHR-R3 test addresses 192.168.3.2 to 192.168.3.5 on ether4](<R3 - Test Addresses.png>)

2. **Record both paths.** In GNS3, right-click each cable and choose **Start capture**: R1 `ether2` to R2 `ether2`, and R1 `ether3` to R3 `ether2`. In both Wireshark windows set the filter `icmp.type == 8`.

3. **Ping from PC1:**

   ```text
   PC1> ping 192.168.3.1 -c 3
   PC1> ping 192.168.3.2 -c 3
   PC1> ping 192.168.3.3 -c 3
   PC1> ping 192.168.3.4 -c 3
   PC1> ping 192.168.3.5 -c 3
   ```

   ✅ The destinations are divided over the two cables, and all three pings to one address stay together:

   | Via R2 (`ether2`): `.2` and `.5` | Direct to R3 (`ether3`): `.1`, `.3` and `.4` |
   |---|---|
   | ![Capture on R1 ether2: requests to 192.168.3.2 and 192.168.3.5](<R1 - ECMP Capture ether2.png>) | ![Capture on R1 ether3: requests to 192.168.3.1, 192.168.3.3 and 192.168.3.4](<R1 - ECMP Capture ether3.png>) |

   Which address takes which path depends on the hash, so another network may divide them differently.

4. **Look for the replies.** Change the filter to `icmp && ip.addr == 192.168.3.2`.

   ✅ The R2 cable holds only the requests. The three replies are in the other capture, on the direct R3–R1 cable: R3 has its own route to LAN 1 and does not care which way the request came. The path is **asymmetric**.

   ![Capture on R1 ether2 for 192.168.3.2: three requests, no response found](<R1 - Replies Missing on ether2.png>)

5. **Stop both captures** (right-click the cable → **Stop capture**).

### Part C: two gateways in one route

1. **Try the v6 style on CHR-R1.** Disable the second route, then give the first one both gateways:

   ```routeros
   /ip route disable [find comment=LAB02-LAN3-via-R2]
   /ip route set [find comment=LAN3-via-R3] gateway=10.0.13.2,10.0.12.2
   /ip route print detail where dst-address=192.168.3.0/24
   ```

   ❌ RouterOS 7.23.8 answers `invalid or unexpected argument base`. The route keeps its single gateway, `10.0.13.2`:

   ![CHR-R1 terminal: set with two gateways rejected, LAN3-via-R3 unchanged](<R1 - Two Gateways Rejected.png>)

   Leave `LAB02-LAN3-via-R2` disabled for Part D, so that only one route to LAN 3 is active.

### Part D: choose the port

1. **Address the second cable.** IP → Addresses → **New** on each router. **Network** is the address of the other side, as the [manual](https://manual.mikrotik.com/docs/getting-started/networking-fundamentals.md) shows for point-to-point links.

   | Router | Address | Network | Interface | Comment |
   |---|---|---|---|---|
   | CHR-R3 | `10.0.13.2/32` | `10.0.13.1` | `ether5` | `LAB02-link2` |
   | CHR-R1 | `10.0.13.1/32` | `10.0.13.2` | `ether5` | `LAB02-link2` |

   The form on CHR-R3:

   ![CHR-R3 new address 10.0.13.2/32, network 10.0.13.1, on ether5](<R3 - New Address ether5.png>)

   | CHR-R1 after | CHR-R3 after |
   |---|---|
   | ![CHR-R1 addresses: LAB02-link2 10.0.13.1 on ether5](<R1 - Addresses After.png>) | ![CHR-R3 addresses: LAB02-link2 10.0.13.2 on ether5 and four test addresses](<R3 - Addresses After.png>) |

2. **See which port CHR-R1 picks.** IP → Routes, double-click `LAN3-via-R3`. Change nothing.

   ✅ Gateway is still `10.0.13.2`, but **Immediate Gateway** now reads `10.0.13.2%ether5`: the `/32` is more specific than the `/30`.

   ![CHR-R1 route LAN3-via-R3: immediate gateway 10.0.13.2%ether5](<R1 - Gateway via ether5.png>)

3. **Pin the route to the old cable.** In the same form, click the `+` above **Interface** next to Gateway, choose `ether3`, then **OK**.

   | Choose the interface | Routes after |
   |---|---|
   | ![CHR-R1 route form: gateway 10.0.13.2 with interface ether3 selected, before OK](<R1 - Set Gateway Interface.png>) | ![CHR-R1 routes: LAN3-via-R3 gateway 10.0.13.2%ether3, active](<R1 - Gateway via ether3.png>) |

   ✅ The route is active with gateway `10.0.13.2%ether3`. In the form, Immediate Gateway still shows `ether5` because the change was not applied yet.

4. **Test from PC1.**

   ✅ `ping 192.168.3.10 -c 3` gets three replies:

   ![PC1 pings 192.168.3.10, three replies, ttl=62](<PC1 - Ping PC3.png>)

5. **Export.** In New Terminal on CHR-R1 and CHR-R3, then copy the files out with WinBox → Files.

   | CHR-R1 | CHR-R3 |
   |---|---|
   | ![CHR-R1 export LAB-02-CHR-R1](<R1 - Export.png>) | ![CHR-R3 export LAB-02-CHR-R3](<R3 - Export.png>) |

   CHR-R2 was not changed in this lab.

**Reset:** load the restore point on each router, for example `/system backup load name=before-LAB-02-CHR-R1.backup`.

## 🔧 Configuration

The same settings as RouterOS commands. These give the final state saved in the exports.

```routeros
# CHR-R1, Part A: LAB-01 extras off, second equal route on
/ip route disable [find comment=SUMMARY-via-R2]
/ip route disable [find comment=LAN3-backup-via-R2]
/ip route add dst-address=192.168.3.0/24 gateway=10.0.12.2 distance=1 comment=LAB02-LAN3-via-R2

# CHR-R3, Part B: test addresses
:for i from=2 to=5 do={ /ip address add address=("192.168.3." . $i . "/24") interface=ether4 comment=LAB02-test }

# CHR-R3, Part D: second cable
/ip address add address=10.0.13.2/32 network=10.0.13.1 interface=ether5 comment=LAB02-link2

# CHR-R1, Part D: second cable, one active route, pinned to ether3
/ip address add address=10.0.13.1/32 network=10.0.13.2 interface=ether5 comment=LAB02-link2
/ip route disable [find comment=LAB02-LAN3-via-R2]
/ip route set [find comment=LAN3-via-R3] gateway=10.0.13.2%ether3
```

> [!NOTE]
> The interface was chosen in WinBox in this run. The last command is `traced`: the CHR-R1 export writes the route in exactly this form, `gateway=10.0.13.2%ether3`, but the command itself was not typed.

To return to ECMP, enable `LAB02-LAN3-via-R2` again.

## 📊 Results

Recorded on 2026-12-12.

| Test | Expected | Recorded |
|---|---|---|
| Two routes to LAN 3, equal distance | Both `As +` | ✅ Both `As +` in the terminal; WinBox showed `+` on one |
| PC1 pings `.1` to `.5` | Both paths used | ✅ `.2` and `.5` via R2; `.1`, `.3` and `.4` direct |
| Three pings to one address | Same path | ✅ True for all five addresses |
| Replies for `.2` and `.5` | Direct from R3 | ✅ Found only on the R3–R1 cable |
| Two gateways in one `set` | Accepted | ❌ Rejected: `invalid or unexpected argument base` |
| Plain gateway `10.0.13.2` with the `/32` link | Uses `ether5` | ✅ Immediate Gateway `10.0.13.2%ether5` |
| Interface `ether3` selected | Uses `ether3` | ✅ Route active with `10.0.13.2%ether3`; PC1 reaches PC3 |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Only one route has `A` | Distances differ | Set both to distance `1` |
| WinBox shows `+` on only one route | Display only, in this run | `/ip route print detail where dst-address=192.168.3.0/24` |
| All pings use one path | One source and one destination always give the same hash | Ping more destinations |
| `invalid or unexpected argument base` | Two gateways in one `set` | Add a second route with the same distance |
| GNS3: *Can't start packet capture program [WinError 2]* | Wireshark is not where GNS3 looks for it | Edit → Preferences → Packet capture: correct the path to `Wireshark.exe` |
| Torch shows no IPv4 traffic | The `!` box next to Src. or Dst. Address means "not", so `!0.0.0.0/0` hides all IPv4 | Clear the `!` box, or use a Wireshark capture as in Part B |
| Wireshark says *no response found!* but the ping works | The reply returns on another cable | Capture the other link too |

## ⚠️ Limitations

- Load sharing is shown by counting pings, not by measuring throughput. The free CHR licence limits each interface to about 1 Mbps.
- Only the default `l3` hash policy was tested.
- Part C tested `set` only. Adding a new route with two gateways in one `add` command was not tried.
- Part D is proven by the routing table and a successful ping. No capture was taken to confirm which R1–R3 cable carried it.
- The second R1–R3 cable exists only to create a duplicate next hop; it is not a design to copy.

## 💡 Lessons learned

- ECMP shares traffic per pair of addresses, not per packet. One ping target can never prove it; five targets and two captures did.
- The two directions of a conversation are routed separately. R1 chose R2 for some requests, while R3 sent every reply straight back.
- A habit from v6 can fail in v7. Equal routes are now separate entries, which also makes each one easy to disable alone.
- Longest prefix match also decides how a gateway is found. One `/32` on a new cable moved the route to another port without anyone editing the route.
- The Gateway field says what was configured; Immediate Gateway says what is used. Check the second one when traffic leaves on an unexpected port.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **ECMP** | Using several equal routes to one destination at the same time. |
| **Hash** | A calculation over packet fields that picks one path; same input, same result. |
| **Route / static route** | A rule saying "to reach this network, send to that router" / one typed in by hand. |
| **Prefix, `/24`, `/30`, `/32`** | A network and how many bits are fixed; a bigger number is a smaller network. `/30` fits a two-router link, `/32` is exactly one address. |
| **Longest prefix match** | The rule that the most specific matching route is used. |
| **Distance** | Preference number for routes with the same prefix; lower wins. |
| **Gateway / next hop** | The neighbour router a packet is handed to. |
| **Immediate gateway** | The next router and the port the router really uses. |
| **Interface** | A network port of the router, such as `ether3`. |
| **Point-to-point link** | A connection with exactly two ends. |
| **Asymmetric routing** | Traffic going one way takes a different path than the replies. |
| **Packet capture** | A recording of every packet on a cable. |
| **Wireshark / Torch** | Program that shows captured packets / RouterOS tool that shows live traffic on a port. |
| **ICMP, ping** | The protocol behind the ping test, which checks whether a device answers. |
| **TTL** | A hop counter in each packet; each router lowers it by one. |
| **LAN** | The local network behind one router. |
| **Link-local address** | An IPv6 address valid only on one link; every interface has one. |
| **CHR / GNS3 / VPCS** | Virtual MikroTik router / network simulator / tiny simulated PC. |

## 🗂️ Files

| File | Content |
|---|---|
| `Topology.png` | GNS3 topology |
| `R1 - Neighbors ether5.png`, `R3 - …` | Check of the second cable |
| `R1 - Backup & Export.png`, `R2 - …`, `R3 - …` | Restore points |
| `R1 - Routes Before ECMP.png`, `R1 - Add ECMP Route.png`, `R1 - ECMP Routes WinBox.png`, `R1 - ECMP Routes Terminal.png` | Part A |
| `R3 - Test Addresses.png`, `R1 - ECMP Capture ether2.png`, `R1 - ECMP Capture ether3.png`, `R1 - Replies Missing on ether2.png` | Part B |
| `R1 - Two Gateways Rejected.png` | Part C |
| `R3 - New Address ether5.png`, `R1 - Addresses After.png`, `R3 - Addresses After.png`, `R1 - Gateway via ether5.png`, `R1 - Set Gateway Interface.png`, `R1 - Gateway via ether3.png`, `PC1 - Ping PC3.png` | Part D |
| `R1 - Export.png`, `R3 - Export.png` | Exports |
| `LAB-02-CHR-R1.rsc`, `LAB-02-CHR-R3.rsc` | Final configuration, `system id` hidden |

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-01 — Static Routing and More Specific Routes](../LAB-01%20Static%20Routing%20and%20More%20Specific%20Routes/) · Next: [LAB-03 — Gateway Check and Failover](../LAB-03%20Gateway%20Check%20and%20Failover/)
