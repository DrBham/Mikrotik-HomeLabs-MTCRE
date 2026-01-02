# LAB-02 — ECMP and Gateway via Interface

**Two equal paths used at the same time, and a route pinned to one exact interface when the next hop sits behind two.**

**Status:** Planned · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.21.5, VPCS, WinBox · **Evidence:** traced (commands written from the RouterOS 7 manual, not run yet)
**Skills:** MTCRE Module 1: ECMP (Equal-Cost Multi-Path), multipath hashing, `gateway=IP%interface`

<!-- Add Topology.png from GNS3 after the lab run -->

## 📝 Plain summary

When a router has two equally good roads to the same place, it can use both at once and spread the traffic. This lab gives R1 two equal routes to LAN 3, one direct and one through R2, and watches traffic split between them. It then adds a second cable between R1 and R3 so the same neighbour address is reachable on two ports, and shows how to tell R1 which port to use.

| Part | What is done | Expected result |
|---|---|---|
| A | Two routes to LAN 3 with the same distance | Both have flag `A` and `+` (ECMP) |
| B | Ping several LAN 3 addresses from PC1 | Torch shows traffic on both `ether2` and `ether3` of R1 |
| C | One route with two gateways | Same result as part A, written as one line |
| D | Second R1–R3 cable; route with `gateway=10.0.13.2%ether3` | Traffic leaves on the chosen port even though a more specific connected route points to the other one |

## 🗺️ Topology

LAB-01 triangle plus one extra cable, R1 `ether5` ↔ R3 `ether5`, used only in part D.

```text
                    CHR-R2
            ether2 /      \ ether3
      10.0.12.0/30          10.0.23.0/30
          ether2 /            \ ether3
  PC1 -- CHR-R1 ======================== CHR-R3 -- PC3 (+ .2-.5 on R3)
     ether4   ether3  10.0.13.0/30   ether2   ether4
              ether5  /32 pair        ether5
```

### Addressing

Same as [LAB-01](../LAB-01%20Static%20Routing%20and%20More%20Specific%20Routes/) (management `192.168.56.101`–`.103`, links `10.0.12.0/30`, `10.0.13.0/30`, `10.0.23.0/30`, LANs `192.168.1-3.0/24`), plus:

| Device | Interface | Address | Purpose |
|---|---|---|---|
| CHR-R3 | `ether4` | `192.168.3.2/24` … `192.168.3.5/24` | Extra test targets for the ECMP hash |
| CHR-R1 | `ether5` | `10.0.13.1/32 network=10.0.13.2` | Second R1–R3 link (part D) |
| CHR-R3 | `ether5` | `10.0.13.2/32 network=10.0.13.1` | Second R1–R3 link (part D) |

## 📚 Theory

### ECMP

**ECMP** (Equal-Cost Multi-Path) happens when two or more routes have the same prefix and the same distance. RouterOS 7 keeps all of them active and marks them with the flag `+`. The router then picks one path per traffic flow using a **hash**: a calculation over packet fields. The same flow always takes the same path, so packets of one connection do not arrive out of order.

### Hash policy

`/ip settings ipv4-multipath-hash-policy` chooses the fields:

| Value | Fields used | Effect |
|---|---|---|
| `l3` (default) | Source and destination IP | One PC talking to one server always uses one path |
| `l3-inner` | Like `l3`, but inside tunnels | For GRE/IPIP traffic |
| `l4` | IP plus ports and protocol | Different connections between the same two hosts can split |

This is why a single `ping` from PC1 to PC3 never shows load sharing. The lab uses several destination addresses to see the split.

### RouterOS v6 versus v7

In v6, ECMP was one route with several gateways and the router rotated per connection through a route cache. v7 has no route cache: it hashes each packet with the policy above, and separate routes with equal distance form ECMP automatically.

### Gateway via a specific interface

A route normally gives only the next-hop IP, and the router finds the outgoing interface from its connected routes. Writing `gateway=10.0.13.2%ether3` tells the router to send to that IP **out of `ether3`** without looking it up. This is needed when:

- the same next-hop IP is reachable on two interfaces (part D),
- the next hop is an IPv6 link-local address, which exists on every interface,
- point-to-point links share one address (see LAB-06).

In part D, R3's address `10.0.13.2` is reachable through the `/30` on `ether3` and through the `/32` on `ether5`. The `/32` is more specific, so a plain `gateway=10.0.13.2` leaves on `ether5`. Adding `%ether3` overrides that.

## 🚀 Rebuild and verify

> Steps and expected results are `traced`: written from the RouterOS 7 manual, not yet run.

**You need:** the finished LAB-01 setup (sections 1–2), one more GNS3 cable R1 `ether5` ↔ R3 `ether5` for part D.

1. On R1, remove the LAB-01 extras: the summary and backup routes (section 1).
   ✅ `/ip route print` on R1 shows only connected routes and the two LAN routes.
2. Apply section 2 on R1 and section 3 on R3.
   ✅ `/ip route print where dst-address=192.168.3.0/24` shows two routes with flags `As+`.
3. Open **Tools → Torch** on R1 `ether2` and a second Torch on `ether3`. From PC1 ping `192.168.3.1` to `192.168.3.5`.
   ✅ Some destinations appear on `ether2`, others on `ether3`. Which goes where depends on the hash.
4. Apply section 4 (single route, two gateways).
   ✅ Same flags and same split.
5. Cable `ether5` and apply section 5.
   ✅ With `gateway=10.0.13.2` the traffic shows on `ether5`; with `gateway=10.0.13.2%ether3` it shows on `ether3`.

**Reset:** remove the routes and addresses added here (`/ip route remove [find comment~"LAB02"]`, `/ip address remove [find comment~"LAB02"]`), or restore the LAB-01 backup.

## 🔧 Configuration

### 1. Clean up LAB-01 extras (R1)

```routeros
/ip route remove [find comment=SUMMARY-via-R2]
/ip route remove [find comment=LAN3-backup-via-R2]
/ip route print
```

### 2. Two equal routes to LAN 3 (R1)

The LAB-01 route via R3 stays. A second route via R2 gets the same distance.

```routeros
# CHR-R1
/ip route add dst-address=192.168.3.0/24 gateway=10.0.12.2 comment=LAB02-LAN3-via-R2
/ip route print where dst-address=192.168.3.0/24
/ip route print detail where dst-address=192.168.3.0/24
```

R2 already has a route to LAN 3 via R3 (LAB-01), and R3 returns traffic to LAN 1 directly.

### 3. Extra test addresses on R3

```routeros
# CHR-R3
:for i from=2 to=5 do={ /ip address add address=("192.168.3." . $i . "/24") interface=ether4 comment=LAB02-test }
/ip address print where comment=LAB02-test
```

```text
PC1> ping 192.168.3.1 -c 3
PC1> ping 192.168.3.2 -c 3
PC1> ping 192.168.3.3 -c 3
PC1> ping 192.168.3.4 -c 3
PC1> ping 192.168.3.5 -c 3
```

```routeros
# CHR-R1: watch each path
/tool torch interface=ether2 ip-protocol=icmp
/tool torch interface=ether3 ip-protocol=icmp
# Optional: hash on ports too
/ip settings set ipv4-multipath-hash-policy=l4
```

### 4. Same ECMP as one route with two gateways (R1)

```routeros
/ip route remove [find comment=LAB02-LAN3-via-R2]
/ip route set [find comment=LAN3-via-R3] gateway=10.0.13.2,10.0.12.2
/ip route print detail where dst-address=192.168.3.0/24
```

### 5. Second link and gateway via interface (R1 and R3)

```routeros
# CHR-R1
/ip address add address=10.0.13.1/32 network=10.0.13.2 interface=ether5 comment=LAB02-link2
# CHR-R3
/ip address add address=10.0.13.2/32 network=10.0.13.1 interface=ether5 comment=LAB02-link2

# CHR-R1: put the LAN 3 route back to one gateway, plain IP
/ip route set [find comment=LAN3-via-R3] gateway=10.0.13.2
/ip route print detail where dst-address=192.168.3.0/24
# immediate-gw shows which interface is used (expected: ether5, through the /32)

# Force the old link
/ip route set [find comment=LAN3-via-R3] gateway=10.0.13.2%ether3
/ip route print detail where dst-address=192.168.3.0/24
```

> [!NOTE]
> The manual shows the `IP%interface` form in route output (`immediate-gw`) and in OSPF static neighbors. Its use as route input is `traced` from common RouterOS practice; confirm on the router that the `set` command is accepted.

## 📊 Results

To be filled after the lab run.

| Test | Expected | Recorded |
|---|---|---|
| Two routes to LAN 3, equal distance | Both `As+` | pending |
| PC1 pings `.1`–`.5` | Traffic on both `ether2` and `ether3` | pending |
| `gateway=10.0.13.2` with the `/32` link | `immediate-gw` on `ether5` | pending |
| `gateway=10.0.13.2%ether3` | `immediate-gw` on `ether3` | pending |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Only one route has `A` | Distances differ | `/ip route print detail`, set both to `distance=1` |
| All pings use one path | One source and one destination always hash the same way | Ping more destinations or set `ipv4-multipath-hash-policy=l4` |
| Replies come back on a different link | Return path chosen by R3, not R1 | Expected; R3 has its own routes |
| `%ether3` rejected | Syntax not accepted in this build | Use `/ip route print detail` to check `immediate-gw`; record the error in this README |

## ⚠️ Limitations

- Load sharing is checked with Torch counters, not with real throughput; the CHR free licence caps each interface at about 1 Mbps.
- The second R1–R3 link exists only to create a duplicate next hop; it is not a design to copy.

## 💡 Lessons learned

To be written after the lab run.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **ECMP** | Using several equal routes to one destination at the same time. |
| **Hash** | A calculation over packet fields that picks one path per flow. |
| **Flow** | All packets between the same source and destination (and ports, with `l4`). |
| **Torch** | RouterOS tool that shows live traffic on an interface. |
| **Next hop / gateway** | The neighbour router a packet is handed to. |
| **`immediate-gw`** | The next hop and interface the router really uses for a route. |
| **`/32`** | A prefix that covers exactly one address. |
| **Distance** | Preference number for routes with the same prefix; lower wins. |
| **Link-local address** | An IPv6 address valid only on one link; every interface has one. |

## 🗂️ Files

| File | Content |
|---|---|
| `Topology.png` | GNS3 topology (after the run) |
| `LAB-02-R1.rsc`, `LAB-02-R3.rsc` | Router exports (after the run) |

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-01](../LAB-01%20Static%20Routing%20and%20More%20Specific%20Routes/) · Next: [LAB-03 — Gateway Check and Failover](../LAB-03%20Gateway%20Check%20and%20Failover/)
