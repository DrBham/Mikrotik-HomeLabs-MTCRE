# LAB-10 — VLAN, Managed Switch and QinQ

**One cable carrying several separate networks: a router-on-a-stick with a CHR acting as managed switch, then a provider carrying a customer's VLANs inside its own tag (QinQ).**

**Status:** Planned · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.23.8, VPCS, WinBox, Wireshark · **Evidence:** traced (commands written from the RouterOS 7 manual, not run yet)
**Skills:** MTCRE Module 3: VLAN and its usage, VLAN and managed switch (bridge VLAN filtering), inter-VLAN routing, QinQ implementation

## 📝 Plain summary

A **VLAN** splits one physical switch into several separate networks; a small tag in each frame says which network it belongs to. Part A builds an office with two VLANs on one switch and one router that routes between them over a single cable. Part B plays a provider: it carries a customer's VLANs between two sites by adding its own outer tag, so the customer's tags pass through untouched. That double tagging is **QinQ**.

| Part | What is done | Expected result |
|---|---|---|
| A1 | CHR-SW with bridge VLAN filtering: trunk to the router, access ports for PCs | PC1 and PC3 (VLAN 10) ping each other; PC2 (VLAN 20) cannot reach them yet |
| A2 | CHR-R1 with VLAN interfaces on its trunk (router-on-a-stick) | PC1 ↔ PC2 works through R1, `ttl=63` |
| B1 | CE-A and CE-B use VLAN 10 and 20; PE1 and PE2 put them in service VLAN 100 | CE-A ↔ CE-B ping on both VLANs |
| B2 | Wireshark on the PE1–PE2 link | Outer tag `0x88a8` VLAN 100, inner tag `0x8100` VLAN 10 or 20 |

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
| CHR-SW | `ether2` | Trunk: VLAN 10 and 20 tagged |
| CHR-SW | `ether3`, `ether5` | Access VLAN 10 |
| CHR-SW | `ether4` | Access VLAN 20 |
| PC1 / PC3 | Ethernet | `192.168.110.10/24`, `192.168.110.30/24`, gateway `.1` |
| PC2 | Ethernet | `192.168.120.20/24`, gateway `.1` |
| CHR-CE-A / CE-B | `ether1` | `192.168.56.91/24` / `192.168.56.92/24` |
| CHR-CE-A / CE-B | `vlan10` on `ether2` | `10.10.10.1/24` / `10.10.10.2/24` |
| CHR-CE-A / CE-B | `vlan20` on `ether2` | `10.10.20.1/24` / `10.10.20.2/24` |
| CHR-PE1 / PE2 | `ether1` | `192.168.56.93/24` / `192.168.56.94/24` |
| CHR-PE1 / PE2 | `svlan100` on `ether3` | Service VLAN 100, bridged with `ether2` |

## 📚 Theory

### VLAN and tags

A **VLAN** (IEEE 802.1Q) is a separate Layer-2 network on shared switches. A 4-byte **tag** with a VLAN ID (1–4094) is added to each frame on links that carry several VLANs.

| Port type | Carries | Used for |
|---|---|---|
| **Access** | One VLAN, untagged | PCs, printers |
| **Trunk** | Several VLANs, tagged | Switch to switch, switch to router |
| **PVID** | VLAN given to untagged frames entering a port | Makes a port an access port |

### Usage

VLANs separate departments, guests, phones or management on the same hardware. Traffic between VLANs must go through a router or firewall, where it can be filtered.

### Managed switch in RouterOS 7

A **managed switch** understands VLANs. On a RouterOS bridge this is **bridge VLAN filtering**: ports get a PVID and `frame-types`, and the `/interface bridge vlan` table says which ports carry each VLAN tagged or untagged. On a CHR the CPU does all of it. On RouterBOARDs some switch chips can do it in hardware (LAB-11).

Turn `vlan-filtering=yes` on **last**: a mistake before that only stops one PC, a mistake after it can cut off management. Here management is on `ether1`, outside the bridge.

### Router-on-a-stick

One router port is a trunk; a **VLAN interface** per VLAN on that port holds the gateway address. The router routes between the VLAN interfaces.

### QinQ

**QinQ** (IEEE 802.1ad) puts a second tag in front of the customer's tag:

| Tag | Called | EtherType | Owner |
|---|---|---|---|
| Outer | S-tag (service) | `0x88a8` | Provider |
| Inner | C-tag (customer) | `0x8100` | Customer |

The provider sees only its S-VLAN and can carry up to 4094 customer VLANs per customer without coordinating IDs. In RouterOS 7, a VLAN interface with `use-service-tag=yes` uses the `0x88a8` S-tag. A bridge with VLAN filtering can do the same with `ether-type=0x88a8`. The manual's VLAN page also shows plain stacking (a VLAN interface on a VLAN interface, both `0x8100`).

### MTU with tags

Each tag adds 4 bytes to the frame. The interface **L2 MTU** must allow 1500 + 4 (one tag) or + 8 (QinQ) for full-size packets. Virtual NICs may not support that; the lab tests small and full-size pings separately.

## 🚀 Rebuild and verify

> Steps and expected results are `traced`: written from the RouterOS 7 manual, not yet run.

**You need:** Part A: two CHR, three VPCS, project [`GNS3/LAB-10-A-MTCRE/LAB-10-A-MTCRE.gns3`](../GNS3/LAB-10-A-MTCRE/LAB-10-A-MTCRE.gns3). Part B: four CHR, project [`GNS3/LAB-10-B-MTCRE/LAB-10-B-MTCRE.gns3`](../GNS3/LAB-10-B-MTCRE/LAB-10-B-MTCRE.gns3). Open one project at a time. A Wireshark capture on the PE1–PE2 link.

1. Apply section 1 on CHR-SW.
   ✅ `/interface bridge vlan print` lists VLAN 10 (tagged `ether2`, untagged `ether3,ether5`) and VLAN 20 (tagged `ether2`, untagged `ether4`).
2. Set the PCs (section 1) and ping PC1 → PC3, PC1 → PC2.
   ✅ PC1 → PC3 replies (same VLAN). PC1 → PC2 fails (no router yet).
3. Apply section 2 on CHR-R1.
   ✅ PC1 → PC2 replies with `ttl=63`.
4. Apply section 3 (part B) on all four routers.
   ✅ CE-A `/ping 10.10.10.2` and `/ping 10.10.20.2` reply.
5. Capture on the PE1–PE2 link and ping again.
   ✅ Frames show two VLAN headers: `802.1ad` ID 100, then `802.1Q` ID 10 or 20.
6. CE-A `/ping 10.10.10.2 size=1500 do-not-fragment`.
   ✅ Record whether it passes; failure points to the L2 MTU limit of the virtual NIC.

**Reset:** remove the bridges and VLAN interfaces, or delete the GNS3 projects.

## 🔧 Configuration

### 1. CHR-SW as managed switch

```routeros
/system identity set name=CHR-SW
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
```

```text
PC1> ip 192.168.110.10/24 192.168.110.1
PC2> ip 192.168.120.20/24 192.168.120.1
PC3> ip 192.168.110.30/24 192.168.110.1
PC1> ping 192.168.110.30
PC1> ping 192.168.120.20
```

### 2. CHR-R1 router-on-a-stick

```routeros
/system identity set name=CHR-R1
/ip address add address=192.168.56.101/24 interface=ether1
/interface vlan add name=vlan10 interface=ether2 vlan-id=10
/interface vlan add name=vlan20 interface=ether2 vlan-id=20
/ip address add address=192.168.110.1/24 interface=vlan10
/ip address add address=192.168.120.1/24 interface=vlan20

# Check
/interface vlan print
/ip route print
```

### 3. QinQ (part B)

```routeros
# CHR-CE-A (CE-B the same with .2 addresses and its own name)
/system identity set name=CHR-CE-A
/ip address add address=192.168.56.91/24 interface=ether1
/interface vlan add name=vlan10 interface=ether2 vlan-id=10
/interface vlan add name=vlan20 interface=ether2 vlan-id=20
/ip address add address=10.10.10.1/24 interface=vlan10
/ip address add address=10.10.20.1/24 interface=vlan20

# CHR-PE1 (PE2 the same with its own name and management address)
/system identity set name=CHR-PE1
/ip address add address=192.168.56.93/24 interface=ether1
/interface vlan add name=svlan100 interface=ether3 vlan-id=100 use-service-tag=yes
/interface bridge add name=br-cust100
/interface bridge port add bridge=br-cust100 interface=ether2 comment=CUSTOMER
/interface bridge port add bridge=br-cust100 interface=svlan100 comment=CORE-S-VLAN-100

# Check (CE-A)
/ping 10.10.10.2 count=3
/ping 10.10.20.2 count=3
/ping 10.10.10.2 size=1500 do-not-fragment count=3
```

The PE bridge has no VLAN filtering, so the customer's tagged frames from `ether2` pass unchanged into `svlan100`, which adds the outer S-tag on `ether3`.

Optional: check and raise the L2 MTU on the PE core link if full-size pings fail:

```routeros
/interface ethernet print detail where name=ether3
/interface ethernet set ether3 l2mtu=1508
```

## 📊 Results

To be filled after the lab run.

| Test | Expected | Recorded |
|---|---|---|
| PC1 → PC3 (same VLAN) | Replies, `ttl=64` | pending |
| PC1 → PC2 without router | Fails | pending |
| PC1 → PC2 through R1 | Replies, `ttl=63` | pending |
| CE-A → CE-B on VLAN 10 and 20 | Replies | pending |
| Wireshark PE1–PE2 | `802.1ad` 100 + `802.1Q` 10/20 | pending |
| Full-size ping over QinQ | To be recorded | pending |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Nothing passes after enabling `vlan-filtering` | VLAN missing from `/interface bridge vlan`, or wrong PVID | `/interface bridge vlan print`, `/interface bridge port print` |
| PC gets no reply from its gateway | Trunk port missing the VLAN as tagged | Add `tagged=ether2` for that VLAN |
| Lost access to the switch | Management port inside the filtered bridge | Keep management on `ether1` outside the bridge, or use Safe Mode |
| QinQ: CE ping fails | PE bridge missing a port, or `use-service-tag` differs between PEs | Same settings on both PEs |
| Small pings pass, full-size fail | L2 MTU too small for two tags | Raise `l2mtu` if the NIC allows; record the limit |

## ⚠️ Limitations

- All switching is done in software on CHR; hardware switch-chip VLANs are in LAB-11.
- VirtualBox network adapters may limit the L2 MTU, which affects full-size QinQ frames only.

## 💡 Lessons learned

To be written after the lab run.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **VLAN** | A separate network sharing the same switches, identified by a number. |
| **Tag** | 4 bytes in a frame that carry the VLAN ID. |
| **802.1Q / 802.1ad** | Standards for VLAN tags / for QinQ (double tags). |
| **Access / trunk port** | Carries one VLAN untagged / several VLANs tagged. |
| **PVID** | The VLAN a port gives to frames that arrive untagged. |
| **Bridge VLAN filtering** | RouterOS feature that makes a bridge a VLAN-aware switch. |
| **Router-on-a-stick** | One router port carrying several VLANs, routing between them. |
| **QinQ, S-tag, C-tag** | Double tagging; provider's outer tag; customer's inner tag. |
| **EtherType** | A field telling what follows in the frame (`0x8100`, `0x88a8`). |
| **L2 MTU** | Largest frame an interface carries, including tags. |
| **CE / PE** | Customer edge router / provider edge router. |

## 🗂️ Files

| File | Content |
|---|---|
| `Topology - Part A.png` | GNS3 topology of part A |
| `Topology - Part B.png` | GNS3 topology of part B |
| `LAB-10-SW.rsc`, `LAB-10-R1.rsc`, `LAB-10-PE1.rsc`, `LAB-10-CE-A.rsc` | Router exports (after the run) |

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-09](../LAB-09%20SSTP%20and%20PPPoE%20Links/) · Next: [LAB-11 — VLAN and Switch Chip on hAP lite](../LAB-11%20VLAN%20and%20Switch%20Chip%20on%20hAP%20lite/)
