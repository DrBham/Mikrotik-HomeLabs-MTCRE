# LAB-04 — Policy Routing

**One office router with two providers, sending each PC out through the provider chosen for it.**

**Status:** Planned · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.21.5, VPCS, WinBox · **Evidence:** traced (commands written from the RouterOS 7 manual, not run yet)
**Skills:** MTCRE Module 1: routing mark and route policy (RouterOS 7: routing tables, `/routing rule`, mangle `mark-routing`)

<!-- Add Topology.png from GNS3 after the lab run -->

## 📝 Plain summary

Normal routing looks only at where a packet is going. **Policy routing** also looks at who sent it, or what kind of traffic it is, and can pick a different exit. This lab gives an office router two internet providers. PC1 goes out through provider A, PC2 through provider B, first with a routing rule and then with a firewall mark.

| Part | What is done | Expected result |
|---|---|---|
| A | Build the dual-provider network with NAT on both uplinks | Both PCs reach the test server through provider A (main table) |
| B | Two extra routing tables, one per provider | Tables `to-ISP-A` and `to-ISP-B` each hold a default route |
| C | `/routing rule`: PC2 uses `to-ISP-B` | PC2 traceroute shows provider B; PC1 still provider A |
| D | Replace the rule with mangle `mark-routing` | Same result, chosen by the firewall instead |

## 🗺️ Topology

```text
                     SERVER 203.0.113.1 (loopback on NET)
                              CHR-NET
                    ether2 /          \ ether3
             172.16.11.0/30            172.16.12.0/30
                  ether3 /              \ ether3
              CHR-ISP-A                  CHR-ISP-B
                  ether2 \              / ether2
              172.16.1.0/30            172.16.2.0/30
                    ether2 \          / ether3
                          CHR-EDGE
                           ether4  192.168.10.0/24
                             |
                          Switch
                         /      \
                 PC1 .10          PC2 .20
```

LAB-05 reuses this network.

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
| CHR-NET | `loopback` (bridge) | `203.0.113.1/32`, `198.51.100.1/32`, `198.51.100.2/32` | Test server and check hosts (LAB-05) |
| PC1 / PC2 | Ethernet | `192.168.10.10/24`, `192.168.10.20/24` | Gateway `192.168.10.1` |

`203.0.113.0/24` and `198.51.100.0/24` are documentation ranges (RFC 5737); here they play "internet" addresses.

## 📚 Theory

### Destination routing and its limit

The main routing table answers one question: "where is this destination?". It cannot say "PC2 should use provider B". Policy routing adds that choice.

### Routing tables

RouterOS 7 can hold several routing tables. Each one is a full set of routes. A table must be created first in `/routing table`; the `fib` flag tells the router to install it into the forwarding engine so packets can use it. Routes go into a table with `routing-table=<name>`.

### Two ways to choose a table

| Method | Where | Matches on | Use when |
|---|---|---|---|
| `/routing rule` | Routing | Source and destination address, incoming interface, routing mark | Simple "this subnet uses that table" |
| Mangle `mark-routing` | Firewall | Any firewall matcher: ports, protocol, address lists, connection marks | Choice based on traffic type |

A rule with `action=lookup` falls back to the main table if the chosen table has no route; `lookup-only-in-table` does not fall back.

### RouterOS v6 versus v7

In v6, mangle set a **routing mark** and routes carried the same mark; tables existed implicitly. In v7 the table must exist in `/routing table add name=X fib`, the route property is `routing-table=`, and mangle's `new-routing-mark=` names that table.

### NAT and the return path

Each provider only knows its own link. EDGE masquerades traffic leaving each uplink with that uplink's address, so replies come back through the same provider. Without NAT, provider B would see PC2's private address and could not answer.

## 🚀 Rebuild and verify

> Steps and expected results are `traced`: written from the RouterOS 7 manual, not yet run.

**You need:** four CHR VMs named `CHR-EDGE`, `CHR-ISP-A`, `CHR-ISP-B` and `CHR-NET`, built as in [LAB-00](../LAB-00%20GNS3%20and%20VirtualBox%20Setup/), and WinBox. The ready-made GNS3 canvas, shared with LAB-05, is [`GNS3/LAB-04-05-MTCRE/LAB-04-05-MTCRE.gns3`](../GNS3/LAB-04-05-MTCRE/LAB-04-05-MTCRE.gns3).

1. Cable as shown and apply section 1 on all routers.
   ✅ EDGE `/ping 203.0.113.1` gets replies (main table, via ISP-A).
2. From PC1 and PC2 run `trace 203.0.113.1`.
   ✅ Both show hop 2 `172.16.1.1` (ISP-A).
3. Apply section 2 on EDGE.
   ✅ `/ip route print where routing-table=to-ISP-B` shows one active default route.
4. Apply section 3 (routing rule). Trace again from both PCs.
   ✅ PC1 hop 2 `172.16.1.1`, PC2 hop 2 `172.16.2.1`. On NET, `/tool torch ether3` shows `172.16.2.2` as source.
5. Disable the rule and apply section 4 (mangle). Trace again.
   ✅ Same split; `/ip firewall mangle print stats` counts PC2's packets.

**Reset:** remove the rule and mangle entry by comment, then `/routing table remove [find name~"to-ISP"]` after deleting their routes.

## 🔧 Configuration

### 1. Base network

```routeros
# CHR-NET
/system identity set name=CHR-NET
/interface bridge add name=loopback
/ip address add address=192.168.56.104/24 interface=ether1
/ip address add address=172.16.11.1/30 interface=ether2
/ip address add address=172.16.12.1/30 interface=ether3
/ip address add address=203.0.113.1/32 interface=loopback comment=SERVER
/ip address add address=198.51.100.1/32 interface=loopback comment=CHECK-A
/ip address add address=198.51.100.2/32 interface=loopback comment=CHECK-B
/ip route add dst-address=172.16.1.0/30 gateway=172.16.11.2
/ip route add dst-address=172.16.2.0/30 gateway=172.16.12.2

# CHR-ISP-A
/system identity set name=CHR-ISP-A
/ip address add address=192.168.56.102/24 interface=ether1
/ip address add address=172.16.1.1/30 interface=ether2
/ip address add address=172.16.11.2/30 interface=ether3
/ip route add dst-address=0.0.0.0/0 gateway=172.16.11.1

# CHR-ISP-B
/system identity set name=CHR-ISP-B
/ip address add address=192.168.56.103/24 interface=ether1
/ip address add address=172.16.2.1/30 interface=ether2
/ip address add address=172.16.12.2/30 interface=ether3
/ip route add dst-address=0.0.0.0/0 gateway=172.16.12.1

# CHR-EDGE
/system identity set name=CHR-EDGE
/ip address add address=192.168.56.101/24 interface=ether1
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
/ip route add dst-address=0.0.0.0/0 gateway=172.16.1.1@main routing-table=to-ISP-A comment=PBR-ISP-A
/ip route add dst-address=0.0.0.0/0 gateway=172.16.2.1@main routing-table=to-ISP-B comment=PBR-ISP-B
/ip route print where routing-table~"to-ISP"
```

The connected routes to `172.16.1.0/30` and `172.16.2.0/30` live only in the main table. `@main` tells the router to resolve the gateway there, as in the manual's Policy Routing example, so each new table needs only its default route.

### 3. Method 1: routing rule (EDGE)

```routeros
/routing rule add src-address=192.168.10.20/32 action=lookup-only-in-table table=to-ISP-B comment=PC2-via-ISP-B
/routing rule add src-address=192.168.10.10/32 action=lookup-only-in-table table=to-ISP-A comment=PC1-via-ISP-A
/routing rule print
```

```text
PC1> trace 203.0.113.1
PC2> trace 203.0.113.1
```

> [!WARNING]
> A rule on the source subnet also catches traffic from the PCs to the router's own LAN address and to other local networks, and sends it to the provider table. Keep rules to single hosts here, or add `dst-address` exceptions with `action=lookup table=main` above them.

### 4. Method 2: mangle routing mark (EDGE)

```routeros
/routing rule disable [find comment~"via-ISP"]

/ip firewall mangle add chain=prerouting in-interface=ether4 src-address=192.168.10.20 \
    dst-address-type=!local action=mark-routing new-routing-mark=to-ISP-B passthrough=no \
    comment=PC2-mark-ISP-B
/ip firewall mangle print stats
```

`dst-address-type=!local` keeps traffic to the router itself in the main table. PC1 has no mark, so it uses the main table, which also points to ISP-A.

Extra: send only web traffic from the whole LAN through ISP-B:

```routeros
/ip firewall mangle add chain=prerouting in-interface=ether4 protocol=tcp dst-port=80,443 \
    dst-address-type=!local action=mark-routing new-routing-mark=to-ISP-B passthrough=no \
    comment=WEB-via-ISP-B disabled=yes
```

VPCS cannot open web connections, so this rule is shown for completeness and left disabled.

## 📊 Results

To be filled after the lab run.

| Test | Expected | Recorded |
|---|---|---|
| PC1 trace, no policy | Hop 2 `172.16.1.1` | pending |
| PC2 trace, no policy | Hop 2 `172.16.1.1` | pending |
| PC2 trace, routing rule | Hop 2 `172.16.2.1` | pending |
| PC2 trace, mangle mark | Hop 2 `172.16.2.1`, mangle counter rises | pending |
| NET torch on `ether3` during PC2 ping | Source `172.16.2.2` | pending |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| `input does not match any value of routing-table` | Table not created first | `/routing table add name=to-ISP-B fib` |
| Marked traffic still goes to ISP-A | Table created without `fib`, or rule disabled | `/routing table print`; `/routing rule print` |
| Route in `to-ISP-B` is not active | Gateway cannot be resolved inside that table | Write the gateway as `172.16.2.1@main` |
| PC2 loses its gateway after the rule | Rule catches traffic to `192.168.10.1` | Use a `/32` source or add a `lookup table=main` rule for local destinations |
| Replies never return via ISP-B | No masquerade on `ether3` | `/ip firewall nat print stats` |
| Mangle counter rises, path unchanged | FastTrack bypasses mangle (if enabled from a default config) | Disable FastTrack for the lab |

## ⚠️ Limitations

- The "internet" is one CHR with loopback addresses; there is no real upstream.
- Only source-based policy is tested with VPCS; port-based policy is shown but not exercised.

## 💡 Lessons learned

To be written after the lab run.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **Policy routing (PBR)** | Choosing a route by more than the destination, for example by sender. |
| **Routing table** | A set of routes; RouterOS 7 can have several. |
| **FIB** | Forwarding Information Base: the routes the router really uses to forward packets. |
| **Routing rule** | An entry that sends matching traffic to a chosen table. |
| **Mangle** | The firewall part that marks or changes packets instead of allowing or dropping them. |
| **Routing mark** | A label from mangle that names the table to use. |
| **Masquerade (NAT)** | Replacing the sender address with the router's own outgoing address. |
| **Dual-WAN** | A router with two internet uplinks. |
| **Loopback** | An interface with no cable, used to hold addresses that are always up. |
| **FastTrack** | A shortcut that skips most firewall processing for established traffic. |

## 🗂️ Files

| File | Content |
|---|---|
| `Topology.png` | GNS3 topology (after the run) |
| `LAB-04-EDGE.rsc`, `LAB-04-ISP-A.rsc`, `LAB-04-ISP-B.rsc`, `LAB-04-NET.rsc` | Router exports (after the run) |

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-03](../LAB-03%20Gateway%20Check%20and%20Failover/) · Next: [LAB-05 — Recursive Next-Hop and Scope](../LAB-05%20Recursive%20Next-Hop%20and%20Scope/)
