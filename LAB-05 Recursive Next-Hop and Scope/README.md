# LAB-05 — Recursive Next-Hop and Scope

**Dual-provider failover that notices when a provider's own upstream dies, not just its cable.**

**Status:** Completed · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.23.8, VPCS, WinBox 4 · **Evidence:** recorded (2026-12-17): every part below was run and captured
**Skills:** MTCRE Module 1: recursive next-hop lookup, `scope` and `target-scope`, `check-gateway` on a recursive gateway

## 📝 Plain summary

In LAB-03 the router checked its direct neighbour. But a provider's router can answer pings while its own link to the internet is broken. This lab first shows that problem: the office router keeps sending traffic into a dead provider. Then the router is told to check a host **beyond** each provider. The default route points at that far host, the router works out the real next hop by itself (a **recursive** lookup), and when the far host stops answering, traffic moves to the other provider.

| Part | What is done | Recorded result |
|---|---|---|
| A | Plain failover as in LAB-03: `check-gateway` on the ISP-A address | Break ISP-A's upstream: ISP-A still answers, so no failover; PC1 lost the server for the whole 50 s test |
| B | Host routes to two check hosts, pinned to one provider each with `scope=10` | `198.51.100.1` always via ISP-A, `198.51.100.2` always via ISP-B |
| C | Default routes with recursive gateways, `target-scope=11`, `check-gateway=ping` | Default via check host A active with `immediate-gw=172.16.1.1%ether2`; via check host B on standby |
| D | Break ISP-A's upstream again | 14 pings lost, then PC1 reached the server again through ISP-B; back to ISP-A after the repair |
| Extra | Host route left at the static default `scope=30` | The recursive default route turned unreachable |

## 🗺️ Topology

Same network as [LAB-04](../LAB-04%20Policy%20Routing/). The failure is made **behind** ISP-A: CHR-NET `ether2`, the link from NET to ISP-A, is disabled. ISP-A itself stays up and keeps answering EDGE.

![LAB-05 GNS3 topology, same as LAB-04: CHR-EDGE reaches CHR-NET through CHR-ISP-A or CHR-ISP-B](<../LAB-04 Policy Routing/Topology.png>)

### Addressing

| Device | Interface | Address | Link |
|---|---|---|---|
| CHR-EDGE | `ether1` / `ether2` / `ether3` / `ether4` | `192.168.56.101/24` / `172.16.1.2/30` / `172.16.2.2/30` / `192.168.10.1/24` | Mgmt / ISP-A / ISP-B / office LAN |
| CHR-ISP-A | `ether1` / `ether2` / `ether3` | `192.168.56.102/24` / `172.16.1.1/30` / `172.16.11.2/30` | Mgmt / EDGE / NET |
| CHR-ISP-B | `ether1` / `ether2` / `ether3` | `192.168.56.103/24` / `172.16.2.1/30` / `172.16.12.2/30` | Mgmt / EDGE / NET |
| CHR-NET | `ether1` / `ether2` / `ether3` | `192.168.56.104/24` / `172.16.11.1/30` / `172.16.12.1/30` | Mgmt / ISP-A / ISP-B |
| CHR-NET | `loopback` (bridge) | `203.0.113.1/32` (server), `198.51.100.1/32` (check host A), `198.51.100.2/32` (check host B) | "Internet" addresses |
| PC1 | Ethernet | `192.168.10.10/24` | Gateway `192.168.10.1` |

How to read a trace in this lab: hop 2 is the provider. `172.16.1.1` means provider A, `172.16.2.1` means provider B.

## 📚 Theory

### Why a neighbour check is not enough

`check-gateway=ping` pings the route's gateway. When the gateway is the provider's router, the check only proves that the cable to the provider works. If the provider loses its own upstream, its router still answers, the route stays active, and the traffic is lost. Part A shows this.

### Recursive next hop

A route's gateway does not have to be a neighbour. If the gateway is `198.51.100.1`, the router looks that address up in its own routing table, finds the host route `198.51.100.1/32 via 172.16.1.1`, and sends the packet to `172.16.1.1`. This second lookup is the **recursive** lookup. The result is the **immediate gateway**, shown as `immediate-gw` in `/ip route print detail`.

### Scope and target-scope

RouterOS limits which routes may be used to resolve a gateway ([manual: nexthop lookup](https://manual.mikrotik.com/docs/user-guides/routing-and-networking-protocols/routing-decision.md)):

- Every route has a **scope**.
- Every route with a gateway has a **target-scope**: the highest scope a route may have to be used for resolving that gateway.

A gateway is resolved only through routes whose `scope` is less than or equal to the route's `target-scope`.

| Route type | Default scope | Default target-scope |
|---|---|---|
| Connected | 10 | 5 |
| Static | 30 | 10 |

With the defaults, a static route's gateway can only be resolved through connected routes (scope 10): next hops must be neighbours. This lab follows the manual's recursive failover example ([manual: WAN failover](https://manual.mikrotik.com/docs/high-availability-solutions/load-balancing/failover-wan-backup.md)): host routes get `scope=10`, default routes get `target-scope=11`. The host routes then qualify (10 ≤ 11). The extra test shows the opposite: a host route left at scope 30 does not.

### Why the check now sees further

`check-gateway=ping` pings the route's gateway, which is now the far check host. The ping travels through ISP-A because the host route pins it there. If anything between EDGE and NET fails, the ping fails, the default route via that check host becomes inactive, and the next default route takes over. The router pings every 10 s by default and marks the gateway unreachable after missed replies, so failover takes some seconds; it was 14 s in this run.

### Why each check host must be pinned

If `198.51.100.1` could also be reached through ISP-B, the check would succeed through the backup path and failover would never happen. The `/32` host routes have no backup, by design.

### Flags and symbols in the screenshots

| Text | Where | Meaning |
|---|---|---|
| `AS` / `As` | WinBox routes / CLI | Active, static: typed by hand and in use |
| `S` / `s` alone | WinBox routes / CLI | Static but not active: here a standby route with a higher distance |
| `XS` / `Xs` | WinBox routes / CLI | Disabled static route |
| `Is` | CLI | Inactive static route: its gateway is not reachable |
| `USI` | WinBox routes | Unreachable, static, inactive. The dialog spells it out as UNREACHABLE STATIC INACTIVE |
| `AS+` | WinBox routes | Active static ECMP route: traffic is shared between equal routes |
| `DAC` | WinBox routes | Dynamic, active, connected: the router's own networks |
| `immediate-gw=172.16.1.1%ether2` | CLI | The real next hop and the interface used to reach it |
| `immediate-gw=""` | CLI | No next hop: the gateway could not be resolved |
| `R` / `X` | Interfaces | Running / disabled |
| `ttl=62` | PC ping | Two routers on the way back: an ISP, then EDGE |
| `*` before the last trace address | Trace | The destination answered with an ICMP message, here port unreachable (`type:3, code:3`). Normal at the end of a VPCS trace |
| `*` before `192.168.10.1` in a ping | PC ping | The reply came from the gateway, not the target: `Destination network unreachable` (`type:3, code:0`) |
| `-t` | VPCS ping | Ping until Ctrl+C, one ping per second |

## 🚀 Rebuild and verify

> Run on 2026-12-17 and captured in the screenshots shown (`recorded`). The steps use WinBox; the same settings as commands are in [Configuration](#-configuration).

**You need:** the LAB-04 network after its Part A (base network, NAT on both uplinks, PC1 at `192.168.10.10`), on the same GNS3 canvas [`GNS3/LAB-04-05-MTCRE/LAB-04-05-MTCRE.gns3`](../GNS3/LAB-04-05-MTCRE/LAB-04-05-MTCRE.gns3). CHR-NET must already hold the check host addresses `198.51.100.1/32` and `198.51.100.2/32` on its `loopback` bridge (LAB-04 Part A step 2).

### Before you start

**Save a restore point** on each router, in New Terminal:

```routeros
/system backup save name=before-LAB-05-EDGE
/export file=before-LAB-05-EDGE
```

| CHR-EDGE | CHR-ISP-A |
|---|---|
| ![CHR-EDGE backup and export before LAB-05](<EDGE - Restore Point.png>) | ![CHR-ISP-A backup and export before LAB-05](<ISP-A - Restore Point.png>) |
| **CHR-ISP-B** | **CHR-NET** |
| ![CHR-ISP-B backup and export before LAB-05](<ISP-B - Restore Point.png>) | ![CHR-NET backup and export before LAB-05](<NET - Restore Point.png>) |

### Part A: check on the neighbour only

1. **Turn off the LAB-04 policy.** On CHR-EDGE, IP → Firewall → Mangle, select `PC2-mark-ISP-B`, click **Disable**. In Routing → Rules both LAB-04 rules must already be disabled. Only the `main` table should decide now.

   ✅ The mangle rule shows `X`.

   ![CHR-EDGE mangle rule PC2-mark-ISP-B disabled, flag X](<EDGE - Mangle Disabled.png>)

2. **Check the neighbour, add a plain backup.** IP → Routes, open `MAIN-default-ISP-A` (gateway `172.16.1.1`), set **Check Gateway** `ping`, **OK**. Then **New**: Dst. Address `0.0.0.0/0`, Gateway `172.16.2.1`, Distance `2`, Comment `LAB05-plain-backup-ISP-B`. This is the LAB-03 style failover.

   | Check on the neighbour | Plain backup |
   |---|---|
   | ![MAIN-default-ISP-A: gateway 172.16.1.1, immediate gateway 172.16.1.1%ether2, check gateway ping, scope 30, target scope 10, active](<EDGE - Neighbour Check Route.png>) | ![New route 0.0.0.0/0 via 172.16.2.1, distance 2, comment LAB05-plain-backup-ISP-B](<EDGE - Plain Backup Route.png>) |

3. **Break the path behind ISP-A.** On PC1 run `ping 203.0.113.1 -t`. On CHR-NET, Interfaces, select `ether2`, click **Disable**.

   ✅ Pings stop at `icmp_seq=18` and do not come back: still timeouts at `icmp_seq=65`, about 50 s later. During the outage EDGE still shows `MAIN-default-ISP-A` as `AS` and the backup as `S` only: ISP-A answers the check, so EDGE never fails over.

   | NET `ether2` disabled | PC1 |
   |---|---|
   | ![CHR-NET ether2 disabled, flag X](<NET - ether2 Disabled Part A.png>) | ![PC1 ping: replies up to seq 17, timeouts from seq 18](<PC1 - Part A Outage Start.png>) |

   | EDGE routes during the outage | PC1 about 50 s later |
   |---|---|
   | ![EDGE routes: MAIN-default-ISP-A still AS, LAB05-plain-backup-ISP-B only S](<EDGE - Part A Routes During Outage.png>) | ![PC1 ping still timing out at seq 43 to 65](<PC1 - Part A Outage 50 s.png>) |

4. **Clean up Part A.** Enable NET `ether2` again. On EDGE, IP → Routes: select `MAIN-default-ISP-A` and click **Disable** (kept for the reset), select `LAB05-plain-backup-ISP-B` and click **Remove**.

   ✅ EDGE has no default route in `main` now, so PC1 gets `Destination network unreachable` from its gateway `192.168.10.1`. Expected until Part C.

   | EDGE routes | PC1 |
   |---|---|
   | ![EDGE routes: MAIN-default-ISP-A disabled XS, plain backup removed](<EDGE - Part A Routes Removed.png>) | ![PC1 ping answered by 192.168.10.1 with destination network unreachable](<PC1 - No Default Route.png>) |

### Part B: pinned host routes to the check hosts

1. **One `/32` per check host, each through one provider only.** On CHR-EDGE, IP → Routes → **New**. Click **+** next to Scope to show the field.

   | Field | Route 1 | Route 2 |
   |---|---|---|
   | Dst. Address | `198.51.100.1/32` | `198.51.100.2/32` |
   | Gateway | `172.16.1.1` | `172.16.2.1` |
   | Scope | `10` | `10` |
   | Comment | `LAB05-CHECK-A-via-ISP-A` | `LAB05-CHECK-B-via-ISP-B` |

   Scope `10` lets these routes resolve a gateway for a route with `target-scope=11` in Part C. The static default would be 30.

   | Check host A | Check host B |
   |---|---|
   | ![New route 198.51.100.1/32 via 172.16.1.1, scope 10](<EDGE - Host Route CHECK-A.png>) | ![New route 198.51.100.2/32 via 172.16.2.1, scope 10](<EDGE - Host Route CHECK-B.png>) |

2. **Trace from EDGE.** Tools → Traceroute to `198.51.100.1`, then to `198.51.100.2`.

   ✅ Check host A: hop 1 `172.16.1.1`. Check host B: hop 1 `172.16.2.1`. Both 0% loss. Each check host is reached through its own provider only.

   | To `198.51.100.1` | To `198.51.100.2` |
   |---|---|
   | ![EDGE traceroute to 198.51.100.1: hop 1 172.16.1.1, hop 2 198.51.100.1](<EDGE - Traceroute CHECK-A.png>) | ![EDGE traceroute to 198.51.100.2: hop 1 172.16.2.1, hop 2 198.51.100.2](<EDGE - Traceroute CHECK-B.png>) |

### Part C: default routes with recursive gateways

1. **Add the two default routes.** IP → Routes → **New**. Click **+** next to Target Scope to show the field.

   | Field | Main | Backup |
   |---|---|---|
   | Dst. Address | `0.0.0.0/0` | `0.0.0.0/0` |
   | Gateway | `198.51.100.1` | `198.51.100.2` |
   | Check Gateway | `ping` | `ping` |
   | Distance | `1` | `2` |
   | Target Scope | `11` | `11` |
   | Comment | `LAB05-DEFAULT-via-CHECK-A` | `LAB05-DEFAULT-via-CHECK-B` |

   | Main | Backup |
   |---|---|
   | ![LAB05-DEFAULT-via-CHECK-A: gateway 198.51.100.1, check ping, distance 1, target scope 11, active](<EDGE - Recursive Default CHECK-A.png>) | ![LAB05-DEFAULT-via-CHECK-B: gateway 198.51.100.2, check ping, distance 2, target scope 11, static only](<EDGE - Recursive Default CHECK-B.png>) |

   The dialog shows Immediate Gateway `unknown` even for the active route. In this WinBox and RouterOS 7.23.8 the field does not show a recursive result; the CLI does (next step).

   ✅ The default via check host A is `AS`, the one via check host B is `S` only.

   ![EDGE routes: both host routes AS, default via CHECK-A AS, default via CHECK-B S](<EDGE - Recursive Defaults.png>)

2. **Read the recursive result.** In New Terminal on EDGE:

   ```routeros
   /ip route print detail where dst-address=0.0.0.0/0
   ```

   ✅ `LAB05-DEFAULT-via-CHECK-A` is `As` with `gateway=198.51.100.1 immediate-gw=172.16.1.1%ether2`: the router looked up the check host and found ISP-A. The backup is `s` with `immediate-gw=172.16.2.1%ether3`, ready to take over.

   ![CLI route detail: default via CHECK-A As with immediate-gw 172.16.1.1%ether2, default via CHECK-B s with immediate-gw 172.16.2.1%ether3](<EDGE - Part C Route Detail.png>)

### Part D: break the path behind ISP-A again

1. **Start a ping, then break the path.** On PC1 run `ping 203.0.113.1 -t`. On CHR-NET disable `ether2`. Do not stop the ping.

   ✅ Pings stop at `icmp_seq=12`. After 14 timeouts PC1 gets replies again from `icmp_seq=26`, without anything typed: EDGE failed over by itself.

   | NET `ether2` disabled | PC1 before the break |
   |---|---|
   | ![CHR-NET ether2 disabled, flag X](<NET - ether2 Disabled Part D.png>) | ![PC1 ping replies up to seq 11, timeouts from seq 12](<PC1 - Part D Ping Before.png>) |

   ![PC1 ping: timeouts seq 12 to 25, replies again from seq 26 with ttl=62](<PC1 - Part D Failover.png>)

2. **Check the path while `ether2` is still down.** On PC1 run `trace 203.0.113.1`; on EDGE run the same `print detail` as in Part C.

   ✅ PC1 trace hop 2 is `172.16.2.1`: provider B. On EDGE the default via check host A is `Is` with `immediate-gw=""`, and the one via check host B is `As`.

   ![PC1 trace during the outage: hop 2 172.16.2.1](<PC1 - Part D Trace via ISP-B.png>)

   ![CLI route detail during the outage: default via CHECK-A Is with empty immediate-gw, default via CHECK-B As](<EDGE - Part D Route Detail.png>)

3. **Repair and check the way back.** Enable NET `ether2`, wait about 30 s, then trace again from PC1.

   ✅ Hop 2 is `172.16.1.1` again: the check through ISP-A answers, so the distance 1 route is active again.

   | NET `ether2` enabled | PC1 |
   |---|---|
   | ![CHR-NET ether2 enabled, flag R](<NET - ether2 Enabled.png>) | ![PC1 trace after the repair: hop 2 172.16.1.1](<PC1 - Trace Back via ISP-A.png>) |

### Extra test: host route at the static default scope

1. **Raise the host route's scope.** Open `LAB05-CHECK-A-via-ISP-A`, set Scope `30`, **OK**. All links work.

   ✅ The default via check host A turns `USI`: unreachable, because a route with scope 30 may not resolve a gateway for a route with `target-scope=11`. The default via check host B takes over (`AS`).

   | Host route at scope 30 | Routes |
   |---|---|
   | ![LAB05-CHECK-A-via-ISP-A with scope set to 30](<EDGE - Host Route Scope 30.png>) | ![EDGE routes: default via CHECK-A USI, default via CHECK-B AS](<EDGE - Scope 30 Routes.png>) |

2. **Put it back.** Open the same host route `198.51.100.1/32` again and set Scope `10`.

   ✅ The default via check host A is `As` again with `immediate-gw=172.16.1.1%ether2`.

   | Host route at scope 10 | CLI |
   |---|---|
   | ![LAB05-CHECK-A-via-ISP-A with scope back at 10](<EDGE - Host Route Scope 10.png>) | ![CLI route detail: default via CHECK-A As with immediate-gw 172.16.1.1%ether2, scope 30, target-scope 11](<EDGE - Scope Restored Detail.png>) |

### Export

In New Terminal on every router, for example `/export file=LAB-05-CHR-EDGE`, then copy the files out with WinBox → Files. Only EDGE changed in this lab; the other three are exported so the whole network can be rebuilt.

| CHR-EDGE | CHR-ISP-A |
|---|---|
| ![CHR-EDGE export LAB-05-CHR-EDGE](<EDGE - Export.png>) | ![CHR-ISP-A export LAB-05-CHR-ISP-A](<ISP-A - Export.png>) |
| **CHR-ISP-B** | **CHR-NET** |
| ![CHR-ISP-B export LAB-05-CHR-ISP-B](<ISP-B - Export.png>) | ![CHR-NET export LAB-05-CHR-NET](<NET - Export.png>) |

**Reset:** load the restore point on each router, for example `/system backup load name=before-LAB-05-EDGE.backup`.

## 🔧 Configuration

The same settings as RouterOS commands, matching the final state in the exports. They are `traced`: this run used WinBox, so the commands themselves were not typed, except the `print` and `export` lines.

### 1. Part A: check on the neighbour only (EDGE)

```routeros
/ip firewall mangle disable [find comment=PC2-mark-ISP-B]
/ip route set [find comment=MAIN-default-ISP-A] check-gateway=ping
/ip route add dst-address=0.0.0.0/0 gateway=172.16.2.1 distance=2 comment=LAB05-plain-backup-ISP-B
```

```routeros
# CHR-NET: break the path behind ISP-A, then repair it
/interface disable ether2
/interface enable ether2
```

Clean up before Part B:

```routeros
/ip route disable [find comment=MAIN-default-ISP-A]
/ip route remove [find comment=LAB05-plain-backup-ISP-B]
```

### 2. Pinned host routes to the check hosts (EDGE)

```routeros
/ip route add dst-address=198.51.100.1/32 gateway=172.16.1.1 scope=10 comment=LAB05-CHECK-A-via-ISP-A
/ip route add dst-address=198.51.100.2/32 gateway=172.16.2.1 scope=10 comment=LAB05-CHECK-B-via-ISP-B
```

### 3. Recursive default routes (EDGE)

```routeros
/ip route add dst-address=0.0.0.0/0 gateway=198.51.100.1 target-scope=11 check-gateway=ping \
    distance=1 comment=LAB05-DEFAULT-via-CHECK-A
/ip route add dst-address=0.0.0.0/0 gateway=198.51.100.2 target-scope=11 check-gateway=ping \
    distance=2 comment=LAB05-DEFAULT-via-CHECK-B

/ip route print detail where dst-address=0.0.0.0/0
```

### 4. Extra test (EDGE)

```routeros
/ip route set [find comment=LAB05-CHECK-A-via-ISP-A] scope=30
/ip route print detail where dst-address=0.0.0.0/0
/ip route set [find comment=LAB05-CHECK-A-via-ISP-A] scope=10
```

## 📊 Results

Recorded on 2026-12-17.

| Test | Expected | Recorded |
|---|---|---|
| Part A: NET `ether2` down, check on `172.16.1.1` | No failover, server unreachable | ✅ Timeouts from seq 18 to 65; `MAIN-default-ISP-A` stayed `AS` |
| Part B: traces to the check hosts | One provider each | ✅ `198.51.100.1` via `172.16.1.1`, `198.51.100.2` via `172.16.2.1` |
| Part C: `immediate-gw` of the main default | `172.16.1.1%ether2` | ✅ `172.16.1.1%ether2`, route `As`; backup `s` |
| Part D: NET `ether2` down | Failover to ISP-B | ✅ 14 pings lost (seq 12 to 25), then replies; trace hop 2 `172.16.2.1` |
| Part D: NET `ether2` back up | Back to ISP-A | ✅ Trace hop 2 `172.16.1.1` |
| Host route at `scope=30` | Recursive default route unreachable | ✅ `USI`; backup `AS`. Back to `As` at `scope=10` |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Recursive default route `USI` or `Is` while all links work | Host route scope higher than the default's target-scope | `scope=10` on the host route, `target-scope=11` on the default. In this run the value 10 was first typed into the default route instead of the host route; the default route stayed `Is` until the host route itself was set back to 10 |
| Both defaults `AS+` | Same distance on both | In this run the main default was edited to distance 2 by mistake, which made ECMP and shared traffic over both providers. Set the main one back to `1` |
| No failover when ISP-A upstream fails | Check on the neighbour, or check host reachable via the other provider too | Gateway must be the far check host; keep only the pinned `/32` |
| Both default routes inactive | Check hosts unreachable: NET missing return routes | NET needs routes to `172.16.1.0/30` and `172.16.2.0/30` |
| Failover, but replies lost | No masquerade on the backup uplink | IP → Firewall → NAT, rule on `ether3` |
| Immediate Gateway `unknown` in WinBox | The dialog does not show recursive results | Use `/ip route print detail` |
| WinBox cannot connect to `.104`, IPv6 login works | The laptop's ARP entry for `192.168.56.104` pointed at a device that held the address earlier | Wait for the entry to expire or clear it (`arp -d`, needs an elevated prompt), then reconnect |

The ECMP mistake as it looked in WinBox: both defaults `AS+` at distance 2. The comments still had a typo (`DEAFULT`), corrected right after.

![EDGE routes: both recursive default routes AS+ at distance 2, an ECMP pair](<EDGE - ECMP by Mistake.png>)

## ⚠️ Limitations

- One CHR plays the whole internet, so "upstream failure" is a disabled interface.
- If a check host itself goes down, that provider is treated as down. Real setups use two public check hosts per provider so one lost host does not trigger failover.
- The failover time depends on when the 10 s check runs; it was measured once (14 lost pings), not averaged.
- PC2 and the LAB-04 policy were not used: the mangle rule and routing rules stay disabled.

## 💡 Lessons learned

- A route that checks only its neighbour cannot see a failure one hop further. Part A lost the server for more than 50 s with a working backup in place.
- A gateway can be any address the router can resolve. The lookup that resolves it is limited by scope and target-scope, and those two numbers decide whether a recursive route works at all.
- The check host routes must have no alternative path, or the check proves nothing.
- In WinBox, read recursive routes in the CLI: the dialog shows Immediate Gateway `unknown` even when the route is active.
- Edit the right route: the host route and the default route look alike in the list, and two edits in this run went to the wrong one.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **Recursive lookup** | Looking up the gateway address itself in the routing table to find the real next hop. |
| **Scope** | A number on each route. A route can resolve gateways only for routes whose target-scope is at least this number. |
| **Target-scope** | The highest scope a route may use to resolve its own gateway. |
| **Host route (`/32`)** | A route to exactly one address. |
| **Check host** | A far address pinged to prove a whole path works. |
| **`immediate-gw`** | The neighbour and interface the router really uses for a route. |
| **Upstream** | The provider's own connection towards the rest of the internet. |
| **Failover** | Moving traffic to a backup path when the main one fails. |
| **Distance** | The preference of a route; the lowest distance wins. |
| **ECMP** | Equal-cost multipath: several active routes with the same distance share the traffic. |

## 🗂️ Files

| File | Content |
|---|---|
| [`Topology.png`](../LAB-04%20Policy%20Routing/Topology.png) | GNS3 topology, stored in the LAB-04 folder |
| [`LAB-05-CHR-EDGE.rsc`](LAB-05-CHR-EDGE.rsc) | EDGE export after the run, with the LAB-05 routes |
| [`LAB-05-CHR-ISP-A.rsc`](LAB-05-CHR-ISP-A.rsc) | ISP-A export (unchanged from LAB-04) |
| [`LAB-05-CHR-ISP-B.rsc`](LAB-05-CHR-ISP-B.rsc) | ISP-B export (unchanged from LAB-04) |
| [`LAB-05-CHR-NET.rsc`](LAB-05-CHR-NET.rsc) | NET export (unchanged from LAB-04) |
| `*.png` | Screenshots of each step, named `<device> - <what it shows>.png` |

The exports were made without `show-sensitive`; the `system id` line is replaced with `<SYSTEM_ID>`.

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-04](../LAB-04%20Policy%20Routing/) · Next: [LAB-06 — Point-to-Point Addressing](../LAB-06%20Point-to-Point%20Addressing/)
