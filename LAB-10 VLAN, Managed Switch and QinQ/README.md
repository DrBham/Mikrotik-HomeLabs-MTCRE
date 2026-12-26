# LAB-10 — VLAN, Managed Switch and QinQ

**One cable carrying several separate networks: first an office switch and router with two VLANs, then a provider that carries a customer's VLANs between two sites inside its own tag (QinQ).**

**Status:** Completed · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.23.8, VPCS, WinBox 4, Wireshark · **Evidence:** recorded (2026-12-26): every part below was run and captured
**Skills:** MTCRE Module 3: VLAN and its usage, VLAN and managed switch (bridge VLAN filtering), inter-VLAN routing, QinQ implementation

## 📝 Plain summary

A **VLAN** splits one physical switch into several separate networks. A small **tag** in each frame (the unit of data on a network cable) says which network it belongs to. Part A builds an office with two VLANs on one switch, and one router that connects them over a single cable. Part B plays a provider: it carries a customer's VLANs between two sites by adding its own outer tag, so the customer's tags arrive untouched. That double tagging is **QinQ**.

| Part | What is done | Recorded result |
|---|---|---|
| A, switch | CHR-SW with bridge VLAN filtering: one trunk, three access ports | PC1 reaches PC3 (both VLAN 10); PC1 cannot reach PC2 (VLAN 20) |
| A, router | CHR-R1 with one VLAN interface per VLAN on the trunk (router-on-a-stick) | PC1 reaches PC2 through R1, `ttl=63`; each packet crosses the trunk twice, with tag 10 and tag 20 |
| B, QinQ | PE1 and PE2 put everything from the customer port in service VLAN 100 | CE-A reaches CE-B on VLAN 10 and VLAN 20 |
| B, capture | Wireshark on both sides of PE1 | One tag before PE1, two tags after it: 74 bytes becomes 78 |
| B, full size | Ping of 1500 bytes that may not be cut | 3 of 3 received |

## 🗺️ Topology

Part A and part B are two separate GNS3 projects. No cable connects them.

**Part A, VLAN and managed switch:** CHR-R1 `ether2` is a trunk to CHR-SW, and each PC has an access port.

![LAB-10 part A GNS3 topology: CHR-R1 connects to CHR-SW over a trunk, and CHR-SW connects to PC1 and PC3 in VLAN 10 and PC2 in VLAN 20](<Topology - Part A.png>)

**Part B, QinQ:** the PE1–PE2 link carries the customer's VLAN 10 and 20 inside service VLAN 100 (outer tag `0x88a8`).

![LAB-10 part B GNS3 topology: CHR-CE-A, CHR-PE1, CHR-PE2 and CHR-CE-B in a chain, with service VLAN 100 between the two PE routers](<Topology - Part B.png>)

### Addressing

| Device | Interface | Address / role |
|---|---|---|
| CHR-R1 | `ether1` | `192.168.56.101/24` management |
| CHR-R1 | `vlan10` on `ether2` | `192.168.110.1/24` |
| CHR-R1 | `vlan20` on `ether2` | `192.168.120.1/24` |
| CHR-SW | `ether1` | `192.168.56.102/24` management (not in the bridge) |
| CHR-SW | `ether2` | Trunk to R1: VLAN 10 and 20 tagged |
| CHR-SW | `ether3`, `ether5` | Access VLAN 10 (PC1, PC3) |
| CHR-SW | `ether4` | Access VLAN 20 (PC2) |
| PC1 / PC3 | Ethernet | `192.168.110.10/24` / `192.168.110.30/24`, gateway `192.168.110.1` |
| PC2 | Ethernet | `192.168.120.20/24`, gateway `192.168.120.1` |
| CHR-CE-A / CE-B | `ether1` | `192.168.56.91/24` / `192.168.56.92/24` management |
| CHR-CE-A / CE-B | `vlan10` on `ether2` | `10.10.10.1/24` / `10.10.10.2/24` |
| CHR-CE-A / CE-B | `vlan20` on `ether2` | `10.10.20.1/24` / `10.10.20.2/24` |
| CHR-PE1 / PE2 | `ether1` | `192.168.56.93/24` / `192.168.56.94/24` management |
| CHR-PE1 / PE2 | `ether2` | Customer port, untagged member of service VLAN 100 |
| CHR-PE1 / PE2 | `ether3` | Core port, tagged member of service VLAN 100 |

**CE** is the customer edge router, **PE** the provider edge router. The PEs have no IP address on the customer's networks: they only switch frames.

## 📚 Theory

The ideas each step needs are explained inside that step in [Rebuild and verify](#-rebuild-and-verify). This section holds the overview and the reference tables.

### VLAN and tags

A **VLAN** (Virtual LAN, IEEE 802.1Q) is a separate Layer-2 network on shared switches. Layer 2 is the level of switches and MAC addresses, below IP. On a link that carries several VLANs, each frame gets a 4-byte **tag** with the VLAN ID (1–4094). VLANs separate departments, guests, phones or management on the same hardware. Traffic between VLANs must pass a router, where it can also be filtered.

| Port type | Carries | Used for |
|---|---|---|
| **Access** | One VLAN, untagged | PCs, printers |
| **Trunk** | Several VLANs, tagged | Switch to switch, switch to router |

### Bridge VLAN filtering

A **managed switch** understands VLANs. On RouterOS 7 this is a bridge (a software switch) with **VLAN filtering** on. Four settings do the work:

| Setting | Question it answers |
|---|---|
| **PVID** (port VLAN ID) | Which VLAN does a frame join when it arrives without a tag? |
| **Frame Types** | Which frames may enter this port: tagged, untagged, or both? |
| **Ingress Filtering** | Is an arriving frame dropped when this port is not a member of its VLAN? |
| **Bridge VLAN table** | Which ports carry this VLAN, and do frames leave with a tag (Tagged) or without (Untagged)? |

On CHR the CPU does all of this. Some RouterBOARD switch chips do it in hardware (LAB-11).

### QinQ: two tags, two owners

| Tag | Called | EtherType | Owner | In this lab |
|---|---|---|---|---|
| Outer | S-tag (service), IEEE 802.1ad | `0x88a8` | Provider | 100 |
| Inner | C-tag (customer), IEEE 802.1Q | `0x8100` | Customer | 10 or 20 |

The **EtherType** is a number in the frame that says what follows. The provider reads only the outer tag, so the customer may use any VLAN ID without asking the provider.

```text
CE-A → PE1   [ Ethernet | 802.1Q 10 | IP | ping ]
PE1 → PE2    [ Ethernet | 802.1ad 100 | 802.1Q 10 | IP | ping ]
PE2 → CE-B   [ Ethernet | 802.1Q 10 | IP | ping ]
```

### Flags and symbols in the screenshots

| Text | Where | Meaning |
|---|---|---|
| `R` | Interfaces, Bridge | Running: the link is up |
| `X` | DHCP Client, Addresses | Disabled |
| `D` | Bridge → VLANs | Dynamic: made by the router. `added by pvid` says it comes from a PVID, here PVID 1 of the bridge itself |
| `D` / `DL` | Bridge → Hosts | Learned from traffic / local, the switch's own MAC address |
| VID | Bridge → Hosts | The VLAN in which this MAC address was seen |
| Current Tagged / Current Untagged | Bridge → VLANs | What is in use now. Empty while VLAN filtering is off |
| `DAC` | Routes | Dynamic, active, connected: made by the router from its own address |
| `DUCI` | Routes | Dynamic, unreachable, connected, inactive: the port of that address has no cable |
| `XS` | Routes | Disabled, static |
| MVRP | Bridge windows | A protocol by which switches announce VLANs to each other; not used here |
| Tag Stacking | Bridge port, VLAN tab | Treats every arriving frame as untagged, whatever tag it has; not used here |
| `vlan && icmp` | Wireshark filter | Pings (ICMP) in frames with an 802.1Q tag; `&&` means "and" |
| `ieee8021ad && icmp` | Wireshark filter | Pings in frames with an 802.1ad S-tag |
| `PRI`, `DEI` | Wireshark, tag line | Priority, and "may be dropped first"; both 0 here |
| `no response found!` | Wireshark, Info | Pairing problem in Wireshark, not a lost ping: see step 9 in part A |
| `ttl=64`, `ttl=63` | PC ping | Time to live: PCs start at 64 and each router takes 1. 63 means one router on the way |
| `ICMP type:3, code:3` | PC trace | "Port unreachable" from the destination: the normal end of a VPCS trace |

## 🚀 Rebuild and verify

> Run on 2026-12-26 and captured in the screenshots shown (`recorded`). The steps use WinBox; the same settings as commands are in [Configuration](#-configuration). MAC addresses are covered in the screenshots.

**You need:** WinBox, Wireshark, and two GNS3 projects. Open one at a time.

| Part | Project | Devices |
|---|---|---|
| A | [`GNS3/LAB-10-A-MTCRE/LAB-10-A-MTCRE.gns3`](../GNS3/LAB-10-A-MTCRE/LAB-10-A-MTCRE.gns3) | Two CHR, three VPCS |
| B | [`GNS3/LAB-10-B-MTCRE/LAB-10-B-MTCRE.gns3`](../GNS3/LAB-10-B-MTCRE/LAB-10-B-MTCRE.gns3) | Four CHR |

[LAB-00](../LAB-00%20GNS3%20and%20VirtualBox%20Setup/) shows how to create the CHR machines.

### Part A: a managed switch and one router

1. **Name CHR-SW and give it a management address.** In WinBox → Neighbors, log in by **MAC address**: the session then survives the address change.

   | Step | Menu | Value |
   |---|---|---|
   | Name | System → Identity | `CHR-SW` |
   | No automatic address | IP → DHCP Client → `client1` | **Disable** |
   | Fixed address | IP → Addresses → **New** | `192.168.56.102/24` on `ether1` |

   `ether1` stays outside the bridge, so a mistake in the VLAN settings cannot lock you out.

   | Identity | DHCP client | Address |
   |---|---|---|
   | ![CHR-SW identity window](<SW - Identity.png>) | ![CHR-SW DHCP client on ether1 disabled, flag X](<SW - DHCP Client Disabled.png>) | ![CHR-SW address 192.168.56.102/24 on ether1](<SW - Management Address.png>) |

2. **Save a restore point** on both routers, in New Terminal. The backup is what the reset loads; the export is the readable copy. On CHR-R1 change the name.

   ```routeros
   /system backup save name=before-LAB-10-CHR-SW
   /export file=before-LAB-10-CHR-SW
   ```

   | CHR-SW | CHR-R1 |
   |---|---|
   | ![CHR-SW backup saved and export before-LAB-10-CHR-SW](<SW - Restore Point.png>) | ![CHR-R1 backup saved and export before-LAB-10-CHR-R1](<R1 - Restore Point.png>) |

3. **Create the bridge on CHR-SW.** Bridge → **New**, Name `bridge1`. Leave VLAN filtering off until step 6: the table must be complete before the bridge starts to enforce it.

   ![CHR-SW bridge1 running, actual MTU 1500](<SW - Bridge Created.png>)

4. **Add the four ports.** Bridge → Ports → **New**. The trunk accepts only tagged frames, because R1 always tags. The access ports accept only untagged frames, because a PC knows nothing about VLANs; the PVID puts its frames in the right VLAN. "Priority tagged" is a tag with VLAN ID 0, which carries a priority but no VLAN.

   | Interface | Comment | PVID | Frame Types | Ingress Filtering |
   |---|---|---|---|---|
   | `ether2` | `TRUNK-R1` | `1` | admit only VLAN tagged | ticked |
   | `ether3` | `PC1` | `10` | admit only untagged and priority tagged | ticked |
   | `ether4` | `PC2` | `20` | admit only untagged and priority tagged | ticked |
   | `ether5` | `PC3` | `10` | admit only untagged and priority tagged | ticked |

   | Port | General | VLAN |
   |---|---|---|
   | Trunk | ![CHR-SW bridge port ether2, comment TRUNK-R1](<SW - Trunk Port.png>) | ![CHR-SW ether2: PVID 1, admit only VLAN tagged](<SW - Trunk Port VLAN Tab.png>) |
   | PC1 | ![CHR-SW bridge port ether3, comment PC1](<SW - PC1 Port.png>) | ![CHR-SW ether3: PVID 10, admit only untagged and priority tagged](<SW - PC1 Port VLAN Tab.png>) |
   | PC2 | ![CHR-SW bridge port ether4, comment PC2](<SW - PC2 Port.png>) | ![CHR-SW ether4: PVID 20, admit only untagged and priority tagged](<SW - PC2 Port VLAN Tab.png>) |
   | PC3 | ![CHR-SW bridge port ether5, comment PC3](<SW - PC3 Port.png>) | ![CHR-SW ether5: PVID 10, admit only untagged and priority tagged](<SW - PC3 Port VLAN Tab.png>) |

   ✅ The list shows PVID 1, 10, 20, 10.

   ![CHR-SW bridge ports: ether2 PVID 1, ether3 PVID 10, ether4 PVID 20, ether5 PVID 10](<SW - Bridge Ports.png>)

5. **Fill the VLAN table.** Bridge → VLANs → **New**, one entry per VLAN. The PVID decides what happens on the way **in**; this table decides who may carry the VLAN and how frames go **out**.

   | VLAN IDs | Tagged | Untagged |
   |---|---|---|
   | `10` | `ether2` | `ether3`, `ether5` |
   | `20` | `ether2` | `ether4` |

   | VLAN 10 | VLAN 20 |
   |---|---|
   | ![CHR-SW VLAN 10: tagged ether2, untagged ether3 and ether5](<SW - VLAN 10 Entry.png>) | ![CHR-SW VLAN 20: tagged ether2, untagged ether4](<SW - VLAN 20 Entry.png>) |

6. **Turn VLAN filtering on, last.** Bridge → Bridge → `bridge1` → **VLAN** tab: tick **VLAN Filtering**, leave EtherType at `0x8100`. Before this click the bridge ignores PVIDs and the table.

   ![CHR-SW bridge1 VLAN tab: VLAN Filtering ticked, EtherType 0x8100](<SW - VLAN Filtering.png>)

   ✅ The Current columns, empty before, now show the ports in use. The dynamic VLAN 1 belongs to the bridge itself and carries no PC.

   | Before | After |
   |---|---|
   | ![CHR-SW VLAN table before filtering: VLAN 10 and 20 with empty current columns](<SW - VLAN Table Before Filtering.png>) | ![CHR-SW VLAN table after filtering: VLAN 10 tagged ether2, untagged ether3 and ether5; VLAN 20 tagged ether2, untagged ether4; dynamic VLAN 1](<SW - VLAN Table.png>) |

7. **Set the PCs and test without a router.**

   | PC | Command, then `save` |
   |---|---|
   | PC1 | `ip 192.168.110.10/24 192.168.110.1` |
   | PC2 | `ip 192.168.120.20/24 192.168.120.1` |
   | PC3 | `ip 192.168.110.30/24 192.168.110.1` |

   | PC1 | PC2 | PC3 |
   |---|---|---|
   | ![PC1 address 192.168.110.10/24, gateway 192.168.110.1](<PC1 - IP Address.png>) | ![PC2 address 192.168.120.20/24, gateway 192.168.120.1](<PC2 - IP Address.png>) | ![PC3 address 192.168.110.30/24, gateway 192.168.110.1](<PC3 - IP Address.png>) |

   ✅ PC1 → PC3: 5 replies, `ttl=64`. Same VLAN, no router needed.

   ✅ PC1 → PC2: `host (192.168.110.1) not reachable`. PC2 is in another network, so PC1 looks for its gateway first, and no device has that address yet. PC2 cannot find its gateway either.

   | PC1 → PC3 | PC1 → PC2 | PC2 → its gateway |
   |---|---|---|
   | ![PC1 ping to 192.168.110.30: five replies, ttl 64](<PC1 - Ping PC3.png>) | ![PC1 ping to 192.168.120.20: host 192.168.110.1 not reachable](<PC1 - Ping PC2 Without Router.png>) | ![PC2 ping to 192.168.120.1: host not reachable](<PC2 - Ping Gateway Without Router.png>) |

   ✅ Bridge → Hosts lists the MAC addresses the switch has seen, each with its VLAN. The three `D` rows are the PCs: `ether3` in VLAN 10, `ether4` in 20, `ether5` in 10.

   ![CHR-SW hosts table: learned entries on ether3 VID 10, ether4 VID 20, ether5 VID 10; MAC addresses covered](<SW - Hosts Table.png>)

8. **Make CHR-R1 the router-on-a-stick.** One router port is enough for all VLANs. A **VLAN interface** on `ether2` takes the frames with its tag, removes the tag, and adds it again on the way out. To the router it is a normal interface with its own address.

   Interfaces → **New** → **VLAN**, twice: Name `vlan10`, VLAN ID `10`, Interface `ether2`; Name `vlan20`, VLAN ID `20`, Interface `ether2`.

   | vlan10 | vlan20 |
   |---|---|
   | ![CHR-R1 VLAN interface vlan10, ID 10, on ether2](<R1 - VLAN 10 Interface.png>) | ![CHR-R1 VLAN interface vlan20, ID 20, on ether2](<R1 - VLAN 20 Interface.png>) |

   ![CHR-R1 VLAN list: vlan10 and vlan20 running on ether2](<R1 - VLAN Interfaces.png>)

   IP → Addresses → **New**, twice: `192.168.110.1/24` on `vlan10`, `192.168.120.1/24` on `vlan20`.

   | vlan10 | vlan20 |
   |---|---|
   | ![CHR-R1 address 192.168.110.1/24 on vlan10](<R1 - VLAN 10 Address.png>) | ![CHR-R1 address 192.168.120.1/24 on vlan20](<R1 - VLAN 20 Address.png>) |

   CHR-R1 is the router from the earlier labs, so its lists also show their entries. They play no part here.

   ![CHR-R1 address list with 192.168.110.1/24 on vlan10 and 192.168.120.1/24 on vlan20, next to entries from earlier labs](<R1 - VLAN Addresses.png>)

   ✅ Two new `DAC` routes. No static route is needed: R1 is connected to both networks.

   ![CHR-R1 routes: DAC 192.168.110.0/24 via vlan10 and DAC 192.168.120.0/24 via vlan20](<R1 - Routing Table.png>)

9. **Capture the trunk and test between the VLANs.** In GNS3 start a capture on the CHR-R1 ↔ CHR-SW link, filter `vlan && icmp`, and save it as `R1-SW Link - VLAN Tags Capture.pcapng`. On PC1: `ping 192.168.120.20`, then `trace 192.168.120.20`.

   ✅ 5 replies with `ttl=63`: one router on the way. The trace shows it, `192.168.110.1`, then PC2.

   ![PC1 ping to PC2 with five replies, ttl 63, and trace through 192.168.110.1](<PC1 - Ping and Trace PC2.png>)

   ✅ Every ping makes **four** frames on this one cable:

   | Frame | Direction | Tag | TTL |
   |---|---|---|---|
   | 45 | Request, switch → R1 | 10 | 64 |
   | 46 | Request, R1 → switch | 20 | 63 |
   | 47 | Reply, switch → R1 | 20 | 64 |
   | 48 | Reply, R1 → switch | 10 | 63 |

   ![Wireshark on the trunk, filter vlan && icmp: each ping request and reply appears twice, once with ttl 64 and once with ttl 63](<R1-SW Link - VLAN Tags Capture.png>)

   Wireshark sees two copies of each request and pairs the reply with only one of them. The other copy gets `no response found!`, although no ping was lost.

   | Frame 45, before R1 | Frame 46, after R1 |
   |---|---|
   | ![Wireshark frame 45: 802.1Q ID 10, from 192.168.110.10 to 192.168.120.20; MAC addresses covered](<R1-SW Link - Tag VLAN 10.png>) | ![Wireshark frame 46: 802.1Q ID 20, same IP addresses; MAC addresses covered](<R1-SW Link - Tag VLAN 20.png>) |

### Part B: QinQ through a provider

1. **Name the four routers and give them management addresses.** Open the part B project. Log in by MAC address again. System → Identity, then IP → Addresses → **New** on `ether1`. If IP → DHCP Client has an entry on `ether1`, disable it.

   | Router | Identity | Address on `ether1` |
   |---|---|---|
   | CHR-CE-A | ![CHR-CE-A identity window](<CE-A - Identity.png>) | ![CHR-CE-A address 192.168.56.91/24 on ether1](<CE-A - Management Address.png>) |
   | CHR-CE-B | ![CHR-CE-B identity window](<CE-B - Identity.png>) | ![CHR-CE-B address 192.168.56.92/24 on ether1](<CE-B - Management Address.png>) |
   | CHR-PE1 | ![CHR-PE1 identity window](<PE1 - Identity.png>) | ![CHR-PE1 address 192.168.56.93/24 on ether1](<PE1 - Management Address.png>) |
   | CHR-PE2 | ![CHR-PE2 identity window](<PE2 - Identity.png>) | ![CHR-PE2 address 192.168.56.94/24 on ether1](<PE2 - Management Address.png>) |

   **Save a restore point** on each, as in part A, with its own name.

   | CHR-CE-A | CHR-CE-B |
   |---|---|
   | ![CHR-CE-A backup saved and export before-LAB-10-CHR-CE-A](<CE-A - Restore Point.png>) | ![CHR-CE-B backup saved and export before-LAB-10-CHR-CE-B](<CE-B - Restore Point.png>) |

   | CHR-PE1 | CHR-PE2 |
   |---|---|
   | ![CHR-PE1 backup saved and export before-LAB-10-CHR-PE1](<PE1 - Restore Point.png>) | ![CHR-PE2 backup saved and export before-LAB-10-CHR-PE2](<PE2 - Restore Point.png>) |

2. **Set up the customer's VLANs on CE-A and CE-B.** The customer uses ordinary VLANs and knows nothing about the provider's tag, so **Use Service Tag** stays off. Interfaces → **New** → **VLAN**: `vlan10` with ID `10` and `vlan20` with ID `20`, both on `ether2`.

   | Router | vlan10 | vlan20 |
   |---|---|---|
   | CHR-CE-A | ![CHR-CE-A vlan10, ID 10, on ether2; MAC address covered](<CE-A - VLAN 10 Interface.png>) | ![CHR-CE-A vlan20, ID 20, on ether2; MAC address covered](<CE-A - VLAN 20 Interface.png>) |
   | CHR-CE-B | ![CHR-CE-B vlan10, ID 10, on ether2; MAC address covered](<CE-B - VLAN 10 Interface.png>) | ![CHR-CE-B vlan20, ID 20, on ether2; MAC address covered](<CE-B - VLAN 20 Interface.png>) |

   ✅ Both VLAN interfaces show `R` under `ether2`.

   | CHR-CE-A | CHR-CE-B |
   |---|---|
   | ![CHR-CE-A interfaces: vlan10 and vlan20 running under ether2](<CE-A - VLAN Interfaces.png>) | ![CHR-CE-B interfaces: vlan10 and vlan20 running under ether2](<CE-B - VLAN Interfaces.png>) |

   IP → Addresses → **New**: CE-A gets `10.10.10.1/24` on `vlan10` and `10.10.20.1/24` on `vlan20`; CE-B gets `10.10.10.2/24` and `10.10.20.2/24`.

   | CHR-CE-A | CHR-CE-B |
   |---|---|
   | ![CHR-CE-A addresses 10.10.10.1/24 on vlan10 and 10.10.20.1/24 on vlan20](<CE-A - VLAN Addresses.png>) | ![CHR-CE-B addresses 10.10.10.2/24 on vlan10 and 10.10.20.2/24 on vlan20](<CE-B - VLAN Addresses.png>) |

   ✅ On CE-A `/ping 10.10.10.2 count=3` gives 3 timeouts: the PEs do not pass anything yet.

   ![CHR-CE-A ping to 10.10.10.2 before QinQ: three timeouts](<CE-A - Ping Before QinQ.png>)

3. **Build the QinQ bridge on both PEs.** It is the same tool as in part A, with one difference: the bridge **EtherType** becomes `0x88a8`. The bridge then recognises only the S-tag as a VLAN tag. A customer frame with a `0x8100` tag counts as **untagged**, so the customer port's PVID puts it in VLAN 100, and the customer's tag travels along as if it were data.

   **a. Bridge.** Bridge → **New**, Name `bridge1`.

   | CHR-PE1 | CHR-PE2 |
   |---|---|
   | ![CHR-PE1 bridge1 running](<PE1 - Bridge Created.png>) | ![CHR-PE2 bridge1 running](<PE2 - Bridge Created.png>) |

   **b. Ports.** Bridge → Ports → **New**, the same on both PEs, Ingress Filtering ticked:

   | Interface | Comment | PVID | Frame Types | Why |
   |---|---|---|---|---|
   | `ether2` | `CUSTOMER` | `100` | admit only untagged and priority tagged | Everything the customer sends gets S-tag 100 |
   | `ether3` | `CORE` | `1` | admit only VLAN tagged | Between PEs every frame must have an S-tag |

   | Port | General | VLAN |
   |---|---|---|
   | PE1 customer | ![CHR-PE1 bridge port ether2, comment CUSTOMER](<PE1 - Customer Port.png>) | ![CHR-PE1 ether2: PVID 100, admit only untagged and priority tagged](<PE1 - Customer Port VLAN Tab.png>) |
   | PE1 core | ![CHR-PE1 bridge port ether3, comment CORE](<PE1 - Core Port.png>) | ![CHR-PE1 ether3: PVID 1, admit only VLAN tagged](<PE1 - Core Port VLAN Tab.png>) |
   | PE2 customer | ![CHR-PE2 bridge port ether2, comment CUSTOMER](<PE2 - Customer Port.png>) | ![CHR-PE2 ether2: PVID 100, admit only untagged and priority tagged](<PE2 - Customer Port VLAN Tab.png>) |
   | PE2 core | ![CHR-PE2 bridge port ether3, comment CORE](<PE2 - Core Port.png>) | ![CHR-PE2 ether3: PVID 1, admit only VLAN tagged](<PE2 - Core Port VLAN Tab.png>) |

   | CHR-PE1 | CHR-PE2 |
   |---|---|
   | ![CHR-PE1 bridge ports: ether2 PVID 100, ether3 PVID 1](<PE1 - Bridge Ports.png>) | ![CHR-PE2 bridge ports: ether2 PVID 100, ether3 PVID 1](<PE2 - Bridge Ports.png>) |

   **c. VLAN table.** Bridge → VLANs → **New**: VLAN IDs `100`, Tagged `ether3`, Untagged `ether2`. VLAN 10 and 20 are not listed: they belong to the customer.

   | CHR-PE1 | CHR-PE2 |
   |---|---|
   | ![CHR-PE1 VLAN 100: tagged ether3, untagged ether2](<PE1 - VLAN 100 Entry.png>) | ![CHR-PE2 VLAN 100: tagged ether3, untagged ether2](<PE2 - VLAN 100 Entry.png>) |

   **d. EtherType and filtering, last.** Bridge → Bridge → `bridge1` → **VLAN** tab: tick **VLAN Filtering**, set EtherType `0x88a8`. The EtherType has no effect while filtering is off.

   | CHR-PE1 | CHR-PE2 |
   |---|---|
   | ![CHR-PE1 bridge1: VLAN Filtering ticked, EtherType 0x88a8](<PE1 - Bridge EtherType 0x88a8.png>) | ![CHR-PE2 bridge1: VLAN Filtering ticked, EtherType 0x88a8](<PE2 - Bridge EtherType 0x88a8.png>) |

   ✅ On both PEs VLAN 100 shows `ether3` as Current Tagged and `ether2` as Current Untagged.

   | CHR-PE1 | CHR-PE2 |
   |---|---|
   | ![CHR-PE1 VLAN table: VLAN 100 tagged ether3, untagged ether2, dynamic VLAN 1](<PE1 - Bridge VLAN Table.png>) | ![CHR-PE2 VLAN table: VLAN 100 tagged ether3, untagged ether2, dynamic VLAN 1](<PE2 - Bridge VLAN Table.png>) |

4. **Start two captures, then ping.** One before the S-tag is added, one after:

   | Link | Filter | Save as |
   |---|---|---|
   | CE-A ↔ PE1 | `vlan && icmp` | `CE-A-PE1 Link - Customer Tag Capture.pcapng` |
   | PE1 ↔ PE2 | `ieee8021ad && icmp` | `PE1-PE2 Link - QinQ Capture.pcapng` |

   On CE-A: `/ping 10.10.10.2 count=3`, then `/ping 10.10.20.2 count=3`.

   ✅ 3 of 3 on both VLANs, TTL 64. No router stands between CE-A and CE-B: to them the provider is a cable.

   ![CHR-CE-A pings to 10.10.10.2 and 10.10.20.2: three of three received each, TTL 64](<CE-A - Ping Through QinQ.png>)

5. **Compare the two captures.**

   ✅ **CE-A ↔ PE1:** one tag, 74 bytes per ping: 56 for the IP packet, 14 for Ethernet, 4 for the tag. Requests leave with TTL 255 because RouterOS starts its own pings there; the replies start at 64.

   ![Wireshark on the CE-A to PE1 link, filter vlan && icmp: pings in both VLANs, 74 bytes each](<CE-A-PE1 Link - Customer Tag Capture.png>)

   ![Wireshark frame 64 on the CE-A to PE1 link: only 802.1Q ID 10; MAC addresses covered](<CE-A-PE1 Link - Single Tag.png>)

   ✅ **PE1 ↔ PE2:** two tags, 78 bytes: 4 more for the S-tag. `IEEE 802.1ad, ID: 100` comes first, and its `Type: 802.1Q (0x8100)` announces the customer's tag behind it.

   | Customer VLAN 10 | Customer VLAN 20 |
   |---|---|
   | ![Wireshark frame 35 on the PE1 to PE2 link: 802.1ad ID 100, then 802.1Q ID 10; MAC addresses covered](<PE1-PE2 Link - QinQ VLAN 10.png>) | ![Wireshark frame 50 on the PE1 to PE2 link: 802.1ad ID 100, then 802.1Q ID 20; MAC addresses covered](<PE1-PE2 Link - QinQ VLAN 20.png>) |

   Both customer VLANs share the one service VLAN 100.

6. **Test a full-size packet.** The **MTU** (1500) is the largest IP packet an interface sends. Tags come on top of it, so the cable between the PEs must accept frames 8 bytes larger than usual; that limit is the **L2 MTU**. `do-not-fragment` forbids cutting the packet, so a link that is too small shows up as a failed ping.

   ```routeros
   /ping 10.10.10.2 size=1500 do-not-fragment count=3
   ```

   ✅ 3 of 3 received. The virtual links carry both tags without any change to the L2 MTU.

   ![CHR-CE-A ping to 10.10.10.2 with 1500 bytes and do-not-fragment: three of three received](<CE-A - Ping 1500 Bytes.png>)

### Export

In New Terminal on each router, then copy the files out with WinBox → Files. The published copies have the software ID replaced with `<SOFTWARE_ID>`.

| CHR-R1 | CHR-SW |
|---|---|
| ![CHR-R1 export LAB-10-CHR-R1](<R1 - Export.png>) | ![CHR-SW export LAB-10-CHR-SW](<SW - Export.png>) |

| CHR-CE-A | CHR-CE-B |
|---|---|
| ![CHR-CE-A export LAB-10-CHR-CE-A](<CE-A - Export.png>) | ![CHR-CE-B export LAB-10-CHR-CE-B](<CE-B - Export.png>) |

| CHR-PE1 | CHR-PE2 |
|---|---|
| ![CHR-PE1 export LAB-10-CHR-PE1](<PE1 - Export.png>) | ![CHR-PE2 export LAB-10-CHR-PE2](<PE2 - Export.png>) |

**Reset:** load the restore point on each router, for example `/system backup load name=before-LAB-10-CHR-SW.backup`.

## 🔧 Configuration

The same settings as RouterOS commands, matching the exports. WinBox was used for these steps, so the commands are `traced`; the pings and exports were typed in this run.

### 1. CHR-SW as managed switch

```routeros
/system identity set name=CHR-SW
/ip dhcp-client disable [find interface=ether1]
/ip address add address=192.168.56.102/24 interface=ether1
/interface bridge add name=bridge1 vlan-filtering=no
/interface bridge port
add bridge=bridge1 interface=ether2 frame-types=admit-only-vlan-tagged comment=TRUNK-R1
add bridge=bridge1 interface=ether3 pvid=10 frame-types=admit-only-untagged-and-priority-tagged comment=PC1
add bridge=bridge1 interface=ether4 pvid=20 frame-types=admit-only-untagged-and-priority-tagged comment=PC2
add bridge=bridge1 interface=ether5 pvid=10 frame-types=admit-only-untagged-and-priority-tagged comment=PC3
/interface bridge vlan
add bridge=bridge1 vlan-ids=10 tagged=ether2 untagged=ether3,ether5
add bridge=bridge1 vlan-ids=20 tagged=ether2 untagged=ether4
/interface bridge set bridge1 vlan-filtering=yes

# Check
/interface bridge vlan print
/interface bridge port print
/interface bridge host print
```

### 2. CHR-R1 router-on-a-stick

```routeros
/interface vlan add name=vlan10 interface=ether2 vlan-id=10
/interface vlan add name=vlan20 interface=ether2 vlan-id=20
/ip address add address=192.168.110.1/24 interface=vlan10
/ip address add address=192.168.120.1/24 interface=vlan20

# Check
/interface vlan print
/ip route print
```

### 3. Customer routers

```routeros
# CHR-CE-A
/system identity set name=CHR-CE-A
/ip address add address=192.168.56.91/24 interface=ether1
/interface vlan add name=vlan10 interface=ether2 vlan-id=10
/interface vlan add name=vlan20 interface=ether2 vlan-id=20
/ip address add address=10.10.10.1/24 interface=vlan10
/ip address add address=10.10.20.1/24 interface=vlan20

# CHR-CE-B
/system identity set name=CHR-CE-B
/ip address add address=192.168.56.92/24 interface=ether1
/interface vlan add name=vlan10 interface=ether2 vlan-id=10
/interface vlan add name=vlan20 interface=ether2 vlan-id=20
/ip address add address=10.10.10.2/24 interface=vlan10
/ip address add address=10.10.20.2/24 interface=vlan20
```

### 4. Provider routers

```routeros
# CHR-PE1 (on CHR-PE2 only the name and the address differ: CHR-PE2, 192.168.56.94/24)
/system identity set name=CHR-PE1
/ip address add address=192.168.56.93/24 interface=ether1
/interface bridge add name=bridge1 vlan-filtering=no
/interface bridge port
add bridge=bridge1 interface=ether2 pvid=100 frame-types=admit-only-untagged-and-priority-tagged comment=CUSTOMER
add bridge=bridge1 interface=ether3 frame-types=admit-only-vlan-tagged comment=CORE
/interface bridge vlan add bridge=bridge1 vlan-ids=100 tagged=ether3 untagged=ether2
/interface bridge set bridge1 ether-type=0x88a8 vlan-filtering=yes

# Check
/interface bridge vlan print
```

**Another way, not used here:** a VLAN interface with `use-service-tag=yes` on `ether3`, put in a bridge together with `ether2`. The MikroTik manual lists a VLAN interface bridged with a physical port as a Layer 2 misconfiguration, because STP (the protocol that stops switching loops) then sends its messages with a tag. Bridge VLAN filtering avoids that.

## 📊 Results

Recorded on 2026-12-26.

| Test | Expected | Recorded |
|---|---|---|
| Part A: VLAN table on CHR-SW | VLAN 10 and 20 active on the right ports | ✅ VLAN 10: `ether2` tagged, `ether3`, `ether5` untagged; VLAN 20: `ether2` tagged, `ether4` untagged |
| Part A: PC1 → PC3 (same VLAN) | Replies, `ttl=64` | ✅ 5/5, `ttl=64` |
| Part A: PC1 → PC2 without router | Fails | ✅ `host (192.168.110.1) not reachable` |
| Part A: PC1 → PC2 through R1 | Replies, `ttl=63` | ✅ 5/5, `ttl=63`; trace hop 1 is `192.168.110.1` |
| Part A: Wireshark on the trunk | Tag changes at R1 | ✅ Request with tag 10, then 20; reply with tag 20, then 10 |
| Part B: CE-A → CE-B before QinQ | Fails | ✅ 3 timeouts |
| Part B: CE-A → CE-B on VLAN 10 and 20 | Replies | ✅ 3/3 on both, TTL 64 |
| Part B: Wireshark CE-A ↔ PE1 | One tag | ✅ `802.1Q` 10 or 20, 74 bytes |
| Part B: Wireshark PE1 ↔ PE2 | Two tags | ✅ `802.1ad` 100, then `802.1Q` 10 or 20, 78 bytes |
| Part B: 1500 bytes, not fragmented | Unknown before the run | ✅ 3/3, no L2 MTU change needed |

## 🛠️ Troubleshooting

These are checks for likely mistakes; none of them is a recorded fault from this run.

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Current Tagged and Current Untagged stay empty | VLAN filtering is off, or the port has no link | Bridge → `bridge1` → VLAN tab; Interfaces, flag `R` |
| Nothing passes after VLAN filtering is turned on | VLAN missing from the table, or wrong PVID | Bridge → VLANs and Bridge → Ports |
| A PC gets no reply from its gateway | The trunk is not a tagged member of that VLAN | Add `ether2` under Tagged for that VLAN |
| Access to the switch is lost | The management port is in the filtered bridge | Keep `ether1` outside the bridge, or use Safe Mode |
| `host (<gateway>) not reachable` on a PC | The gateway address does not exist or is in another VLAN | `vlan10` and `vlan20` on R1: right ID, on `ether2`, `R` |
| CE pings fail through the PEs | EtherType, VLAN ID or port roles differ between the PEs | Same settings on both; `0x88a8`, VLAN 100, customer PVID 100 |
| Wireshark shows no `802.1ad` between the PEs | EtherType still `0x8100` | Bridge → `bridge1` → VLAN tab on both PEs |
| Small pings pass, full-size pings fail | L2 MTU too small for two tags | On hardware set `l2mtu` to 1508 or more on every core port |

## ⚠️ Limitations

- CHR switches in software. Hardware VLANs on a switch chip are in LAB-11.
- One customer and one service VLAN were built. A real provider gives each customer its own S-VLAN; keeping two customers apart was not tested.
- R1 routes everything between VLAN 10 and 20. No firewall rule limits it.
- The full-size test passed on virtual links. Real switches have their own L2 MTU limits.
- The full-size ping was not captured, so its size on the cable was not recorded.

## 💡 Lessons learned

- PVID works on the way in, the VLAN table on the way out. A port needs both to be right.
- Fill the VLAN table first and turn filtering on last. The empty Current columns show that nothing is enforced before that.
- VLANs separate even PCs on the same switch: PC1 could not reach PC2 until a router joined the two networks.
- With a router-on-a-stick, traffic between VLANs uses the trunk twice. The tag changes at the router, the IP addresses do not.
- QinQ on RouterOS is the same bridge with another EtherType. With `0x88a8` the customer's `0x8100` tag is just data.
- Each tag costs 4 bytes: 74 on the customer link, 78 in the provider's network.
- The provider never configured VLAN 10 or 20. That is the point of QinQ.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **VLAN** | A separate network sharing the same switches, identified by a number. |
| **Frame** | The unit of data on an Ethernet cable; it carries the IP packet. |
| **Tag** | 4 bytes in a frame that carry the VLAN ID. |
| **802.1Q / 802.1ad** | The standards for VLAN tags / for the provider's outer tag. |
| **Access / trunk port** | Carries one VLAN untagged / several VLANs tagged. |
| **PVID** | The VLAN a port gives to frames that arrive untagged. |
| **Ingress filtering** | Dropping frames of a VLAN the port does not belong to. |
| **Bridge** | A switch made in software inside the router. |
| **Bridge VLAN filtering** | RouterOS feature that makes a bridge a VLAN-aware switch. |
| **Managed switch** | A switch that can be configured, for example with VLANs. |
| **VLAN interface** | A router interface for one VLAN on a port that carries several. |
| **Router-on-a-stick** | One router port carrying several VLANs, routing between them. |
| **QinQ** | Two VLAN tags in one frame. |
| **S-tag / C-tag** | The provider's outer tag / the customer's inner tag. |
| **EtherType** | A field telling what follows in the frame (`0x8100`, `0x88a8`). |
| **CE / PE** | Customer edge router / provider edge router. |
| **MAC address** | The hardware address of a network card. |
| **Gateway** | The router a device uses to reach other networks. |
| **MTU / L2 MTU** | Largest IP packet / largest frame content, tags included, that an interface carries. |
| **Fragmentation** | Cutting a packet into smaller ones; `do-not-fragment` forbids it. |
| **TTL** | Time to live: a counter that every router lowers by 1. |
| **ICMP** | The protocol behind ping. |

## 🗂️ Files

| File | Content |
|---|---|
| [`Topology - Part A.png`](<Topology - Part A.png>) | GNS3 topology of part A |
| [`Topology - Part B.png`](<Topology - Part B.png>) | GNS3 topology of part B |
| [`LAB-10-CHR-R1.rsc`](LAB-10-CHR-R1.rsc), [`LAB-10-CHR-SW.rsc`](LAB-10-CHR-SW.rsc) | Part A exports after the run |
| [`LAB-10-CHR-CE-A.rsc`](LAB-10-CHR-CE-A.rsc), [`LAB-10-CHR-CE-B.rsc`](LAB-10-CHR-CE-B.rsc) | Customer router exports |
| [`LAB-10-CHR-PE1.rsc`](LAB-10-CHR-PE1.rsc), [`LAB-10-CHR-PE2.rsc`](LAB-10-CHR-PE2.rsc) | Provider router exports |
| `*.png` | Screenshots of each step, named `<device> - <what it shows>.png` |

`LAB-10-CHR-R1.rsc` also holds the entries R1 kept from the earlier labs. The packet captures stay local: they hold MAC addresses.

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-09](../LAB-09%20SSTP%20and%20PPPoE%20Links/) · Next: [LAB-11 — VLAN and Switch Chip on hAP lite](../LAB-11%20VLAN%20and%20Switch%20Chip%20on%20hAP%20lite/)
