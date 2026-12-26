<div align="center">

# MikroTik MTCRE Home Labs

**Hands-on MikroTik RouterOS 7 routing labs, from static routing to multi-area OSPF, following the MTCRE course outline**

![RouterOS](https://img.shields.io/badge/MikroTik-RouterOS%207.23.8-2563eb?style=flat-square)
![GNS3](https://img.shields.io/badge/GNS3-2.2.61-0f766e?style=flat-square)
![Status](https://img.shields.io/badge/Status-11%20of%2014%20labs%20completed-f59e0b?style=flat-square)

</div>

## 📝 Plain summary

A company with several offices needs its routers to find the best path between them, switch to a backup when a link fails, connect offices securely over the internet, and keep separate networks apart on the same cables. These labs build that one topic at a time on virtual MikroTik routers on one laptop; one lab uses a real MikroTik hAP lite. Each lab explains the idea in plain words, gives every command, and lists the result expected from each test.

> [!NOTE]
> LAB-01 to LAB-11 have been run and are `recorded`, with screenshots and exports. LAB-12 to LAB-14 are still **guides**: their commands are `traced` from the RouterOS 7 manual and have not been run yet.

## 📑 Lab index

Every lab page stands on its own: plain summary, topology and addressing, theory, rebuild steps with expected results, configuration, results, troubleshooting, limitations and glossary.

| # | Lab | What it covers | Platform | Status | Evidence |
|---|---|---|---|---|---|
| 00 | [GNS3 and VirtualBox Setup](LAB-00%20GNS3%20and%20VirtualBox%20Setup/) | One VirtualBox VM per CHR, GNS3 templates, host-only management, VPCS on the GNS3 VM | CHR | ✅ Completed | recorded |
| 01 | [Static Routing and More Specific Routes](LAB-01%20Static%20Routing%20and%20More%20Specific%20Routes/) | Longest prefix match, summary routes, distance, floating routes | CHR | ✅ Completed | recorded |
| 02 | [ECMP and Gateway via Interface](LAB-02%20ECMP%20and%20Gateway%20via%20Interface/) | Equal-cost multipath, hash policy, `gateway=IP%interface` | CHR | ✅ Completed | recorded |
| 03 | [Gateway Check and Failover](LAB-03%20Gateway%20Check%20and%20Failover/) | `check-gateway`, black holes, failover time | CHR | ✅ Completed | recorded |
| 04 | [Policy Routing](LAB-04%20Policy%20Routing/) | Routing tables, `/routing rule`, mangle `mark-routing`, dual provider | CHR | ✅ Completed | recorded |
| 05 | [Recursive Next-Hop and Scope](LAB-05%20Recursive%20Next-Hop%20and%20Scope/) | Recursive gateways, `scope` and `target-scope`, upstream failure detection | CHR | ✅ Completed | recorded |
| 06 | [Point-to-Point Addressing](LAB-06%20Point-to-Point%20Addressing/) | `/32` addresses with `network=`, address reuse, `/31` | CHR | ✅ Completed | recorded |
| 07 | [IPIP and EoIP Tunnels](LAB-07%20IPIP%20and%20EoIP%20Tunnels/) | VPN types, routed and Layer-2 tunnels, IPsec secret, MTU | CHR | ✅ Completed | recorded |
| 08 | [PPTP and L2TP Site-to-Site](LAB-08%20PPTP%20and%20L2TP%20Site-to-Site/) | PPP server and client, L2TP/IPsec, server bindings | CHR | ✅ Completed | recorded |
| 09 | [SSTP and PPPoE Links](LAB-09%20SSTP%20and%20PPPoE%20Links/) | SSTP with a private CA, PPPoE link, MSS, tunnel failover | CHR | ✅ Completed | recorded |
| 10 | [VLAN, Managed Switch and QinQ](LAB-10%20VLAN%2C%20Managed%20Switch%20and%20QinQ/) | Bridge VLAN filtering, router-on-a-stick, 802.1ad QinQ | CHR | ✅ Completed | recorded |
| 11 | [VLAN and Switch Chip on hAP lite](LAB-11%20VLAN%20and%20Switch%20Chip%20on%20hAP%20lite/) | Switch chip VLAN table vs bridge filtering, hardware offload | hAP lite | ✅ Completed | recorded |
| 12 | [OSPF Single Area](LAB-12%20OSPF%20Single%20Area/) | Hello, neighbor states, DR/BDR, cost, interface types, LSA 1 and 2 | CHR | 🟡 Planned | traced |
| 13 | [OSPF Multi-Area and Redistribution](LAB-13%20OSPF%20Multi-Area%20and%20Redistribution/) | Areas, ABR, ASBR, LSA 3/4/5, external type 1 and 2, default route | CHR | 🟡 Planned | traced |
| 14 | [OSPF Stub, NSSA, Virtual Link and Filters](LAB-14%20OSPF%20Stub%2C%20NSSA%2C%20Virtual%20Link%20and%20Filters/) | Area ranges, stub, totally stubby, NSSA, virtual link, NBMA, filters | CHR | 🟡 Planned | traced |

**Evidence:** `recorded` means screenshots and RouterOS exports from the actual lab run. `traced` means a written guide whose commands have not been run yet.

## 📋 MTCRE outline coverage

Mapping of the MTCRE training outline (MikroTik, last edited 10 July 2015) to the labs. The outline was written for RouterOS v6; each lab notes where RouterOS 7 does it differently.

| Module | Topic | Lab |
|---|---|---|
| 1. Static Routing | More specific routes | LAB-01 |
| | ECMP | LAB-02 |
| | Force gateway over a specific interface | LAB-02 |
| | Gateway reachability check and route distance | LAB-01, LAB-03 |
| | Routing mark and route policy (v7: routing tables and rules) | LAB-04 |
| | Recursive next-hop and scope/target-scope | LAB-05 |
| 2. Point-to-Point Addressing | Point-to-point address configuration | LAB-06 (also used in LAB-08, LAB-09) |
| 3. VPN | What a VPN is, VPN types, site-to-site tunnels | LAB-07 |
| | IPIP, EoIP | LAB-07 |
| | PPTP, L2TP | LAB-08 |
| | SSTP, PPPoE | LAB-09 |
| | VLAN and its usage, VLAN and managed switch, QinQ | LAB-10 |
| | VLAN and switch chip configuration on RouterBOARDs | LAB-11 |
| 4. OSPF | What OSPF is, Hello protocol, neighbor states, DR/BDR, cost and interface types, SPT calculation | LAB-12 |
| | LSA types, areas, router types, external route types | LAB-13 |
| | Stub, NSSA, area ranges, virtual links, NBMA and multicast, routing filters | LAB-14 |

## 🗺️ Topologies

The labs use four small GNS3 networks. Every CHR's `ether1` is a management port on the VirtualBox host-only network `192.168.56.0/24`.

| Labs | Network |
|---|---|
| 01–03 | Triangle R1–R2–R3, one LAN per router |
| 04–05 | Office router with two providers and a simulated internet router |
| 06 | Chain R1–R2–R3 with `/32` point-to-point links |
| 07–09 | HQ – ISP – BRANCH, tunnels between HQ and BRANCH |
| 10 | Router, CHR switch and PCs; separate provider network for QinQ |
| 11 | One hAP lite with a laptop |
| 12 | Four routers on one switch plus a direct link |
| 13–14 | Chain of five (then six) routers in areas 1, 0, 2 (and 3) |

```text
LAB-04/05                          LAB-13/14
          CHR-NET (test hosts)     Area 1    Area 0              Area 2     Area 3
          /          \             R1 ---- R2 ---- R3 ---- R4 ---- R5 ---- R6
   CHR-ISP-A      CHR-ISP-B                ABR     PC3     ABR     ASBR
          \          /
           CHR-EDGE -- PC1, PC2
```

## 🚀 How to follow a lab

1. Build the routers once with [LAB-00](LAB-00%20GNS3%20and%20VirtualBox%20Setup/). Then open the lab's ready-made GNS3 project from [`GNS3/`](GNS3/) (for example `GNS3/LAB-01-MTCRE/LAB-01-MTCRE.gns3`), or build the topology from the lab page.
2. Apply the configuration sections in order, with Safe Mode on (`Ctrl+X` in the terminal).
3. After each step, compare with the ✅ expected result.
4. Save evidence: screenshots named `<DEVICE> - <what it shows>.png` and an export per router (`/export file=LAB-XX-<DEVICE>`).

Start with LAB-00, then LAB-01. LAB-04 and LAB-05 share one network, LAB-07 to LAB-09 build on each other, and LAB-13 is the base for LAB-14.

## 🧰 Lab environment

| Tool | Role |
|---|---|
| **GNS3 2.2.61** | Topology design and node connections |
| **MikroTik CHR, RouterOS 7.23.8** | Virtual routers |
| **Oracle VirtualBox** | Runs the CHR virtual machines and the host-only management network |
| **WinBox 4** | Graphical RouterOS administration |
| **VPCS** | Simulated client PCs for ping and traceroute |
| **Wireshark** | Packet captures on GNS3 links (tunnels, OSPF hellos, VLAN tags) |
| **MikroTik hAP lite (RB941-2nD), RouterOS 7.25.2** | Real switch chip for LAB-11 |

## 🗂️ Repository structure

```text
LAB-12 OSPF Single Area/
├── README.md        # The lab guide, then the write-up after the run
├── Topology.png     # GNS3 topology (added after the run)
├── *.png            # Screenshots, named <device> - <what it shows>.png
└── LAB-12-R1.rsc    # RouterOS configuration export per router
```

## ⚠️ Limitations

- **Not run yet:** LAB-12 to LAB-14 are guides until their status changes to Completed. Some RouterOS 7 property names are marked "check on the router" where the manual pages did not confirm them.
- **Simulated internet:** provider and internet routers are CHRs with private or documentation addresses (RFC 5737); there is no real upstream.
- **CHR free licence:** about 1 Mbps per interface; the labs test reachability and path choice, not throughput.
- **One physical router:** only LAB-11 uses hardware. Trunks to a second hardware switch are not tested.
- **Published files:** exports are shared without passwords, PSKs or certificates' private keys; `.backup` files and the official outline PDF are not committed.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **MikroTik / RouterOS** | A maker of network devices / the operating system on them. |
| **MTCRE** | MikroTik Certified Routing Engineer, a course after MTCNA focused on routing. |
| **CHR** | Cloud Hosted Router: RouterOS running as a virtual machine. |
| **GNS3** | Software that simulates a network of routers and PCs on one computer. |
| **VPCS** | A very small simulated PC used for tests in GNS3. |
| **WinBox** | MikroTik's graphical tool for configuring a router. |
| **hAP lite** | A small physical MikroTik router with Wi-Fi and a 4-port switch chip. |
| **Static routing** | Routes typed in by hand. |
| **OSPF** | A routing protocol where routers share their links and compute paths themselves. |
| **VPN / tunnel** | A private connection carried across another network. |
| **VLAN** | A separate network sharing the same switches, identified by a number. |
| **ECMP** | Using several equal routes at once. |

## 📄 Disclaimer

This is an independent study project. It is not affiliated with or endorsed by MikroTik, and it contains no official MikroTik training material. The lab order follows MikroTik's public MTCRE training outline as a topic list; the outline itself is not included. All theory, topologies, configurations, and screenshots are my own. MikroTik, RouterOS, and MTCRE are trademarks of MikroTik.

## 🔗 Related

The MTCNA labs that come before this course: [MikroTik MTCNA Home Labs](https://github.com/DrBham/Mikrotik-HomeLabs-MTCNA) (separate repository).
