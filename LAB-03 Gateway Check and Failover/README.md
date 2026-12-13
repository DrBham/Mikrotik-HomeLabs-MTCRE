# LAB-03 — Gateway Check and Failover

**A backup route that takes over on its own when the next router stops answering, even though the local cable still looks healthy.**

**Status:** Completed · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.23.8, VPCS, WinBox 4 · **Evidence:** recorded (2026-12-13): the failure, failover and failback below were run and captured
**Skills:** MTCRE Module 1: gateway reachability check (`check-gateway`), route distance, floating static route, failover and failback

## 📝 Plain summary

A backup road is useless if nobody notices that the main road is closed. A router only sees its own port: if the router at the other end dies, the local port can stay "up" and traffic keeps going into a dead link. This lab breaks the far end of the link between routers R1 and R3 and shows exactly that. It then makes R1 ping R3 regularly, so R1 notices the silence and moves the traffic to the backup path through R2.

| Part | What is done | Recorded result |
|---|---|---|
| A | Main and backup route, no check; R3 `ether2` disabled | 28 pings lost; the backup never took over, and the ping returned only after the link was repaired |
| B | Same failure with `check-gateway=ping` on the main route | 11 pings lost (about 20 seconds), then replies through R2 |
| C | R3 `ether2` enabled again | The main route became active again by itself |

## 🗺️ Topology

The triangle from LAB-01 and LAB-02, with no new cables. The main path is R1 `ether3` to R3 `ether2`; the backup path goes through R2. The second R1–R3 cable (`ether5`) from LAB-02 stays connected, but its addresses are disabled.

![LAB-03 GNS3 topology: CHR-R1, CHR-R2 and CHR-R3 in a triangle, one PC behind each router](<Topology.png>)

### Addressing

| Device | Interface | Address | Link |
|---|---|---|---|
| CHR-R1 | `ether2` / `ether3` / `ether4` | `10.0.12.1/30` / `10.0.13.1/30` / `192.168.1.1/24` | to R2 / to R3 / LAN 1 |
| CHR-R2 | `ether2` / `ether3` / `ether4` | `10.0.12.2/30` / `10.0.23.1/30` / `192.168.2.1/24` | to R1 / to R3 / LAN 2 |
| CHR-R3 | `ether2` / `ether3` / `ether4` | `10.0.13.2/30` / `10.0.23.2/30` / `192.168.3.1/24` | to R1 / to R2 / LAN 3 |
| PC1 / PC3 | Ethernet | `192.168.1.10/24` / `192.168.3.10/24` | LAN 1 / LAN 3 |

Routes used in this lab:

| Router | Destination | Main route (distance 1) | Backup route (distance 10) |
|---|---|---|---|
| CHR-R1 | LAN 3, `192.168.3.0/24` | `LAN3-via-R3`, gateway `10.0.13.2` | `LAN3-backup-via-R2`, gateway `10.0.12.2` |
| CHR-R3 | LAN 1, `192.168.1.0/24` | `LAN1-via-R1`, gateway `10.0.13.1` | `LAN1-backup-via-R2`, gateway `10.0.23.1` |

## 📚 Theory

### Why a route stays active on a dead path

A static route is active while its gateway can be reached through a connected network, and a connected network exists while its port is **running**. If the far router fails, the local port may keep running. The route then stays active and the traffic is lost: a **black hole**.

That is why the failure in this lab is made on the **far** side. Disabling R1's own port would not test anything, because R1 would notice that at once.

### `check-gateway`

With `check-gateway`, the router tests the gateway itself:

| Value | How it tests |
|---|---|
| `ping` | Sends a ping (ICMP echo request) to the gateway. Used here |
| `arp` | Sends an ARP request, which asks for the gateway's hardware address |
| `bfd` | Uses BFD, a protocol made to detect broken links, which both routers must run |

Three timers in `/routing settings` control the ping check. The [manual](https://manual.mikrotik.com/docs/user-guides/routing-and-networking-protocols/routing-decision.md) gives the same defaults that this router showed:

| Setting | Value | Meaning |
|---|---|---|
| `check-gateway-ping-interval` | `10s` | Time between checks |
| `check-gateway-ping-timeout` | `1s` | How long to wait for a reply |
| `check-gateway-ping-count` | `2` | Missed replies before the gateway counts as unreachable |

Two missed checks, 10 seconds apart, give an expected failover time of roughly 11 to 21 seconds, depending on when the link breaks between two checks. One reply makes the gateway reachable again.

### Floating route

The backup has the same destination as the main route but a higher **distance**, `10` instead of `1`. The lower distance wins, so the backup waits until the main route becomes inactive. With equal distances both would be used at once, which is the ECMP case in LAB-02.

### Both directions need a backup

A ping is two trips: a request and a reply. When R3 `ether2` is down, R3 also loses its direct way back to LAN 1. Without `LAN1-backup-via-R2`, requests would reach PC3 but the replies would have no route. R3 needs no gateway check here, because the failed port is its own.

### What TTL shows

**TTL** is a counter that each router lowers by one. PC3 starts at 64, so PC1 can count the routers on the **reply** path:

| TTL at PC1 | Reply path | Routers |
|---|---|---|
| `62` | R3, R1 | 2 |
| `61` | R3, R2, R1 | 3 |

TTL says nothing about the path of the request. R1's routing table shows that one.

### Flags in the screenshots

| WinBox | Where | Meaning |
|---|---|---|
| `DAC` | Routes | Dynamic, active, connected: made by the router for its own network |
| `DAC+` | Routes | The same, with several equal entries (`+` = ECMP) |
| `AS` | Routes | Active static route: typed by hand and in use |
| `S` (blue line) | Routes | Static route that is ready but not in use, here the waiting backup |
| `USI` | Routes | Unreachable, static, inactive: the gateway check failed |
| `XS` | Routes | Disabled static route |
| `R` | Interfaces | Running: the port is up |
| `X` | Interfaces, Addresses | Disabled |

### Other names and symbols

| Text | Meaning |
|---|---|
| `icmp_seq=27 timeout` | Ping number 27 got no reply |
| `-t` in `ping 192.168.3.10 -t` | Keep pinging until stopped with `Ctrl+C` |
| `10.0.13.2%ether3` | Next router `10.0.13.2`, sent out of port `ether3` |
| Immediate Gateway | The next router and port that are really used |
| `Scope`, `Target Scope` | Numbers that limit which routes may be used to find a gateway; defaults here, covered in LAB-05 |
| `policy-rules`, `single-process` | Other routing settings in the same output; not used in this lab |
| `[find comment=LAN3-via-R3]` | Selects the entry with that comment |
| `<SYSTEM_ID>` | Placeholder for a private value that was removed |

## 🚀 Rebuild and verify

> Run on 2026-12-13 and captured in the screenshots shown (`recorded`). The steps use WinBox; the same settings as commands are in [Configuration](#-configuration).

**You need:** the three routers as [LAB-02](../LAB-02%20ECMP%20and%20Gateway%20via%20Interface/) left them, and WinBox. The cables are the same as in LAB-02, so both labs share the GNS3 canvas [`GNS3/LAB-02-03-MTCRE/LAB-02-03-MTCRE.gns3`](../GNS3/LAB-02-03-MTCRE/LAB-02-03-MTCRE.gns3).

### Before you start

1. **Save a restore point** on each router, with the router's own name: Files → **Backup**, name `before-LAB-03-CHR-R1`, and in New Terminal `/export file=before-LAB-03-CHR-R1`.

   | CHR-R2 | CHR-R3 |
   |---|---|
   | ![CHR-R2 export before the lab](<R2 - Export Before.png>) | ![CHR-R3 export before the lab](<R3 - Export Before.png>) |

   No export was taken on CHR-R1 in this run. Its starting point is the final LAB-02 export, [`LAB-02-CHR-R1.rsc`](../LAB-02%20ECMP%20and%20Gateway%20via%20Interface/LAB-02-CHR-R1.rsc).

2. **Disable the LAB-02 addresses.** IP → Addresses: `LAB02-link2` on CHR-R1 and CHR-R3, and the four `LAB02-test` entries on CHR-R3. With `LAB02-link2` still active, `10.0.13.2` could answer over the second cable and the failure would not be a clean one.

   ✅ All of them show `X`.

   | CHR-R1 | CHR-R3 |
   |---|---|
   | ![CHR-R1 addresses: LAB02-link2 disabled](<R1 - LAB02 Link Disabled.png>) | ![CHR-R3 addresses: LAB02-link2 and four LAB02-test entries disabled](<R3 - Addresses After.png>) |

3. **Remove the fixed port from the main route on CHR-R1.** IP → Routes, open `LAN3-via-R3`, clear **Interface** next to Gateway so that only `10.0.13.2` is left, then **OK**. One cable is left, so R1 finds the port by itself.

   ✅ Immediate Gateway reads `10.0.13.2%ether3`.

   ![CHR-R1 route LAN3-via-R3: gateway 10.0.13.2 without an interface](<R1 - Gateway Without Interface.png>)

4. **Enable the backup on CHR-R1.** IP → Routes, select `LAN3-backup-via-R2` (made in LAB-01, distance `10`), click **Enable**. Leave `SUMMARY-via-R2` and `LAB02-LAN3-via-R2` disabled.

5. **Add the return backup on CHR-R3.** IP → Routes → **New**: Dst. Address `192.168.1.0/24`, Gateway `10.0.23.1`, Distance `10`, Comment `LAN1-backup-via-R2`, then **OK**.

   ![CHR-R3 route LAN1-backup-via-R2: 192.168.1.0/24 via 10.0.23.1, distance 10](<R3 - Backup Route.png>)

   ✅ On both routers the main route is `AS` and the backup is `S`:

   | CHR-R1 | CHR-R3 |
   |---|---|
   | ![CHR-R1 routes: LAN3-via-R3 AS, LAN3-backup-via-R2 S](<R1 - Routes Before Failure.png>) | ![CHR-R3 routes: LAN1-via-R1 AS, LAN1-backup-via-R2 S](<R3 - Routes Before Failure.png>) |

   The CHR-R3 picture was taken before the `LAB02-test` addresses were disabled, so `192.168.3.0/24` still appears five times as `DAC+`.

### Part A: the link fails and nobody notices

1. **Start a continuous ping on PC1:** `ping 192.168.3.10 -t`.

   ✅ Replies with `ttl=62`, the direct path.

   ![PC1 pings 192.168.3.10, ttl=62](<PC1 - Ping Before Failure.png>)

2. **Break the far end.** On CHR-R3, Interfaces, select `ether2`, click **Disable**. WinBox stays connected because it uses `ether1`.

   ✅ The pings stop and do not come back:

   | CHR-R3 | PC1 |
   |---|---|
   | ![CHR-R3 interfaces: ether2 disabled](<R3 - ether2 Disabled.png>) | ![PC1: replies up to icmp_seq 19, timeouts from 20](<PC1 - Ping Black Hole.png>) |

3. **Look at CHR-R1 while the link is down.**

   ✅ `ether3` is still `R`, `LAN3-via-R3` is still `AS` and the backup is still `S`. R1 has no idea that anything is wrong:

   | Interfaces | Routes |
   |---|---|
   | ![CHR-R1 interfaces: ether3 still running](<R1 - ether3 Still Running.png>) | ![CHR-R1 routes: LAN3-via-R3 still AS while the link is dead](<R1 - Routes Black Hole.png>) |

4. **Repair the link.** Enable `ether2` on CHR-R3.

   ✅ Replies return at `icmp_seq=48`. Pings 20 to 47 were lost: 28 pings.

   ![PC1: timeouts up to icmp_seq 47, replies from 48](<PC1 - Ping After Repair.png>)

### Part B: the same failure with a gateway check

1. **Read the timers** in New Terminal on CHR-R1: `/routing settings print`.

   ✅ `10s`, `1s` and `2`.

   ![CHR-R1 routing settings: check-gateway ping interval 10s, timeout 1s, count 2](<R1 - Check Timers.png>)

2. **Turn the check on.** On CHR-R1 open `LAN3-via-R3`, click `+` at **Check Gateway**, choose `ping`, then **OK**. The check goes on the main route, because that is the route that must give way.

   ✅ The route stays `AS`, because R3 answers.

   ![CHR-R1 route LAN3-via-R3 with Check Gateway set to ping, before OK](<R1 - Set Check Gateway.png>)

3. **Break the link again.** Start `ping 192.168.3.10 -t` on PC1, then disable `ether2` on CHR-R3 and leave it down.

   ✅ Pings 27 to 37 are lost, 11 in total. Then replies return by themselves with `ttl=61`, the path through R2:

   ![PC1: icmp_seq 27 to 37 lost, then replies with ttl=61](<PC1 - Ping Failover.png>)

4. **Look at CHR-R1 while the link is still down.**

   ✅ `LAN3-via-R3` is `USI` and `LAN3-backup-via-R2` is `AS`:

   ![CHR-R1 routes: LAN3-via-R3 USI, LAN3-backup-via-R2 AS](<R1 - Routes Failover.png>)

### Part C: the link comes back

1. **Enable `ether2` on CHR-R3** and wait for the next check, up to about 10 seconds.

   ✅ `LAN3-via-R3` is `AS` again and the backup is back to `S`. Nothing was changed on R1:

   | CHR-R3 | CHR-R1 |
   |---|---|
   | ![CHR-R3 interfaces: ether2 running again](<R3 - ether2 Enabled.png>) | ![CHR-R1 routes: LAN3-via-R3 AS again, backup S](<R1 - Routes Failback.png>) |

2. **Check the ping on PC1**, still running since Part B.

   ✅ `ttl=62` again, so the replies use the direct link too:

   ![PC1: replies with ttl=62 after the repair](<PC1 - Ping Failback.png>)

3. **Export** in New Terminal on CHR-R1 and CHR-R3, then copy the files out with WinBox → Files. CHR-R2 was not changed.

   | CHR-R1 | CHR-R3 |
   |---|---|
   | ![CHR-R1 export LAB-03-CHR-R1](<R1 - Export.png>) | ![CHR-R3 export LAB-03-CHR-R3](<R3 - Export.png>) |

**Reset:** load the restore point on each router, for example `/system backup load name=before-LAB-03-CHR-R3.backup`.

## 🔧 Configuration

The same settings as RouterOS commands, matching the final state in the exports. They are `traced`: this run used WinBox, so the commands themselves were not typed.

```routeros
# CHR-R1: LAB-02 link off, main route without a fixed port, backup on, gateway check on
/ip address disable [find comment=LAB02-link2]
/ip route set [find comment=LAN3-via-R3] gateway=10.0.13.2
/ip route enable [find comment=LAN3-backup-via-R2]
/ip route set [find comment=LAN3-via-R3] check-gateway=ping

# CHR-R3: LAB-02 addresses off, return backup
/ip address disable [find comment=LAB02-link2]
/ip address disable [find comment=LAB02-test]
/ip route add dst-address=192.168.1.0/24 gateway=10.0.23.1 distance=10 comment=LAN1-backup-via-R2
```

Break and repair the link on CHR-R3:

```routeros
/interface disable ether2
/interface enable ether2
```

## 📊 Results

Recorded on 2026-12-13.

| Test | Expected | Recorded |
|---|---|---|
| R3 `ether2` down, no check | No failover | ✅ 28 pings lost (20–47), until the link was repaired |
| R1 during that failure | Port and route look healthy | ✅ `ether3` `R`, `LAN3-via-R3` `AS` |
| R3 `ether2` down, `check-gateway=ping` | Failover in about 11–21 s | ✅ 11 pings lost (27–37), about 20 s |
| Path after failover | Through R2, `ttl=61` | ✅ `ttl=61`; main route `USI`, backup `AS` |
| Link repaired | Main route active again | ✅ `LAN3-via-R3` `AS`, backup `S`; PC1 back at `ttl=62` |

The 20 seconds is an estimate from the screenshot times. During an outage PC1 sends a ping about every 2 seconds, so the number of lost pings is not the number of seconds.

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| The backup never takes over | No `check-gateway`, and R1 `ether3` is still running | Set Check Gateway to `ping` on the main route and click **OK** |
| R1 shows the backup `AS`, but the ping still fails | R3 has no way back to LAN 1 | Add `LAN1-backup-via-R2` on CHR-R3 |
| Nothing fails when R3 `ether2` is disabled | `LAB02-link2` is still active on `ether5` | Disable it on CHR-R1 and CHR-R3 |
| The main route is `USI` although the link is up | R3 does not answer ping, for example because of a firewall rule | `/ping 10.0.13.2` from CHR-R1 |
| Both routes to LAN 3 are active | Same distance, so ECMP | Give the backup a higher distance |

## ⚠️ Limitations

- The check proves only that the next router answers. A failure further away is not noticed; LAB-05 deals with that.
- Each failure was made once. Failover time changes with the moment the link breaks, so 11 lost pings is one example, not an average.
- Only `check-gateway=ping` with default timers was tested, not `arp`, `bfd` or shorter timers.
- The failure was a disabled port. A crashed router or a pulled cable was not tested.

## 💡 Lessons learned

- "Port up" and "path works" are different facts. In Part A every sign on R1 was healthy while all traffic was lost.
- A backup route alone is not failover. The same backup was ready in Part A and Part B; only the check made R1 use it.
- The return path needs its own backup. Failover on R1 would not have helped if R3 could not answer through R2.
- TTL shows the way back and the routing table shows the way out. Proving a path change takes both.
- Leftovers from an earlier lab can spoil a test. The second cable from LAB-02 had to be switched off first, or the gateway could have kept answering.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **Gateway / next hop** | The neighbour router a packet is handed to. |
| **Gateway check** | The router testing whether its next hop still answers. |
| **Failover / failback** | Moving to the backup path when the main one fails / returning to the main path after the repair. |
| **Black hole** | A path where traffic is sent but silently lost. |
| **Route / static route** | A rule saying "to reach this network, send to that router" / one typed in by hand. |
| **Distance** | Preference number for routes to the same network; lower wins. |
| **Floating route** | A backup route with a higher distance. |
| **ECMP** | Using several equal routes to one destination at the same time. |
| **Interface** | A network port of the router, such as `ether3`. |
| **Running** | The router sees the port as up. |
| **ICMP, ping** | The protocol behind the ping test, which checks whether a device answers. |
| **ARP** | The protocol that finds a neighbour's hardware address from its IP address. |
| **BFD** | A protocol made to detect broken links between routers quickly. |
| **TTL** | A counter in each packet; each router lowers it by one. |
| **`/24`, `/30`** | Network size; a bigger number is a smaller network. `/30` fits a link between two routers. |
| **LAN** | The local network behind one router. |
| **CHR / GNS3 / VPCS** | Virtual MikroTik router / network simulator / tiny simulated PC. |
| **WinBox** | The graphical program for managing MikroTik routers. |

## 🗂️ Files

| File | Content |
|---|---|
| `Topology.png` | GNS3 topology, same cabling as LAB-02 |
| `R2 - Export Before.png`, `R3 - Export Before.png` | Exports before the lab |
| `R1 - LAB02 Link Disabled.png`, `R3 - Addresses After.png`, `R1 - Gateway Without Interface.png`, `R3 - Backup Route.png`, `R1 - Routes Before Failure.png`, `R3 - Routes Before Failure.png` | Preparation |
| `PC1 - Ping Before Failure.png`, `R3 - ether2 Disabled.png`, `PC1 - Ping Black Hole.png`, `R1 - ether3 Still Running.png`, `R1 - Routes Black Hole.png`, `PC1 - Ping After Repair.png` | Part A |
| `R1 - Check Timers.png`, `R1 - Set Check Gateway.png`, `PC1 - Ping Failover.png`, `R1 - Routes Failover.png` | Part B |
| `R3 - ether2 Enabled.png`, `R1 - Routes Failback.png`, `PC1 - Ping Failback.png` | Part C |
| `R1 - Export.png`, `R3 - Export.png` | Final exports |
| `LAB-03-CHR-R1.rsc`, `LAB-03-CHR-R3.rsc` | Final configuration, `system id` hidden |

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-02 — ECMP and Gateway via Interface](../LAB-02%20ECMP%20and%20Gateway%20via%20Interface/) · Next: [LAB-04 — Policy Routing](../LAB-04%20Policy%20Routing/)
