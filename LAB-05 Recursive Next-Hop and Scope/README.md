# LAB-05 — Recursive Next-Hop and Scope

**Dual-provider failover that notices when a provider's own upstream dies, not just its cable.**

**Status:** Planned · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.21.5, VPCS, WinBox · **Evidence:** traced (commands written from the RouterOS 7 manual, not run yet)
**Skills:** MTCRE Module 1: recursive next-hop lookup, `scope` and `target-scope`, `check-gateway` on a recursive gateway

<!-- Add Topology.png from GNS3 after the lab run -->

## 📝 Plain summary

In LAB-03 the router checked its direct neighbour. But a provider's router can answer pings while its own link to the internet is broken. This lab makes the office router check a host **beyond** each provider. The default route points at that far host, the router works out the real next hop by itself (a **recursive** lookup), and when the far host stops answering, traffic moves to the other provider.

| Part | What is done | Expected result |
|---|---|---|
| A | Plain failover from LAB-03 style (`check-gateway` on the ISP-A address) | Break ISP-A's upstream: ISP-A still answers, so no failover; office loses the server |
| B | Host routes to two check hosts, pinned to one provider each with `scope=10` | `198.51.100.1` always via ISP-A, `198.51.100.2` always via ISP-B |
| C | Default routes with recursive gateways, `target-scope=11`, `check-gateway=ping` | Default via ISP-A active, via ISP-B standby |
| D | Break ISP-A's upstream again | After about 20 s, default via ISP-B becomes active; PC1 reaches the server again |

## 🗺️ Topology

Same network as [LAB-04](../LAB-04%20Policy%20Routing/). The failure is made **behind** ISP-A: NET `ether2` is disabled.

```text
          SERVER 203.0.113.1, CHECK-A 198.51.100.1, CHECK-B 198.51.100.2
                              CHR-NET
                    ether2 X          \ ether3
                       (disabled)      \
              CHR-ISP-A                  CHR-ISP-B
                  ether2 \              / ether2
                          CHR-EDGE
                             |
                          PC1, PC2
```

### Addressing

As in LAB-04: EDGE `172.16.1.2` (to ISP-A `172.16.1.1`) and `172.16.2.2` (to ISP-B `172.16.2.1`), NET loopback `203.0.113.1/32` (server), `198.51.100.1/32` (check host A), `198.51.100.2/32` (check host B), LAN `192.168.10.0/24`.

## 📚 Theory

### Recursive next hop

A route's gateway does not have to be a neighbour. If the gateway is `198.51.100.1`, the router looks that address up in its routing table, finds the host route `198.51.100.1/32 via 172.16.1.1`, and sends the packet to `172.16.1.1`. This second lookup is the **recursive** lookup. `/ip route print detail` shows the result as `immediate-gw`.

### Scope and target-scope

RouterOS limits which routes may be used to resolve a gateway:

- Every route has a **scope**.
- Every route with a gateway has a **target-scope**: the highest scope a route may have to be used for resolving that gateway.

A gateway is resolved only through routes whose `scope` is less than or equal to the route's `target-scope`.

| Route type | Default scope | Default target-scope |
|---|---|---|
| Connected | 10 | (none) |
| Static | 30 | 10 |

With the defaults, a static route's gateway can only be resolved through connected routes (scope 10): next hops must be neighbours. To allow a recursive lookup through a static host route, either raise the default route's `target-scope` above the host route's scope, or lower the host route's scope. This lab does both: host routes get `scope=10`, default routes get `target-scope=11`.

These values come from the examples in the RouterOS manual (IP Routing page); check them on the router with `/ip route print detail`.

### Why the check now sees further

`check-gateway=ping` pings the route's gateway, which is now the far check host. The ping travels through ISP-A because the host route pins it there. If anything between EDGE and NET fails, the ping fails, the default route via that check host becomes inactive, and the next default route takes over.

### Why each check host must be pinned

If `198.51.100.1` could also be reached through ISP-B, the check would succeed through the backup path and failover would never happen. The `/32` host routes have no backup, by design.

## 🚀 Rebuild and verify

> Steps and expected results are `traced`: written from the RouterOS 7 manual, not yet run.

**You need:** the LAB-04 network after section 1 (base network), on the same GNS3 canvas [`GNS3/LAB-04-05-MTCRE/LAB-04-05-MTCRE.gns3`](../GNS3/LAB-04-05-MTCRE/LAB-04-05-MTCRE.gns3). Disable or remove the LAB-04 rules and mangle entries.

1. Apply section 1 (plain check on the neighbour) on EDGE. From PC1 run `ping 203.0.113.1 -t`. On NET: `/interface disable ether2`.
   ✅ Pings stop and do not return: ISP-A still answers EDGE's check.
2. Enable NET `ether2`. Apply section 2 and 3 on EDGE.
   ✅ `/ip route print detail where dst-address=0.0.0.0/0`: route via `198.51.100.1` active with `immediate-gw=172.16.1.1%ether2`; route via `198.51.100.2` inactive (distance 2).
3. Disable NET `ether2` again and keep the ping running.
   ✅ About 20 s of loss, then replies. The default via `198.51.100.1` loses `A`; the one via `198.51.100.2` becomes `A`. PC1 trace shows `172.16.2.1`.
4. Enable NET `ether2`.
   ✅ Default via `198.51.100.1` comes back; trace shows `172.16.1.1`.

**Reset:** `/ip route remove [find comment~"LAB05"]` and restore the LAB-04 default route.

## 🔧 Configuration

### 1. Part A: check on the neighbour only (EDGE)

```routeros
/routing rule disable [find]
/ip firewall mangle disable [find]
/ip route set [find comment=MAIN-default-ISP-A] check-gateway=ping
/ip route add dst-address=0.0.0.0/0 gateway=172.16.2.1 distance=2 comment=LAB05-plain-backup-ISP-B
```

After the test, remove both to start part B clean:

```routeros
/ip route remove [find comment=MAIN-default-ISP-A]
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

### 4. Fail behind ISP-A (NET)

```routeros
# CHR-NET
/interface disable ether2
# ...watch EDGE and PC1...
/interface enable ether2
```

```routeros
# CHR-EDGE
/ip route print interval=1 where dst-address=0.0.0.0/0
```

### Common mistake to try

Give the host route the static default scope and look at the default route:

```routeros
/ip route set [find comment=LAB05-CHECK-A-via-ISP-A] scope=30
/ip route print detail where dst-address=0.0.0.0/0
/ip route set [find comment=LAB05-CHECK-A-via-ISP-A] scope=10
```

Expected: with `scope=30` the host route may not resolve a gateway for a route with `target-scope=11`, so the default via `198.51.100.1` becomes unreachable and the backup takes over. Back at `scope=10` it returns.

## 📊 Results

To be filled after the lab run.

| Test | Expected | Recorded |
|---|---|---|
| Part A: NET `ether2` down, check on `172.16.1.1` | No failover, server unreachable | pending |
| Part C: `immediate-gw` of main default | `172.16.1.1%ether2` | pending |
| Part D: NET `ether2` down | Failover to ISP-B after about 20 s | pending |
| Host route at `scope=30` | Recursive default route unreachable | pending |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Recursive default route never active | Host route scope higher than the default's target-scope | `scope=10` on host routes, `target-scope=11` on defaults |
| No failover when ISP-A upstream fails | Check host reachable via the other provider too | Keep only the pinned `/32`; no other route may cover it |
| Both default routes inactive | Check hosts unreachable: NET missing return routes | NET needs routes to `172.16.1.0/30` and `172.16.2.0/30` |
| Failover, but replies lost | No masquerade on the backup uplink | `/ip firewall nat print stats` |

## ⚠️ Limitations

- One CHR plays the whole internet, so "upstream failure" is a disabled interface.
- If a check host itself goes down, that provider is treated as down. Real setups use public resolvers (for example two different DNS providers) as check hosts.

## 💡 Lessons learned

To be written after the lab run.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **Recursive lookup** | Looking up the gateway address itself in the routing table to find the real next hop. |
| **Scope** | A number on each route; lower scopes may be used to resolve more gateways. |
| **Target-scope** | The highest scope a route may use to resolve its own gateway. |
| **Host route (`/32`)** | A route to exactly one address. |
| **Check host** | A far address pinged to prove a whole path works. |
| **`immediate-gw`** | The neighbour and interface the router really uses for a route. |
| **Upstream** | The provider's own connection towards the rest of the internet. |
| **Failover** | Moving traffic to a backup path when the main one fails. |

## 🗂️ Files

| File | Content |
|---|---|
| `Topology.png` | GNS3 topology (after the run) |
| `LAB-05-EDGE.rsc` | EDGE export (after the run) |

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-04](../LAB-04%20Policy%20Routing/) · Next: [LAB-06 — Point-to-Point Addressing](../LAB-06%20Point-to-Point%20Addressing/)
