# LAB-06 — Point-to-Point Addressing

**Router links numbered with single `/32` addresses instead of whole subnets, saving addresses without losing reachability.**

**Status:** Completed · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.23.8, VPCS, WinBox 4 · **Evidence:** recorded (2026-12-20): every part below was run and captured
**Skills:** MTCRE Module 2: point-to-point address configuration (`/32` with `network=`), address reuse across links, static routes over point-to-point links

## 📝 Plain summary

A cable between two routers only ever has two devices on it, yet a normal `/30` subnet spends four addresses on it. RouterOS can number such a link with one address per side and a note saying "the other end is this address". This lab numbers a chain of three routers that way, reuses one address on two links, and checks that all three offices still reach each other.

| Part | What is done | Recorded result |
|---|---|---|
| A | R1–R2 link with `/32` addresses and `network=` set to the peer | Connected `/32` route to the peer on both sides; ping 6 of 6 |
| B | R2 uses the **same** address on its link to R3 | Accepted; two connected `/32` routes on R2, both peers answer |
| C | Static routes between the LANs over these links | PC1 reaches PC2 (`ttl=62`) and PC3 (`ttl=61`); PC3 reaches PC2 |
| D | Compare address use with `/30` | 3 addresses for the two links, versus 8 with `/30` |
| Extra | `/31` subnet on a spare cable | Works: connected `/31` route, ping 6 of 6 |

## 🗺️ Topology

![LAB-06 GNS3 topology: CHR-R1, CHR-R2 and CHR-R3 in a chain, one PC behind each router, and a spare cable between CHR-R1 ether5 and CHR-R2 ether5](<Topology.png>)

The spare `ether5` cable between CHR-R1 and CHR-R2 is used only in the extra `/31` test.

### Addressing

| Device | Interface | Address | `network=` | Purpose |
|---|---|---|---|---|
| CHR-R1 | `ether1` | `192.168.56.101/24` | | Management |
| CHR-R1 | `ether2` | `10.255.0.1/32` | `10.255.0.2` | to R2 |
| CHR-R1 | `ether4` | `192.168.1.1/24` | | LAN 1 |
| CHR-R1 | `ether5` | `10.255.1.0/31` | | `/31` test to R2 |
| CHR-R2 | `ether1` | `192.168.56.102/24` | | Management |
| CHR-R2 | `ether2` | `10.255.0.2/32` | `10.255.0.1` | to R1 |
| CHR-R2 | `ether3` | `10.255.0.2/32` | `10.255.0.3` | to R3 (same address reused) |
| CHR-R2 | `ether4` | `192.168.2.1/24` | | LAN 2 |
| CHR-R2 | `ether5` | `10.255.1.1/31` | | `/31` test to R1 |
| CHR-R3 | `ether1` | `192.168.56.103/24` | | Management |
| CHR-R3 | `ether2` | `10.255.0.3/32` | `10.255.0.2` | to R2 |
| CHR-R3 | `ether4` | `192.168.3.1/24` | | LAN 3 |
| PC1 / PC2 / PC3 | Ethernet | `192.168.1.10/24`, `192.168.2.10/24`, `192.168.3.10/24` | | Gateway `.1` of each LAN |

## 📚 Theory

### What `network=` does

A normal address such as `10.0.12.1/30` tells the router "the network `10.0.12.0/30` is on this interface" and creates a connected route to it. A `/32` address covers only itself. Setting `network=` to the peer's address makes RouterOS create a connected route to exactly that one peer address. The manual shows this form under point-to-point addressing ([manual: networking fundamentals](https://manual.mikrotik.com/docs/getting-started/networking-fundamentals.md)).

Each side names the other: R1 has address `.1` and network `.2`, R2 has address `.2` and network `.1`.

### Why it works on Ethernet

The connected route says "`10.255.0.2` is directly on `ether2`". To send a packet, R1 asks with ARP "who has `10.255.0.2`?" on `ether2`, and R2 answers. The two addresses do not need to share a subnet.

### Address reuse

Each `/32` route points to one peer on one interface, so R2 can use the same address `10.255.0.2` on several links. What tells the links apart is the peer address: `10.255.0.1` on `ether2`, `10.255.0.3` on `ether3`. PPP servers number many tunnels with one local address in the same way (seen again in LAB-08 and LAB-09).

### Address cost

| Method | Addresses per link | This lab (2 links) | 50 links from one hub |
|---|---|---|---|
| `/30` subnet | 4 (network, 2 hosts, broadcast) | 8 | 200 |
| `/31` subnet | 2 | 4 | 100 |
| `/32` with `network=`, hub address shared | 1 per peer + 1 shared | 3 | 51 |

### `/31` as the alternative

A `/31` holds exactly two addresses and has no network or broadcast address, so both can be used by hosts (RFC 3021). Both routers share one subnet and no `network=` value has to be typed, but every link needs its own pair of addresses.

### Limits

- Exactly two devices per link. A switch with a third router on it needs a real subnet.
- Some features expect a subnet on the interface (for example a DHCP server); use normal addressing there.
- In OSPF (LAB-12 onward) such links should use interface type `ptp`.

### Flags and symbols in the screenshots

| Text | Where | Meaning |
|---|---|---|
| `DAC` | Routes | Dynamic, active, connected: made by the router from its own address |
| `AS` | Routes | Active, static: typed by hand and in use |
| `XS` | Routes | Disabled static route, kept from an earlier lab |
| `X` | Addresses | Disabled address, kept from an earlier lab |
| `DC` | ARP | Dynamic, complete: learned by itself, hardware address known |
| `reachable` / `stale` | ARP | Confirmed a moment ago / known, but not confirmed recently. A stale entry is checked again at the next use |
| `10.255.0.2` without a prefix | Addresses, exports | RouterOS leaves out `/32` |
| Immediate Gateway `unknown` | Route dialog | The dialog does not show the resolved next hop, even when the route is active |
| `ttl=62`, `ttl=61` | PC ping | Two or three routers on the way back; the PC starts at 64 and each router takes 1 |
| `*` before the last trace address | Trace | The destination answered with an ICMP message, here port unreachable (`type:3, code:3`). Normal at the end of a VPCS trace |

## 🚀 Rebuild and verify

> Run on 2026-12-20 and captured in the screenshots shown (`recorded`). The steps use WinBox; the same settings as commands are in [Configuration](#-configuration).

**You need:** the CHR-R1, CHR-R2 and CHR-R3 VMs from [LAB-00](../LAB-00%20GNS3%20and%20VirtualBox%20Setup/), and WinBox. The ready-made GNS3 canvas is [`GNS3/LAB-06-MTCRE/LAB-06-MTCRE.gns3`](../GNS3/LAB-06-MTCRE/LAB-06-MTCRE.gns3). Each router needs its management address on `ether1` and its LAN address on `ether4` from the table above.

### Before you start

1. **Turn off the old links.** Only needed when the routers come from LAB-01 to LAB-03. IP → Addresses: select the `to-R1`, `to-R2` and `to-R3` entries, click **Disable**. IP → Routes: disable every static route. The cables are different now: R3 `ether2` goes to R2, not to R1.

   ✅ Only management (`ether1`) and LAN (`ether4`) are active.

   | Router | Addresses | Routes |
   |---|---|---|
   | CHR-R1 | ![CHR-R1 addresses: only LAN1 and MGMT active, old links disabled](<R1 - Baseline Addresses.png>) | ![CHR-R1 routes: only the two connected networks active](<R1 - Baseline Routes.png>) |
   | CHR-R2 | ![CHR-R2 addresses: only LAN2 and MGMT active, old links disabled](<R2 - Baseline Addresses.png>) | ![CHR-R2 routes: only the two connected networks active](<R2 - Baseline Routes.png>) |
   | CHR-R3 | ![CHR-R3 addresses: only LAN3 and MGMT active, old links disabled](<R3 - Baseline Addresses.png>) | ![CHR-R3 routes: only the two connected networks active](<R3 - Baseline Routes.png>) |

2. **Save a restore point** on each router, in New Terminal. The backup file is what the reset loads; the export is the readable copy.

   ```routeros
   /system backup save name=before-LAB-06-CHR-R1
   /export file=before-LAB-06-CHR-R1
   ```

   | CHR-R1 | CHR-R2 | CHR-R3 |
   |---|---|---|
   | ![CHR-R1 export before LAB-06](<R1 - Baseline Export.png>) | ![CHR-R2 export before LAB-06](<R2 - Baseline Export.png>) | ![CHR-R3 export before LAB-06](<R3 - Baseline Export.png>) |

### Part A: link R1–R2 with `/32` addresses

1. **Add one address per side.** IP → Addresses → **New**. Click **+** next to Network to type the peer's address.

   | Field | CHR-R1 | CHR-R2 |
   |---|---|---|
   | Address | `10.255.0.1/32` | `10.255.0.2/32` |
   | Network | `10.255.0.2` | `10.255.0.1` |
   | Interface | `ether2` | `ether2` |
   | Comment | `p2p-R2` | `p2p-R1` |

   | CHR-R1 | CHR-R2 |
   |---|---|
   | ![R1 address 10.255.0.1, network 10.255.0.2, ether2](<R1 - Link Address to R2.png>) | ![R2 address 10.255.0.2, network 10.255.0.1, ether2](<R2 - Link Address to R1.png>) |

2. **Check the routes.** IP → Routes on both routers.

   ✅ R1 has `DAC 10.255.0.2/32` on `ether2`, R2 has `DAC 10.255.0.1/32` on `ether2`: each router has a route to exactly one address, the peer.

   | CHR-R1 | CHR-R2 |
   |---|---|
   | ![R1 routes: connected 10.255.0.2/32 on ether2](<R1 - Part A Routes.png>) | ![R2 routes: connected 10.255.0.1/32 on ether2](<R2 - Part A Routes.png>) |

3. **Ping the peer.** On R1, Tools → Ping to `10.255.0.2`.

   ✅ 6 of 6 replies, 0% loss.

   ![R1 ping to 10.255.0.2: 6 of 6 packets received](<R1 - Ping R2.png>)

### Part B: the same R2 address on the link to R3

1. **Add the second link.** IP → Addresses → **New**.

   | Field | CHR-R2 | CHR-R3 |
   |---|---|---|
   | Address | `10.255.0.2/32` (again) | `10.255.0.3/32` |
   | Network | `10.255.0.3` | `10.255.0.2` |
   | Interface | `ether3` | `ether2` |
   | Comment | `p2p-R3` | `p2p-R2` |

   | CHR-R2 | CHR-R3 |
   |---|---|
   | ![R2 address 10.255.0.2, network 10.255.0.3, ether3](<R2 - Link Address to R3.png>) | ![R3 address 10.255.0.3, network 10.255.0.2, ether2](<R3 - Link Address to R2.png>) |

   ✅ RouterOS accepts the repeated address. R2 lists `10.255.0.2` twice, with a different network and interface.

   | CHR-R2 | CHR-R3 |
   |---|---|
   | ![R2 addresses: 10.255.0.2 on ether2 with network 10.255.0.1 and on ether3 with network 10.255.0.3](<R2 - Part B Addresses.png>) | ![R3 addresses: 10.255.0.3 on ether2 with network 10.255.0.2](<R3 - Part B Addresses.png>) |

2. **Check the routes.** IP → Routes.

   ✅ R2 has one connected route per peer: `10.255.0.1/32` on `ether2` and `10.255.0.3/32` on `ether3`.

   | CHR-R2 | CHR-R3 |
   |---|---|
   | ![R2 routes: connected 10.255.0.1/32 on ether2 and 10.255.0.3/32 on ether3](<R2 - Part B Routes.png>) | ![R3 routes: connected 10.255.0.2/32 on ether2](<R3 - Part B Routes.png>) |

3. **Ping both peers from R2.**

   ✅ 5 of 5 replies from each.

   | To R1 | To R3 |
   |---|---|
   | ![R2 ping to 10.255.0.1: 5 of 5 packets received](<R2 - Ping R1.png>) | ![R2 ping to 10.255.0.3: 5 of 5 packets received](<R2 - Ping R3.png>) |

### Part C: static routes between the LANs

1. **Add the routes.** IP → Routes → **New**. The connected routes only cover the peers, not the LANs behind them. Every router needs a route to both other LANs, so that replies find their way back too.

   | Router | Dst. Address | Gateway | Comment |
   |---|---|---|---|
   | CHR-R1 | `192.168.2.0/24` | `10.255.0.2` | `LAB06-LAN2` |
   | CHR-R1 | `192.168.3.0/24` | `10.255.0.2` | `LAB06-LAN3` |
   | CHR-R2 | `192.168.1.0/24` | `10.255.0.1` | `LAB06-LAN1` |
   | CHR-R2 | `192.168.3.0/24` | `10.255.0.3` | `LAB06-LAN3` |
   | CHR-R3 | `192.168.1.0/24` | `10.255.0.2` | `LAB06-LAN1` |
   | CHR-R3 | `192.168.2.0/24` | `10.255.0.2` | `LAB06-LAN2` |

   | Router | First route | Second route |
   |---|---|---|
   | CHR-R1 | ![R1 route 192.168.2.0/24 via 10.255.0.2, active](<R1 - Static Route LAN2.png>) | ![R1 route 192.168.3.0/24 via 10.255.0.2, active](<R1 - Static Route LAN3.png>) |
   | CHR-R2 | ![R2 route 192.168.1.0/24 via 10.255.0.1, active](<R2 - Static Route LAN1.png>) | ![R2 route 192.168.3.0/24 via 10.255.0.3, active](<R2 - Static Route LAN3.png>) |
   | CHR-R3 | ![R3 route 192.168.1.0/24 via 10.255.0.2, active](<R3 - Static Route LAN1.png>) | ![R3 route 192.168.2.0/24 via 10.255.0.2, active](<R3 - Static Route LAN2.png>) |

   ✅ All six routes are `AS`.

   | CHR-R1 | CHR-R2 | CHR-R3 |
   |---|---|---|
   | ![R1 routes: LAB06-LAN2 and LAB06-LAN3 active via 10.255.0.2](<R1 - Part C Routes.png>) | ![R2 routes: LAB06-LAN1 via 10.255.0.1 and LAB06-LAN3 via 10.255.0.3, both active](<R2 - Part C Routes.png>) | ![R3 routes: LAB06-LAN1 and LAB06-LAN2 active via 10.255.0.2](<R3 - Part C Routes.png>) |

2. **Set the PC addresses**, in each PC's console. `save` keeps the address after a restart.

   | PC1 | PC2 | PC3 |
   |---|---|---|
   | ![PC1 set to 192.168.1.10/24, gateway 192.168.1.1, saved](<PC1 - Address.png>) | ![PC2 set to 192.168.2.10/24, gateway 192.168.2.1, saved](<PC2 - Address.png>) | ![PC3 set to 192.168.3.10/24, gateway 192.168.3.1, saved](<PC3 - Address.png>) |

3. **Ping between the LANs.** PC1 pings `192.168.2.10` and `192.168.3.10`; PC3 pings `192.168.2.10`.

   ✅ 5 of 5 replies each time. `ttl=62` means two routers on the way back, `ttl=61` means three.

   | PC1 | PC3 |
   |---|---|
   | ![PC1 ping: PC2 replies with ttl=62, PC3 replies with ttl=61](<PC1 - Ping LAN2 and LAN3.png>) | ![PC3 ping: PC2 replies with ttl=62](<PC3 - Ping PC2.png>) |

4. **Trace the path.** On PC1 run `trace 192.168.3.10`.

   ✅ R1 (`192.168.1.1`), R2 (`10.255.0.2`), R3 (`10.255.0.3`), then PC3.

   ![PC1 trace to PC3: 192.168.1.1, 10.255.0.2, 10.255.0.3, 192.168.3.10](<PC1 - Trace to PC3.png>)

5. **Look at ARP on R2.** IP → ARP.

   ✅ `10.255.0.1` was learned on `ether2` and `10.255.0.3` on `ether3`: ARP works although neither shares a subnet with R2's address. The hardware addresses are covered.

   ![R2 ARP table: 10.255.0.1 on ether2, 10.255.0.3 on ether3, 192.168.2.10 on ether4](<R2 - ARP Table.png>)

### Part D: count the addresses

Nothing to configure. The two router links use `10.255.0.1`, `10.255.0.2` and `10.255.0.3`: 3 addresses. With one `/30` per link it would be 8. See [Address cost](#address-cost).

### Extra test: `/31` on the spare cable

1. **Add the pair.** IP → Addresses → **New**, Interface `ether5`, Comment `test-31`. Leave Network empty: R1 `10.255.1.0/31`, R2 `10.255.1.1/31`.

   ✅ RouterOS fills in network `10.255.1.0` on both sides.

   | CHR-R1 | CHR-R2 |
   |---|---|
   | ![R1 address 10.255.1.0/31, network 10.255.1.0, ether5](<R1 - Slash 31 Address.png>) | ![R2 address 10.255.1.1/31, network 10.255.1.0, ether5](<R2 - Slash 31 Address.png>) |

2. **Check the route.** IP → Routes.

   ✅ Both routers have `DAC 10.255.1.0/31` on `ether5`.

   | CHR-R1 | CHR-R2 |
   |---|---|
   | ![R1 routes: connected 10.255.1.0/31 on ether5](<R1 - Slash 31 Routes.png>) | ![R2 routes: connected 10.255.1.0/31 on ether5](<R2 - Slash 31 Routes.png>) |

3. **Ping over it.** On R1, in New Terminal: `ping 10.255.1.1`.

   ✅ 6 sent, 6 received. R1 uses the first address of the range, `10.255.1.0`, as a normal host address.

   ![R1 ping to 10.255.1.1: 6 sent, 6 received, 0% loss](<R1 - Ping over Slash 31.png>)

### Export

In New Terminal on every router, then copy the files out with WinBox → Files.

| CHR-R1 | CHR-R2 | CHR-R3 |
|---|---|---|
| ![CHR-R1 export LAB-06-CHR-R1](<R1 - Export.png>) | ![CHR-R2 export LAB-06-CHR-R2](<R2 - Export.png>) | ![CHR-R3 export LAB-06-CHR-R3](<R3 - Export.png>) |

**Reset:** load the restore point on each router, for example `/system backup load name=before-LAB-06-CHR-R1.backup`.

## 🔧 Configuration

The same settings as RouterOS commands, matching the exports. They are `traced`: this run used WinBox, so the commands themselves were not typed, except the `/31` ping and the exports. The PC commands in section 3 were typed as shown.

### 1. Link R1–R2

```routeros
# CHR-R1
/ip address add address=10.255.0.1/32 network=10.255.0.2 interface=ether2 comment=p2p-R2

# CHR-R2
/ip address add address=10.255.0.2/32 network=10.255.0.1 interface=ether2 comment=p2p-R1

# CHR-R1 check
/ip route print
/ping 10.255.0.2 count=5
```

### 2. Link R2–R3 with the same R2 address

```routeros
# CHR-R2
/ip address add address=10.255.0.2/32 network=10.255.0.3 interface=ether3 comment=p2p-R3

# CHR-R3
/ip address add address=10.255.0.3/32 network=10.255.0.2 interface=ether2 comment=p2p-R2

# CHR-R2 check
/ip route print
/ping 10.255.0.1 count=5
/ping 10.255.0.3 count=5
```

### 3. Static routes and PCs

```routeros
# CHR-R1
/ip route add dst-address=192.168.2.0/24 gateway=10.255.0.2 comment=LAB06-LAN2
/ip route add dst-address=192.168.3.0/24 gateway=10.255.0.2 comment=LAB06-LAN3

# CHR-R2
/ip route add dst-address=192.168.1.0/24 gateway=10.255.0.1 comment=LAB06-LAN1
/ip route add dst-address=192.168.3.0/24 gateway=10.255.0.3 comment=LAB06-LAN3

# CHR-R3
/ip route add dst-address=192.168.1.0/24 gateway=10.255.0.2 comment=LAB06-LAN1
/ip route add dst-address=192.168.2.0/24 gateway=10.255.0.2 comment=LAB06-LAN2
```

```text
PC1> ip 192.168.1.10/24 192.168.1.1
PC2> ip 192.168.2.10/24 192.168.2.1
PC3> ip 192.168.3.10/24 192.168.3.1
```

### 4. Extra test: `/31`

```routeros
# CHR-R1
/ip address add address=10.255.1.0/31 interface=ether5 comment=test-31

# CHR-R2
/ip address add address=10.255.1.1/31 interface=ether5 comment=test-31

# CHR-R1 check
/ping 10.255.1.1 count=5
```

## 📊 Results

Recorded on 2026-12-20.

| Test | Expected | Recorded |
|---|---|---|
| Part A: connected route to the peer | One `/32` route on `ether2` per side | ✅ R1 `DAC 10.255.0.2/32`, R2 `DAC 10.255.0.1/32`; ping 6/6 |
| Part B: one R2 address on two links | Two connected `/32` routes, both peers answer | ✅ `10.255.0.1/32` on `ether2`, `10.255.0.3/32` on `ether3`; ping 5/5 each |
| Part C: PC1 → PC2 | Replies, `ttl=62` | ✅ 5/5, `ttl=62` |
| Part C: PC1 → PC3 | Replies, `ttl=61` | ✅ 5/5, `ttl=61`; trace R1, R2, R3, PC3 |
| Part C: PC3 → PC2 | Replies, `ttl=62` | ✅ 5/5, `ttl=62` |
| Part C: ARP on R2 | Each peer on its own interface | ✅ `10.255.0.1` on `ether2`, `10.255.0.3` on `ether3` |
| Extra: `/31` on `ether5` | Connected `/31` route, peer answers | ✅ `DAC 10.255.1.0/31`, ping 6/6 |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| No connected route to the peer | Network field left at its default, or wrong | IP → Addresses: Network must be the peer's address |
| Ping to the peer fails, route present | The peer's Network points to the wrong address | Each side's Network must be the other side's address |
| R2 reaches R1 but not R3 | Second address entry missing on `ether3` | One entry per interface, even when the address repeats |
| Static route `USI` (unreachable, static, inactive) | The gateway is not this router's own peer, for example `10.255.0.3` on R1 | Use the directly connected peer as gateway: on R1 that is `10.255.0.2` |
| Static route `S` only, not `AS` | The destination is the router's own LAN; the connected route (distance 0) wins | Check Dst. Address: it must be another router's LAN |
| Ping goes out, no reply | No route back on the other router | Every router needs routes to both other LANs |

## ⚠️ Limitations

- Only Ethernet links between CHR routers are tested.
- The `/31` link was tested with a ping between the two routers, not with LAN traffic across it.

## 💡 Lessons learned

- A router link does not need a subnet. It needs a route to the peer, and `network=` creates exactly that.
- The local address may repeat on several interfaces. The peer address is what makes each link unique.
- A static route's gateway must be a peer this router is connected to. R1 reaches LAN 3 through R2, so its gateway is R2, not R3.
- `/31` is the simpler choice for a single link; `/32` with a shared address saves more when one router has many links.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **Point-to-point link** | A link with exactly two devices on it. |
| **Peer** | The router at the other end of the link. |
| **`/32`** | A prefix covering exactly one address. |
| **`/30`, `/31`** | Prefixes with four and two addresses. |
| **`network=`** | In RouterOS, the address the router treats as directly reachable on this interface. |
| **Connected route** | A route the router creates for addresses on its own interfaces. |
| **Static route** | A route typed in by hand. |
| **Gateway** | The next router a packet is sent to. |
| **Distance** | The preference of a route; the lowest distance wins. |
| **LAN** | The local network behind a router, here one PC. |
| **ARP** | Finds a neighbour's hardware address from its IP address. |
| **Hub** | A router with links to many others. |
| **TTL** | Time to live: a counter in each packet that every router lowers by 1. |

## 🗂️ Files

| File | Content |
|---|---|
| [`Topology.png`](Topology.png) | GNS3 topology |
| [`LAB-06-CHR-R1.rsc`](LAB-06-CHR-R1.rsc) | R1 export after the run |
| [`LAB-06-CHR-R2.rsc`](LAB-06-CHR-R2.rsc) | R2 export after the run |
| [`LAB-06-CHR-R3.rsc`](LAB-06-CHR-R3.rsc) | R3 export after the run |
| `*.png` | Screenshots of each step, named `<device> - <what it shows>.png` |

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-05](../LAB-05%20Recursive%20Next-Hop%20and%20Scope/) · Next: [LAB-07 — IPIP and EoIP Tunnels](../LAB-07%20IPIP%20and%20EoIP%20Tunnels/)
