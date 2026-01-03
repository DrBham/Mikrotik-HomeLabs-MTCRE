# LAB-03 — Gateway Check and Failover

**A backup route that takes over on its own when the main next hop stops answering, even though the cable still looks up.**

**Status:** Planned · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.21.5, VPCS, WinBox · **Evidence:** traced (commands written from the RouterOS 7 manual, not run yet)
**Skills:** MTCRE Module 1: gateway reachability check (`check-gateway`), route distance, floating static route, failover time

<!-- Add Topology.png from GNS3 after the lab run -->

## 📝 Plain summary

A backup route is useless if the router never notices that the main road is broken. On virtual links, and on many real ones, a router's own port stays "up" when the far side dies. This lab breaks the far end of the R1–R3 link and shows R1 keep sending traffic into a dead link. Then it adds a gateway check, so R1 pings its next hop, notices the silence and moves the traffic to the backup path through R2.

| Part | What is done | Expected result |
|---|---|---|
| A | Main route to LAN 3 via R3 (distance 1), backup via R2 (distance 2), no check | Backup never activates when R3 `ether2` is disabled: PC1 loses LAN 3 |
| B | Add `check-gateway=ping` to the main route | About 20 s after R3 `ether2` goes down, the backup becomes active and PC1 reaches LAN 3 again |
| C | Bring the link back | Main route returns; traffic moves back to the direct link |

## 🗺️ Topology

The LAB-01 triangle. The failure is made on the **far** side: R3 `ether2` is disabled, so R1 `ether3` stays running.

```text
                    CHR-R2
            ether2 /      \ ether3
      10.0.12.0/30          10.0.23.0/30   backup path (distance 2)
          ether2 /            \ ether3
  PC1 -- CHR-R1 ------X------ CHR-R3 -- PC3
     ether4   ether3  10.0.13.0/30  ether2 (disabled)
              main path (distance 1, check-gateway=ping)
```

### Addressing

Same as [LAB-01](../LAB-01%20Static%20Routing%20and%20More%20Specific%20Routes/): R1 `10.0.12.1` / `10.0.13.1`, R2 `10.0.12.2` / `10.0.23.1`, R3 `10.0.13.2` / `10.0.23.2`, LANs `192.168.1-3.0/24`, management `192.168.56.101`–`.103`.

## 📚 Theory

### Why a route stays active on a dead path

A static route is active when its gateway is reachable through a connected route, and a connected route exists while its interface is **running**. If the far router dies, or a switch sits in between, the local port stays running. The route stays active and traffic is lost: a **black hole**.

### `check-gateway`

With `check-gateway`, RouterOS tests the gateway itself:

| Value | How it tests |
|---|---|
| `ping` | Sends an ICMP echo to the gateway |
| `arp` | Sends an ARP request to the gateway |
| `bfd` | Uses BFD (Bidirectional Forwarding Detection) sessions |

According to the RouterOS manual (IP Routing), the gateway is checked every 10 seconds and is considered unreachable after two timeouts. Expect failover in about 20 seconds. The timers are in `/routing settings` (`check-gateway-ping-interval`, `-timeout`, `-count`) on recent 7.x builds.

### The check applies to the gateway, not the whole route

If one route with `check-gateway` fails, every route that uses the same gateway is marked unreachable too. It is enough to set the option on one route per gateway, but setting it on each is clearer.

### Floating route

The backup route has the same prefix with a higher **distance** (here `2`). It stays inactive while the main route is active and takes over when the main route becomes inactive.

## 🚀 Rebuild and verify

> Steps and expected results are `traced`: written from the RouterOS 7 manual, not yet run.

**You need:** the LAB-01 setup with sections 1–2 applied (each router has routes to both other LANs).

1. Remove LAB-01 and LAB-02 extras on R1 and make sure R1 has only `LAN3-via-R3` to LAN 3 (section 1).
2. Apply section 2 (backup route, no check yet).
   ✅ `/ip route print where dst-address=192.168.3.0/24`: `LAN3-via-R3` is `As`, `LAN3-backup` has no `A`.
3. On PC1 start `ping 192.168.3.10 -t`. On R3 run `/interface disable ether2`.
   ✅ Pings stop and **do not** come back. R1 `ether3` still shows `R`; the main route is still `As`.
4. Enable R3 `ether2`. Apply section 3 (`check-gateway=ping`). Disable R3 `ether2` again and count the lost pings.
   ✅ About 10–20 s of loss, then replies return via R2 (`ttl=61`, three routers). The main route shows no `A`; the backup is `As`.
5. Enable R3 `ether2` again.
   ✅ Within about 10 s the main route is active again and the `ttl` goes back to `62`.

**Reset:** `/ip route remove [find comment=LAN3-backup]` and `/ip route set [find comment=LAN3-via-R3] check-gateway=none`.

## 🔧 Configuration

### 1. Start state (R1)

```routeros
/ip route remove [find comment~"LAB02|SUMMARY|backup"]
/ip address remove [find comment~"LAB02"]
/ip route set [find comment=LAN3-via-R3] gateway=10.0.13.2
/ip route print where dst-address=192.168.3.0/24
```

### 2. Backup route through R2 (R1)

```routeros
/ip route add dst-address=192.168.3.0/24 gateway=10.0.12.2 distance=2 comment=LAN3-backup
/ip route print detail where dst-address=192.168.3.0/24
```

### 3. Gateway check on the main route (R1)

```routeros
/ip route set [find comment=LAN3-via-R3] check-gateway=ping
/ip route print detail where dst-address=192.168.3.0/24

# Optional: see or tune the timers (recent 7.x builds)
/routing settings print
```

### 4. Fail and repair (R3)

```routeros
# CHR-R3
/interface disable ether2
# ...watch R1 and PC1...
/interface enable ether2
```

```routeros
# CHR-R1: watch the switch-over
/ip route print interval=1 where dst-address=192.168.3.0/24
/log print where topics~"route"
```

### Return traffic

R3 sends replies to LAN 1 through its own route `LAN1-via-R1` via `ether2`. With `ether2` disabled, R3 has no connected route to `10.0.13.0/30`, so that route becomes inactive. R3 needs its own backup:

```routeros
# CHR-R3
/ip route add dst-address=192.168.1.0/24 gateway=10.0.23.1 distance=2 comment=LAN1-backup
```

R3's own check is not needed here because the failure is on its local interface.

## 📊 Results

To be filled after the lab run.

| Test | Expected | Recorded |
|---|---|---|
| R3 `ether2` down, no check | Pings to PC3 fail until the link is back | pending |
| R3 `ether2` down, `check-gateway=ping` | Failover after about 20 s, `ttl=61` | pending |
| Pings lost during failover | About 10–20 | pending |
| Link back up | Main route active again | pending |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Backup never activates | No `check-gateway`, and R1 `ether3` still running | Section 3 |
| Failover works but PC3 still unreachable | R3 has no return route through R2 | Add `LAN1-backup` on R3 |
| Main route flaps up and down | Gateway drops some pings (busy CPU, firewall) | Check the R3 input chain allows ICMP; use `arp` instead |
| Backup active even with the link up | Main route disabled, or R3 blocks ICMP | `/ip route print detail`; `/ping 10.0.13.2` from R1 |

## ⚠️ Limitations

- The check only proves the next hop answers. It does not detect a failure further away; LAB-05 solves that with a recursive check.
- Failover time depends on the check timers; seconds of loss are expected.

## 💡 Lessons learned

To be written after the lab run.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **Gateway check** | The router testing that its next hop still answers. |
| **ICMP / ping** | Network test messages; ping sends an echo request and waits for a reply. |
| **ARP** | The protocol that finds a neighbour's hardware address from its IP address. |
| **BFD** | A fast protocol made only to detect broken links between routers. |
| **Black hole** | A path where traffic is sent but silently lost. |
| **Floating route** | A backup route with a higher distance. |
| **Failover** | Moving traffic to a backup path when the main one fails. |
| **Running (`R`)** | Interface flag meaning the link is up. |
| **TTL** | A hop counter; `ttl=61` means three routers on the path. |

## 🗂️ Files

| File | Content |
|---|---|
| `Topology.png` | GNS3 topology (after the run) |
| `LAB-03-R1.rsc`, `LAB-03-R3.rsc` | Router exports (after the run) |

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-02](../LAB-02%20ECMP%20and%20Gateway%20via%20Interface/) · Next: [LAB-04 — Policy Routing](../LAB-04%20Policy%20Routing/)
