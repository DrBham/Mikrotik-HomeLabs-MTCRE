# LAB-09 — SSTP and PPPoE Links

**A certificate-checked SSTP tunnel between the offices, plus a PPPoE "private line" that becomes the preferred path with SSTP as backup.**

**Status:** Planned · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.23.8, VPCS, WinBox, Wireshark · **Evidence:** traced (commands written from the RouterOS 7 manual, not run yet)
**Skills:** MTCRE Module 3: SSTP with a private CA and certificate verification, PPPoE as a router-to-router link, MTU and MSS, tunnel failover with distance

## 📝 Plain summary

**SSTP** hides a VPN inside the same kind of encrypted connection a web browser uses (TLS on port 443), so it passes most firewalls. To be safe, the branch must check it is really talking to the head office: this lab creates a small certificate authority on HQ and makes BRANCH verify HQ's certificate. Then a direct cable between the offices is turned into a **PPPoE** link, like a leased line from a provider, and becomes the main path with SSTP as backup.

| Part | What is done | Expected result |
|---|---|---|
| A | CA and server certificate on HQ; SSTP server | `/certificate print` shows `LAB-CA` and `HQ-SSTP` with flags `K` and `T` |
| B | SSTP client on BRANCH, first without verification, then with the CA imported | Connects both times; with a wrong `connect-to` name it refuses once verification is on |
| C | PPPoE server on HQ `ether4`, client on BRANCH `ether4` | PPPoE link up; MTU 1480 or lower; MSS clamped |
| D | Routes: PPPoE distance 1, SSTP distance 2 | PC1 → PC2 goes over PPPoE; disabling it moves traffic to SSTP |

## 🗺️ Topology

LAB-07/08 network plus one direct cable HQ `ether4` ↔ BRANCH `ether4` (PC3 and PC4 from LAB-07 are gone).

![LAB-09 GNS3 topology: CHR-HQ and CHR-BRANCH connect through CHR-ISP and also directly, ether4 to ether4](<Topology.png>)

SSTP (TCP 443) runs across CHR-ISP and uses `10.20.20.0`. PPPoE runs on the direct `ether4` cable and uses `10.20.30.0`.

### Addressing

| Device | Item | Value |
|---|---|---|
| CHR-HQ | Public / LAN | `172.16.1.2/30` / `192.168.10.1/24` |
| CHR-BRANCH | Public / LAN | `172.16.2.2/30` / `192.168.20.1/24` |
| SSTP | HQ / BRANCH PPP address | `10.20.20.1` / `10.20.20.2` (LAB-08 profile and user `branch`) |
| SSTP | HQ binding / BRANCH client | `sstp-branch` / `sstp-to-hq` |
| PPPoE | HQ / BRANCH PPP address | `10.20.30.1` / `10.20.30.2` |
| PPPoE | User | `branch-line` / `<PPP_PASSWORD>` |
| PPPoE | HQ binding / BRANCH client | `pppoe-branch` / `pppoe-to-hq` |
| Certificates | CA / server | `LAB-CA` / `HQ-SSTP` (CN `172.16.1.2`) |

## 📚 Theory

### SSTP

SSTP carries PPP inside **TLS** over **TCP 443**. TLS gives encryption and proves the server's identity with a **certificate**. If the client does not check the certificate, anyone in the middle can pretend to be the server; the encryption then protects nothing.

### Certificates in short

| Item | Role |
|---|---|
| **CA** (certificate authority) | Signs other certificates; clients trust the CA |
| **Server certificate** | Says "I am `172.16.1.2`", signed by the CA, has a private key on HQ |
| **Trust** | BRANCH imports only the CA certificate (no private key) and trusts it |

RouterOS flags: `K` private key present, `T` trusted, `A` authority (CA).

### PPPoE between routers

PPPoE runs PPP directly over Ethernet, with a discovery step instead of an IP address to dial. On a direct cable it gives login, `/32` addressing (LAB-06) and a clear up/down state. Providers use the same mechanism for customer links.

### MTU and MSS

PPPoE adds 8 bytes, so the link MTU is at most 1492; RouterOS defaults the PPPoE client and server `max-mtu` to 1480. TCP connections agree on a **MSS** (largest data per segment). If the MSS is too large for the tunnel, big packets get dropped. The PPP profile option `change-tcp-mss=yes` rewrites the MSS in passing connections to fit.

### Preferred and backup tunnel

Two routes to the same LAN with distances 1 and 2 work like LAB-01's floating route. PPP interfaces go down when the session ends, so the route over a dead tunnel becomes inactive by itself; no `check-gateway` is needed.

## 🚀 Rebuild and verify

> Steps and expected results are `traced`: written from the RouterOS 7 manual, not yet run.

**You need:** the LAB-08 setup (profile `S2S-PROFILE`, user `branch`), the GNS3 canvas [`GNS3/LAB-09-MTCRE/LAB-09-MTCRE.gns3`](../GNS3/LAB-09-MTCRE/LAB-09-MTCRE.gns3), which already has the extra `ether4` cable, and WinBox to move one file between routers.

1. Disable the LAB-08 L2TP client and server. Apply section 1 on HQ.
   ✅ `/certificate print` shows `LAB-CA` with `KAT` and `HQ-SSTP` with `KI` or `K`.
2. Apply section 2 (SSTP server and client without verification).
   ✅ `/ppp active print` on HQ shows `branch`, service `sstp`.
3. Apply section 3 (export CA, import on BRANCH, verify on).
   ✅ Client reconnects with verification on.
4. Apply section 4 (PPPoE).
   ✅ `/interface pppoe-client monitor pppoe-to-hq once` shows `connected` and MTU 1480.
5. Apply section 5 (routes). Trace from PC1 to PC2, then disable the PPPoE client and trace again.
   ✅ First trace via `10.20.30.2`, second via `10.20.20.2`.
6. Run the negative certificate test at the end of section 5.
   ✅ SSTP to `10.20.30.1` is refused with a certificate error.

**Reset:** remove the certificates, PPPoE and SSTP entries by comment `LAB09`.

## 🔧 Configuration

### 1. CA and server certificate (HQ)

```routeros
/certificate add name=LAB-CA common-name=LAB-CA key-usage=key-cert-sign,crl-sign days-valid=365
/certificate sign LAB-CA
/certificate add name=HQ-SSTP common-name=172.16.1.2 subject-alt-name=IP:172.16.1.2 \
    key-usage=tls-server days-valid=365
/certificate sign HQ-SSTP ca=LAB-CA
/certificate print
```

Signing can take a few seconds on a CHR; wait until `print` shows the flags.

### 2. SSTP server and client

```routeros
# CHR-HQ
/interface l2tp-server server set enabled=no
/interface sstp-server server set enabled=yes certificate=HQ-SSTP default-profile=S2S-PROFILE
/interface sstp-server add name=sstp-branch user=branch comment=LAB09

# CHR-BRANCH
/interface l2tp-client disable l2tp-to-hq
/interface sstp-client add name=sstp-to-hq connect-to=172.16.1.2 user=branch \
    password=<PPP_PASSWORD> verify-server-certificate=no disabled=no comment=LAB09

# Check (HQ)
/ppp active print
```

### 3. Verify the server certificate (BRANCH)

```routeros
# CHR-HQ: export only the CA certificate (no key)
/certificate export-certificate LAB-CA
/file print where name~"cert_export"
```

In WinBox, open **Files** on HQ, drag `cert_export_LAB-CA.crt` to the laptop, then drag it into **Files** on BRANCH.

```routeros
# CHR-BRANCH
/certificate import file-name=cert_export_LAB-CA.crt passphrase=""
/certificate print
/interface sstp-client set sstp-to-hq verify-server-certificate=yes \
    verify-server-address-from-certificate=yes
/ppp active print
```

The negative test (an address the certificate does not name) needs the PPPoE link, so it comes at the end of section 5.

### 4. PPPoE link on the direct cable

```routeros
# CHR-HQ
/ppp profile add name=PPPOE-LINK local-address=10.20.30.1 change-tcp-mss=yes use-encryption=no comment=LAB09
/ppp secret add name=branch-line password=<PPP_PASSWORD> service=pppoe profile=PPPOE-LINK \
    remote-address=10.20.30.2 comment=LAB09
/interface pppoe-server server add service-name=LAB-LINE interface=ether4 \
    default-profile=PPPOE-LINK one-session-per-host=yes disabled=no
/interface pppoe-server add name=pppoe-branch user=branch-line comment=LAB09

# CHR-BRANCH
/interface pppoe-client add name=pppoe-to-hq interface=ether4 service-name=LAB-LINE \
    user=branch-line password=<PPP_PASSWORD> add-default-route=no disabled=no comment=LAB09

# Check
/interface pppoe-client monitor pppoe-to-hq once
```

### 5. PPPoE preferred, SSTP backup

```routeros
# CHR-HQ
/ip route disable [find comment~"LAB08"]
/ip route add dst-address=192.168.20.0/24 gateway=pppoe-branch distance=1 comment=LAB09-via-PPPoE
/ip route add dst-address=192.168.20.0/24 gateway=sstp-branch distance=2 comment=LAB09-via-SSTP

# CHR-BRANCH
/ip route disable [find comment~"LAB08"]
/ip route add dst-address=192.168.10.0/24 gateway=pppoe-to-hq distance=1 comment=LAB09-via-PPPoE
/ip route add dst-address=192.168.10.0/24 gateway=sstp-to-hq distance=2 comment=LAB09-via-SSTP

# Failover test (BRANCH)
/interface pppoe-client disable pppoe-to-hq
/ip route print where dst-address=192.168.10.0/24
/interface pppoe-client enable pppoe-to-hq
```

```text
PC1> trace 192.168.20.10
```

Negative certificate test: HQ also answers SSTP on its PPPoE address `10.20.30.1`, but the certificate names only `172.16.1.2`.

```routeros
# CHR-BRANCH
/interface sstp-client set sstp-to-hq connect-to=10.20.30.1
/log print where topics~"sstp"
/interface sstp-client set sstp-to-hq connect-to=172.16.1.2
```

Expected: the connection is refused with a certificate verification error.

## 📊 Results

To be filled after the lab run.

| Test | Expected | Recorded |
|---|---|---|
| Certificates on HQ | `LAB-CA` `KAT`, `HQ-SSTP` signed | pending |
| SSTP with verification | Connected | pending |
| SSTP to a name not in the certificate | Refused, certificate error in log | pending |
| PPPoE monitor | `connected`, MTU 1480 | pending |
| PC1 trace, both links up | Via `10.20.30.2` | pending |
| PC1 trace, PPPoE down | Via `10.20.20.2` | pending |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| SSTP `connecting` forever | Server has no certificate or it is not signed | `/certificate print`; server `certificate=HQ-SSTP` |
| Fails only with verification on | CA not imported or not trusted on BRANCH | `/certificate print` shows `T` on `LAB-CA` |
| Fails with address verification | `connect-to` differs from the certificate's CN/SAN | Use `172.16.1.2` |
| PPPoE client never finds the server | `service-name` differs, or server on the wrong port | Same `service-name`; server on `ether4` |
| Large transfers stall over PPPoE | MSS not clamped | `change-tcp-mss=yes` in the profile |

## ⚠️ Limitations

- The CA lives on HQ itself; a real deployment keeps the CA key elsewhere.
- Certificates use an IP address as the name; real ones usually use a DNS name.
- Failover is tested by disabling the client, not by pulling the cable.

## 💡 Lessons learned

To be written after the lab run.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **SSTP** | A PPP tunnel inside TLS on TCP port 443. |
| **TLS** | The encryption web browsers use (HTTPS). |
| **Certificate** | A signed file that proves a server's identity. |
| **CA** | Certificate authority: the signer that clients trust. |
| **CN / SAN** | The name fields inside a certificate. |
| **PPPoE** | PPP directly over Ethernet. |
| **Service name** | The PPPoE label a client looks for when discovering servers. |
| **MTU / MSS** | Largest packet on a link / largest TCP data block in one packet. |
| **MSS clamping** | Rewriting the MSS so packets fit the tunnel. |
| **Floating route** | A backup route with a higher distance. |

## 🗂️ Files

| File | Content |
|---|---|
| `Topology.png` | GNS3 topology |
| `LAB-09-HQ.rsc`, `LAB-09-BRANCH.rsc` | Router exports, secrets removed (after the run) |

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-08](../LAB-08%20PPTP%20and%20L2TP%20Site-to-Site/) · Next: [LAB-10 — VLAN, Managed Switch and QinQ](../LAB-10%20VLAN%2C%20Managed%20Switch%20and%20QinQ/)
