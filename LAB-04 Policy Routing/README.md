# LAB-04 — Policy Routing

**One office router with two providers, sending each PC out through the provider chosen for it.**

**Status:** Completed · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.23.8, VPCS, WinBox 4 · **Evidence:** recorded (2026-12-16): every part below was run and captured
**Skills:** MTCRE Module 1: routing mark and route policy (RouterOS 7: routing tables, `/routing rule`, mangle `mark-routing`)

## 📝 Plain summary

Normal routing looks only at where a packet is going. **Policy routing** also looks at who sent it, or what kind of traffic it is, and can pick a different exit. In this lab an office router has two internet providers, A and B. First both PCs use provider A. Then PC2 is sent through provider B, once with a routing rule and once with a firewall mark, while PC1 stays on A.

| Part | What is done | Recorded result |
|---|---|---|
| A | Dual-provider network with NAT on both uplinks | Both PCs reach the test server through provider A (`172.16.1.1`) |
| B | One extra routing table per provider | `to-ISP-A` and `to-ISP-B` each hold an active default route |
| C | `/routing rule`: PC2 uses `to-ISP-B` | PC2 goes through `172.16.2.1` (provider B), PC1 still through A |
| D | Rules off, mangle `mark-routing` instead | Same split; the mangle rule counted PC2's packets |

## 🗺️ Topology

Four routers. CHR-EDGE is the office router. CHR-ISP-A and CHR-ISP-B are the two providers. CHR-NET plays the internet and holds the test server `203.0.113.1` on a loopback. LAB-05 reuses this network.

![LAB-04 GNS3 topology: CHR-EDGE with PC1 and PC2 behind a switch, two uplinks to CHR-ISP-A and CHR-ISP-B, both providers connected to CHR-NET](<Topology.png>)

### Addressing

| Device | Interface | Address | Link |
|---|---|---|---|
| CHR-EDGE | `ether1` | `192.168.56.101/24` | Management |
| CHR-EDGE | `ether2` | `172.16.1.2/30` | to ISP-A |
| CHR-EDGE | `ether3` | `172.16.2.2/30` | to ISP-B |
| CHR-EDGE | `ether4` | `192.168.10.1/24` | Office LAN |
| CHR-ISP-A | `ether1` / `ether2` / `ether3` | `192.168.56.102/24` / `172.16.1.1/30` / `172.16.11.2/30` | Mgmt / EDGE / NET |
| CHR-ISP-B | `ether1` / `ether2` / `ether3` | `192.168.56.103/24` / `172.16.2.1/30` / `172.16.12.2/30` | Mgmt / EDGE / NET |
| CHR-NET | `ether1` / `ether2` / `ether3` | `192.168.56.104/24` / `172.16.11.1/30` / `172.16.12.1/30` | Mgmt / ISP-A / ISP-B |
| CHR-NET | `loopback` (bridge) | `203.0.113.1/32`, `198.51.100.1/32`, `198.51.100.2/32` | Test server, and two check hosts for LAB-05 |
| PC1 / PC2 | Ethernet | `192.168.10.10/24` / `192.168.10.20/24` | Gateway `192.168.10.1` |

`203.0.113.0/24` and `198.51.100.0/24` are documentation ranges (RFC 5737); here they play "internet" addresses.

How to read a trace in this lab: hop 2 is the provider. `172.16.1.1` means provider A, `172.16.2.1` means provider B.

## 📚 Theory

### Destination routing and its limit

The main routing table answers one question: "where is this destination?". It cannot say "PC2 should use provider B". Policy routing adds that choice.

### Routing tables

RouterOS 7 can hold several routing tables. Each one is a full set of routes. A table is created first in `/routing table`; the `fib` flag tells the router to use the table for forwarding packets, not only to store it. Routes go into a table with `routing-table=<name>`.

The gateway of a route in an extra table is looked up in the `main` table, so `172.16.2.1` only has to be reachable in `main` ([manual](https://manual.mikrotik.com/docs/user-guides/routing-and-networking-protocols/policy-routing.md)). Writing `172.16.2.1@main` says the same thing explicitly. In this run both routes became active without `@main`.

### Two ways to choose a table

| Method | Where | Matches on | Use when |
|---|---|---|---|
| `/routing rule` | Routing | Source and destination address, incoming interface, routing mark | Simple "this host uses that table" |
| Mangle `mark-routing` | Firewall | Any firewall matcher: ports, protocol, address lists, connection marks | Choice based on the kind of traffic |

Rule actions used or mentioned here:

| Action | When the chosen table has no route |
|---|---|
| `lookup` | Falls back to the `main` table |
| `lookup-only-in-table` | No fallback: the destination is unreachable. Used here, so a trace through B can only come from the rule |

If both methods are active, mangle is applied first with the default settings, so the manual advises using one at a time. That is why Part D turns the rules off.

### Mangle and the routing mark

**Mangle** is the part of the firewall that labels packets instead of passing or dropping them. `action=mark-routing` gives a packet a **routing mark**, which is the name of the table to use. The rule sits in the `prerouting` chain, which runs when a packet arrives and before the router picks a route.

| Setting in the rule | Why |
|---|---|
| `in-interface=ether4` | Only traffic from the office LAN |
| `src-address=192.168.10.20` | Only PC2 |
| `dst-address-type=!local` | `!` means "not": traffic to the router's own addresses keeps the `main` table |
| `passthrough=no` | Stop here; no later mangle rule changes the mark |

### RouterOS v6 versus v7

In v6, mangle set a **routing mark** and routes carried the same mark; the tables existed implicitly. In v7 the table must exist in `/routing table` first, the route property is `routing-table=`, and mangle's `new-routing-mark=` names that table.

### NAT and the return path

Each provider knows only its own link and has no route to `192.168.10.0/24`. EDGE **masquerades** traffic leaving each uplink: it replaces the PC's address with the uplink's address. Replies then come back through the same provider. Without the rule on `ether3`, provider B would get packets from `192.168.10.20` and could not answer.

### Flags and symbols in the screenshots

| Text | Where | Meaning |
|---|---|---|
| `DAC` | Routes | Dynamic, active, connected: made by the router for its own network |
| `AS` | Routes | Active static route: typed by hand and in use |
| `D` | Tables | Dynamic: `main`, made by the router itself |
| `FIB yes` | Tables | The table is used for forwarding |
| `XI` | Rules | Disabled (`X`) and therefore inactive (`I`) |
| `!` box next to a field | Mangle, Extra tab | Inverts the match: "not this value" |
| Passthrough unticked | Mangle, Action tab | `passthrough=no` |
| `Bytes`, `Packets` | Mangle, Statistics tab | How much traffic the rule has matched |
| `R` | Bridge | Running: the bridge is up |
| `TTL 63` | Ping from EDGE | The reply left NET with 64 and passed one router (ISP-A) |
| `ttl=62` | Ping from a PC | Two routers on the way back: ISP-A or ISP-B, then EDGE |
| `*` before the last trace address | Trace | The destination answered with an ICMP message, here port unreachable (`type:3, code:3`). Normal at the end of a VPCS trace |
| `-c 20` | VPCS ping | Send 20 pings |
| Black box in Torch | Torch | An IPv6 link-local address, which is built from a MAC address, so it was hidden |

## 🚀 Rebuild and verify

> Run on 2026-12-16 and captured in the screenshots shown (`recorded`). The steps use WinBox; the same settings as commands are in [Configuration](#-configuration).

**You need:** four CHR VMs named `CHR-EDGE`, `CHR-ISP-A`, `CHR-ISP-B` and `CHR-NET`, built as in [LAB-00](../LAB-00%20GNS3%20and%20VirtualBox%20Setup/), and WinBox. The ready-made GNS3 canvas, shared with LAB-05, is [`GNS3/LAB-04-05-MTCRE/LAB-04-05-MTCRE.gns3`](../GNS3/LAB-04-05-MTCRE/LAB-04-05-MTCRE.gns3).

### Before you start (recorded 2026-12-13)

1. **Name the routers and set their management address** as in [LAB-00 step 7](../LAB-00%20GNS3%20and%20VirtualBox%20Setup/#7-name-the-routers-and-set-their-management-address): identity `CHR-EDGE`, `CHR-ISP-A`, `CHR-ISP-B`, `CHR-NET`, and `192.168.56.101` to `.104` on `ether1`.

   | CHR-EDGE | CHR-ISP-A |
   |---|---|
   | ![CHR-EDGE identity](<EDGE - Identity.png>) | ![CHR-ISP-A identity](<ISP-A - Identity.png>) |
   | ![CHR-EDGE address 192.168.56.101/24 on ether1](<EDGE - Management Address.png>) | ![CHR-ISP-A address 192.168.56.102/24 on ether1](<ISP-A - Management Address.png>) |
   | **CHR-ISP-B** | **CHR-NET** |
   | ![CHR-ISP-B identity](<ISP-B - Identity.png>) | ![CHR-NET identity](<NET - Identity.png>) |
   | ![CHR-ISP-B address 192.168.56.103/24 on ether1](<ISP-B - Management Address.png>) | ![CHR-NET address 192.168.56.104/24 on ether1](<NET - Management Address.png>) |

2. **Check the cabling.** IP → Neighbors on each router.

   ✅ Each router sees the other three on `ether1`, and its cable neighbours on `ether2` and `ether3`, matching the topology. MAC and IPv6 columns are hidden.

   | CHR-EDGE | CHR-ISP-A |
   |---|---|
   | ![CHR-EDGE neighbors: ISP-A on ether2, ISP-B on ether3](<EDGE - Neighbors.png>) | ![CHR-ISP-A neighbors: EDGE on ether2, NET on ether3](<ISP-A - Neighbors.png>) |
   | **CHR-ISP-B** | **CHR-NET** |
   | ![CHR-ISP-B neighbors: EDGE on ether2, NET on ether3](<ISP-B - Neighbors.png>) | ![CHR-NET neighbors: ISP-A on ether2, ISP-B on ether3](<NET - Neighbors.png>) |

3. **Save a restore point** on each router, in New Terminal:

   ```routeros
   /system backup save name=before-LAB-04-CHR-EDGE
   /export file=before-LAB-04-CHR-EDGE
   ```

   | CHR-EDGE | CHR-ISP-A |
   |---|---|
   | ![CHR-EDGE backup and export](<EDGE - Restore Point.png>) | ![CHR-ISP-A backup and export](<ISP-A - Restore Point.png>) |
   | **CHR-ISP-B** | **CHR-NET** |
   | ![CHR-ISP-B backup and export](<ISP-B - Restore Point.png>) | ![CHR-NET backup and export](<NET - Restore Point.png>) |

### Part A: the dual-provider network

1. **CHR-NET, the "internet".** Bridge → **New**, Name `loopback`, then **OK**. A bridge with no ports is always up, so the server address on it can be reached through either provider.

   ![CHR-NET new bridge named loopback](<NET - New Loopback Bridge.png>)

2. **CHR-NET addresses.** IP → Addresses → **New**, one per row:

   | Address | Interface | Comment |
   |---|---|---|
   | `172.16.11.1/30` | `ether2` | |
   | `172.16.12.1/30` | `ether3` | |
   | `203.0.113.1/32` | `loopback` | `SERVER` |
   | `198.51.100.1/32` | `loopback` | `CHECK-A` |
   | `198.51.100.2/32` | `loopback` | `CHECK-B` |

   ![CHR-NET addresses: two links, management, SERVER, CHECK-A and CHECK-B on loopback](<NET - Addresses.png>)

3. **CHR-NET return routes.** IP → Routes → **New**: `172.16.1.0/30` via `172.16.11.2`, and `172.16.2.0/30` via `172.16.12.2`. Without them NET could receive a ping from EDGE but not answer it.

   ✅ Both routes are `AS`.

   ![CHR-NET routes: 172.16.1.0/30 via 172.16.11.2 and 172.16.2.0/30 via 172.16.12.2, both AS](<NET - Routes.png>)

4. **The providers.** On each ISP: two addresses and a default route to NET. The providers get no route to the office LAN, as with a real provider; NAT on EDGE covers that.

   | | CHR-ISP-A | CHR-ISP-B |
   |---|---|---|
   | `ether2` | `172.16.1.1/30` | `172.16.2.1/30` |
   | `ether3` | `172.16.11.2/30` | `172.16.12.2/30` |
   | Route `0.0.0.0/0` | gateway `172.16.11.1` | gateway `172.16.12.1` |

   ✅ The default route is `AS` on both.

   | CHR-ISP-A | CHR-ISP-B |
   |---|---|
   | ![CHR-ISP-A addresses](<ISP-A - Addresses.png>) | ![CHR-ISP-B addresses](<ISP-B - Addresses.png>) |
   | ![CHR-ISP-A default route via 172.16.11.1, AS](<ISP-A - Routes.png>) | ![CHR-ISP-B default route via 172.16.12.1, AS](<ISP-B - Routes.png>) |

5. **CHR-EDGE addresses and default route.** IP → Addresses: `172.16.1.2/30` on `ether2` (comment `ISP-A`), `172.16.2.2/30` on `ether3` (`ISP-B`), `192.168.10.1/24` on `ether4` (`LAN`). IP → Routes → **New**: `0.0.0.0/0` via `172.16.1.1`, comment `MAIN-default-ISP-A`. The `main` table points only to provider A, so the starting point is clear.

   | Addresses | Routes |
   |---|---|
   | ![CHR-EDGE addresses ISP-A, ISP-B and LAN](<EDGE - Addresses.png>) | ![CHR-EDGE routes: MAIN-default-ISP-A via 172.16.1.1, AS](<EDGE - Routes Before Policy.png>) |

6. **NAT on both uplinks.** IP → Firewall → NAT → **New**: chain `srcnat`, Out. Interface `ether2`, Action `masquerade`, comment `NAT-ISP-A`. The same for `ether3` with comment `NAT-ISP-B`. The rule on `ether3` is not used yet, but PC2 needs it in Part C.

   | NAT-ISP-A | NAT-ISP-B |
   |---|---|
   | ![NAT rule NAT-ISP-A: srcnat, out-interface ether2](<EDGE - NAT ISP-A.png>) | ![NAT rule NAT-ISP-B: srcnat, out-interface ether3](<EDGE - NAT ISP-B.png>) |

7. **Test from EDGE.** Tools → Ping, first `203.0.113.1`, then `172.16.2.1`.

   ✅ 7 of 7 to the server with `TTL 63` (one router on the way back), and 5 of 5 to ISP-B, so the second uplink works too.

   | To the server | To ISP-B |
   |---|---|
   | ![EDGE ping 203.0.113.1: 7 of 7, TTL 63](<EDGE - Ping Server.png>) | ![EDGE ping 172.16.2.1: 5 of 5, TTL 64](<EDGE - Ping ISP-B.png>) |

8. **The PCs.** PC1: `ip 192.168.10.10/24 192.168.10.1`. PC2: `ip 192.168.10.20/24 192.168.10.1`. Then `ping 203.0.113.1` and `trace 203.0.113.1` on both.

   ✅ Both reach the server with `ttl=62`, and both traces show hop 2 `172.16.1.1`: provider A for everyone.

   | PC1 | PC2 |
   |---|---|
   | ![PC1 address 192.168.10.10/24, gateway 192.168.10.1](<PC1 - IP Address.png>) | ![PC2 address 192.168.10.20/24, gateway 192.168.10.1](<PC2 - IP Address.png>) |
   | ![PC1 ping and trace: hop 2 172.16.1.1](<PC1 - Trace Before Policy.png>) | ![PC2 ping and trace: hop 2 172.16.1.1](<PC2 - Trace Before Policy.png>) |

### Part B: one routing table per provider

1. **Create the tables.** On CHR-EDGE, Routing → Tables → **New**: Name `to-ISP-A`, tick **FIB**, **OK**. The same for `to-ISP-B`.

   ✅ `main`, `to-ISP-A` and `to-ISP-B`, all with FIB `yes`.

   ![CHR-EDGE tables: main and to-ISP-A, with to-ISP-B being added with FIB ticked](<EDGE - Routing Tables.png>)

2. **One default route in each table.** IP → Routes → **New**: `0.0.0.0/0` via `172.16.1.1`, Routing Table `to-ISP-A`, comment `PBR-ISP-A`. Then `0.0.0.0/0` via `172.16.2.1`, Routing Table `to-ISP-B`, comment `PBR-ISP-B`.

   | `to-ISP-A` | `to-ISP-B` |
   |---|---|
   | ![New route with Routing Table to-ISP-A](<EDGE - Policy Route ISP-A.png>) | ![New route with Routing Table to-ISP-B](<EDGE - Policy Route ISP-B.png>) |

   ✅ Three default routes, all `AS`, one in each table. The tables alone change nothing yet: no traffic is sent to them.

   ![CHR-EDGE routes: MAIN-default-ISP-A, PBR-ISP-A and PBR-ISP-B, all AS](<EDGE - Policy Routes.png>)

### Part C: method 1, routing rule

1. **Add one rule per PC.** Routing → Rules → **New**:

   | Src. Address | Action | Table | Comment |
   |---|---|---|---|
   | `192.168.10.20/32` | lookup only in table | `to-ISP-B` | `PC2-via-ISP-B` |
   | `192.168.10.10/32` | lookup only in table | `to-ISP-A` | `PC1-via-ISP-A` |

   A single host (`/32`) is used, not the whole LAN. A `/24` rule would also send PC traffic for the router's own LAN address into a provider table.

   | PC2 rule | PC1 rule |
   |---|---|
   | ![Rule PC2-via-ISP-B: src 192.168.10.20/32, lookup only in table to-ISP-B](<EDGE - Rule PC2.png>) | ![Rule PC1-via-ISP-A: src 192.168.10.10/32, lookup only in table to-ISP-A](<EDGE - Rule PC1.png>) |

2. **Trace again from both PCs.**

   ✅ PC1 hop 2 `172.16.1.1`, PC2 hop 2 `172.16.2.1`. PC2 now uses provider B.

   | PC1 | PC2 |
   |---|---|
   | ![PC1 trace: hop 2 172.16.1.1](<PC1 - Trace with Rule.png>) | ![PC2 trace: hop 2 172.16.2.1](<PC2 - Trace with Rule.png>) |

3. **Watch provider B's link from NET.** On PC2 run `ping 203.0.113.1 -c 20`; meanwhile on CHR-NET open Tools → Torch on `ether3` and click **Start**. Torch lists the traffic passing a port as it happens.

   ✅ An ICMP flow from `172.16.2.2` to `203.0.113.1`: PC2's traffic arrives through ISP-B, with EDGE's ISP-B address in place of `192.168.10.20`, so NAT on `ether3` works.

   | Torch on CHR-NET `ether3` | PC2 |
   |---|---|
   | ![Torch on NET ether3: icmp from 172.16.2.2 to 203.0.113.1](<NET - Torch ISP-B.png>) | ![PC2 ping -c 20 to 203.0.113.1, ttl=62](<PC2 - Ping during Torch.png>) |

### Part D: method 2, mangle routing mark

1. **Turn the rules off.** Routing → Rules, select both, click **Disable**. They are kept for the reset.

   ✅ Both show `XI`, and PC2's trace is back to hop 2 `172.16.1.1`. Without a rule, PC2 uses `main` again.

   | Rules | PC2 |
   |---|---|
   | ![Both routing rules disabled, flag XI](<EDGE - Rules Disabled.png>) | ![PC2 trace without rules: hop 2 172.16.1.1](<PC2 - Trace Rules Off.png>) |

2. **Add the mangle rule.** IP → Firewall → Mangle → **New**:
   - **General:** Chain `prerouting`, Src. Address `192.168.10.20`, In. Interface `ether4`, Comment `PC2-mark-ISP-B`
   - **Extra:** Dst. Address Type `local`, with the `!` box ticked
   - **Action:** Action `mark routing`, New Routing Mark `to-ISP-B`, Passthrough unticked

   | General | Extra | Action |
   |---|---|---|
   | ![Mangle General: prerouting, src 192.168.10.20, in-interface ether4](<EDGE - Mangle General.png>) | ![Mangle Extra: Dst. Address Type not local](<EDGE - Mangle Extra.png>) | ![Mangle Action: mark routing to-ISP-B, passthrough off](<EDGE - Mangle Action.png>) |

   The New Routing Mark field starts as `main` with Passthrough ticked. Both were changed before **OK**.

3. **Trace again and read the counter.**

   ✅ PC2 hop 2 `172.16.2.1` again, now chosen by the firewall. PC1 has no mark and stays on `main`, hop 2 `172.16.1.1`. The rule's Statistics tab shows 18 packets (1656 B) matched.

   | PC2 | PC1 |
   |---|---|
   | ![PC2 trace with mangle: hop 2 172.16.2.1](<PC2 - Trace with Mangle.png>) | ![PC1 trace with mangle: hop 2 172.16.1.1](<PC1 - Trace with Mangle.png>) |

   ![Mangle rule statistics: 1656 B, 18 packets](<EDGE - Mangle Stats.png>)

4. **Export** in New Terminal on every router, for example `/export file=LAB-04-CHR-EDGE`, then copy the files out with WinBox → Files.

   | CHR-EDGE | CHR-ISP-A |
   |---|---|
   | ![CHR-EDGE export LAB-04-CHR-EDGE](<EDGE - Export.png>) | ![CHR-ISP-A export LAB-04-CHR-ISP-A](<ISP-A - Export.png>) |
   | **CHR-ISP-B** | **CHR-NET** |
   | ![CHR-ISP-B export LAB-04-CHR-ISP-B](<ISP-B - Export.png>) | ![CHR-NET export LAB-04-CHR-NET](<NET - Export.png>) |

   Two of the four were typed without the leading `/`. In the root menu both forms run the same command.

**Reset:** load the restore point on each router, for example `/system backup load name=before-LAB-04-CHR-EDGE.backup`.

## 🔧 Configuration

The same settings as RouterOS commands, matching the final state in the exports. They are `traced`: this run used WinBox, so the commands themselves were not typed.

### 1. Base network

```routeros
# CHR-NET
/interface bridge add name=loopback
/ip address add address=172.16.11.1/30 interface=ether2
/ip address add address=172.16.12.1/30 interface=ether3
/ip address add address=203.0.113.1/32 interface=loopback comment=SERVER
/ip address add address=198.51.100.1/32 interface=loopback comment=CHECK-A
/ip address add address=198.51.100.2/32 interface=loopback comment=CHECK-B
/ip route add dst-address=172.16.1.0/30 gateway=172.16.11.2
/ip route add dst-address=172.16.2.0/30 gateway=172.16.12.2

# CHR-ISP-A
/ip address add address=172.16.1.1/30 interface=ether2
/ip address add address=172.16.11.2/30 interface=ether3
/ip route add dst-address=0.0.0.0/0 gateway=172.16.11.1

# CHR-ISP-B
/ip address add address=172.16.2.1/30 interface=ether2
/ip address add address=172.16.12.2/30 interface=ether3
/ip route add dst-address=0.0.0.0/0 gateway=172.16.12.1

# CHR-EDGE
/ip address add address=172.16.1.2/30 interface=ether2 comment=ISP-A
/ip address add address=172.16.2.2/30 interface=ether3 comment=ISP-B
/ip address add address=192.168.10.1/24 interface=ether4 comment=LAN
/ip route add dst-address=0.0.0.0/0 gateway=172.16.1.1 comment=MAIN-default-ISP-A
/ip firewall nat add chain=srcnat out-interface=ether2 action=masquerade comment=NAT-ISP-A
/ip firewall nat add chain=srcnat out-interface=ether3 action=masquerade comment=NAT-ISP-B
```

```text
PC1> ip 192.168.10.10/24 192.168.10.1
PC2> ip 192.168.10.20/24 192.168.10.1
```

### 2. One routing table per provider (EDGE)

```routeros
/routing table add name=to-ISP-A fib
/routing table add name=to-ISP-B fib
/ip route add dst-address=0.0.0.0/0 gateway=172.16.1.1 routing-table=to-ISP-A comment=PBR-ISP-A
/ip route add dst-address=0.0.0.0/0 gateway=172.16.2.1 routing-table=to-ISP-B comment=PBR-ISP-B
```

### 3. Method 1: routing rule (EDGE)

```routeros
/routing rule add src-address=192.168.10.20/32 action=lookup-only-in-table table=to-ISP-B comment=PC2-via-ISP-B
/routing rule add src-address=192.168.10.10/32 action=lookup-only-in-table table=to-ISP-A comment=PC1-via-ISP-A
```

### 4. Method 2: mangle routing mark (EDGE)

```routeros
/routing rule disable [find comment~"via-ISP"]
/ip firewall mangle add chain=prerouting in-interface=ether4 src-address=192.168.10.20 \
    dst-address-type=!local action=mark-routing new-routing-mark=to-ISP-B passthrough=no \
    comment=PC2-mark-ISP-B
/ip firewall mangle print stats
```

Not run in this lab: the same mangle action with `protocol=tcp dst-port=80,443` and no source address would send only web traffic from the whole LAN through ISP-B. VPCS cannot open web connections, so it could not be tested here.

## 📊 Results

Recorded on 2026-12-16.

| Test | Expected | Recorded |
|---|---|---|
| EDGE ping `203.0.113.1` | Replies through ISP-A | ✅ 7/7, `TTL 63` |
| PC1 and PC2 trace, no policy | Hop 2 `172.16.1.1` | ✅ Both `172.16.1.1` |
| Extra tables | One active default route each | ✅ `PBR-ISP-A` and `PBR-ISP-B` both `AS`, without `@main` |
| PC2 trace, routing rule | Hop 2 `172.16.2.1` | ✅ `172.16.2.1`; PC1 still `172.16.1.1` |
| NET Torch on `ether3` during PC2 ping | Source `172.16.2.2` | ✅ icmp `172.16.2.2` → `203.0.113.1` |
| PC2 trace, rules disabled | Back to `172.16.1.1` | ✅ `172.16.1.1` |
| PC2 trace, mangle mark | Hop 2 `172.16.2.1`, counter rises | ✅ `172.16.2.1`; 18 packets matched; PC1 still `172.16.1.1` |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| `input does not match any value of routing-table` | The table was not created first | Routing → Tables → New, with FIB |
| Traffic still goes to ISP-A | Table without FIB, rule disabled, or a typo in the table name | Routing → Tables and Rules. In this run a first table was typed `to_ISP-A` and had to be corrected |
| Route in `to-ISP-B` is not active | Gateway cannot be resolved | Check that `172.16.2.0/30` is `DAC` in `main`; write the gateway as `172.16.2.1@main` |
| PC2 loses its gateway after the rule | Rule on the whole `/24` catches traffic to `192.168.10.1` | Use a `/32` source, or add a `lookup` rule with table `main` above it |
| Replies never return via ISP-B | No masquerade on `ether3` | IP → Firewall → NAT, rule `NAT-ISP-B` |
| Mangle counter rises but the path does not change | New Routing Mark left at `main`, or FastTrack from a default config | Action tab: `to-ISP-B`; disable FastTrack for the lab |
| Both methods active, results confusing | Mangle is applied before the rules | Use one method at a time |

## ⚠️ Limitations

- The "internet" is one CHR with loopback addresses, not a real upstream.
- Only source-based policy was tested. Port-based policy is described but VPCS cannot open web connections.
- No failure was tested. With `lookup-only-in-table`, PC2 has no internet when ISP-B fails; LAB-05 looks at failure detection.
- The mangle counter was read once after the traces, so 18 packets is the traffic of those tests, not a rate.

## 💡 Lessons learned

- A routing table does nothing by itself. Part B added two tables, and the traces did not change until Part C sent traffic to one.
- Turning the rules off before the mangle test made the proof clean: PC2 went back to ISP-A first, so the move to ISP-B in Part D can only be the mangle rule.
- Policy routing needs NAT per uplink. Torch showed `172.16.2.2` on NET; with `192.168.10.20` the provider could not have replied.
- In RouterOS 7 the gateway of an extra table is found in `main` without `@main`, so the guide's warning was not needed on 7.23.8.
- WinBox fills mangle Action with `main` and Passthrough on. Read every field before **OK**.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **Policy routing (PBR)** | Choosing a route by more than the destination, for example by sender. |
| **Routing table** | A set of routes; RouterOS 7 can have several. `main` is the default one. |
| **FIB** | Forwarding Information Base: the routes the router really uses to forward packets. |
| **Routing rule** | An entry that sends matching traffic to a chosen table. |
| **Mangle** | The firewall part that marks or changes packets instead of allowing or dropping them. |
| **Routing mark** | A label from mangle that names the table to use. |
| **Prerouting** | The firewall chain that runs as a packet arrives, before the route is chosen. |
| **Passthrough** | Whether the firewall keeps checking later rules after this one matched. |
| **Masquerade (NAT)** | Replacing the sender address with the router's own outgoing address. |
| **Dual-WAN** | A router with two internet uplinks. |
| **Loopback** | An interface with no cable, used to hold addresses that are always up. |
| **Torch** | A RouterOS tool that lists the traffic passing a port, live. |
| **Trace / hop** | A test that lists every router on the way / one router on that list. |
| **TTL** | A counter in each packet; each router lowers it by one. |
| **ICMP** | The protocol behind ping and the error messages routers send. |
| **FastTrack** | A shortcut that skips most firewall processing for established traffic. |
| **`/30`, `/32`** | Network size: `/30` fits a link between two routers, `/32` is one single address. |
| **Default route** | The route `0.0.0.0/0`, used when nothing more specific matches. |
| **CHR / GNS3 / VPCS** | Virtual MikroTik router / network simulator / tiny simulated PC. |
| **WinBox** | The graphical program for managing MikroTik routers. |

## 🗂️ Files

| File | Content |
|---|---|
| `Topology.png` | GNS3 topology |
| `EDGE - Identity.png`, `… - Management Address.png`, `… - Neighbors.png`, `… - Restore Point.png` (one set per router) | Before you start |
| `NET - New Loopback Bridge.png`, `NET - Addresses.png`, `NET - Routes.png`, `ISP-A - Addresses.png`, `ISP-A - Routes.png`, `ISP-B - Addresses.png`, `ISP-B - Routes.png`, `EDGE - Addresses.png`, `EDGE - Routes Before Policy.png`, `EDGE - NAT ISP-A.png`, `EDGE - NAT ISP-B.png`, `EDGE - Ping Server.png`, `EDGE - Ping ISP-B.png`, `PC1 - IP Address.png`, `PC2 - IP Address.png`, `PC1 - Trace Before Policy.png`, `PC2 - Trace Before Policy.png` | Part A |
| `EDGE - Routing Tables.png`, `EDGE - Policy Route ISP-A.png`, `EDGE - Policy Route ISP-B.png`, `EDGE - Policy Routes.png` | Part B |
| `EDGE - Rule PC2.png`, `EDGE - Rule PC1.png`, `PC1 - Trace with Rule.png`, `PC2 - Trace with Rule.png`, `NET - Torch ISP-B.png`, `PC2 - Ping during Torch.png` | Part C |
| `EDGE - Rules Disabled.png`, `PC2 - Trace Rules Off.png`, `EDGE - Mangle General.png`, `EDGE - Mangle Extra.png`, `EDGE - Mangle Action.png`, `PC2 - Trace with Mangle.png`, `PC1 - Trace with Mangle.png`, `EDGE - Mangle Stats.png` | Part D |
| `EDGE - Export.png`, `ISP-A - Export.png`, `ISP-B - Export.png`, `NET - Export.png` | Final exports |
| `LAB-04-CHR-EDGE.rsc`, `LAB-04-CHR-ISP-A.rsc`, `LAB-04-CHR-ISP-B.rsc`, `LAB-04-CHR-NET.rsc` | Final configuration, `system id` hidden |

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-03 — Gateway Check and Failover](../LAB-03%20Gateway%20Check%20and%20Failover/) · Next: [LAB-05 — Recursive Next-Hop and Scope](../LAB-05%20Recursive%20Next-Hop%20and%20Scope/)
