# LAB-09 — SSTP and PPPoE Links

**A certificate-checked SSTP tunnel between two offices, plus a PPPoE "private line" that becomes the preferred path, with SSTP as the backup.**

**Status:** Completed · **Platform:** GNS3 2.2.61, MikroTik CHR RouterOS 7.23.8, VPCS, WinBox 4, Wireshark · **Evidence:** recorded (2026-12-25): every part below was run and captured
**Skills:** MTCRE Module 3: SSTP with a private CA and certificate verification, PPPoE as a router-to-router link, MTU and MSS, tunnel failover with distance

## 📝 Plain summary

**SSTP** hides a VPN inside the kind of encrypted connection a web browser uses (TLS on port 443), so it passes most firewalls. To be safe, the branch office must check that it is really talking to the head office. This lab builds a small certificate authority on the head office router (HQ) and makes the branch router (BRANCH) verify HQ's certificate. Then a direct cable between the offices becomes a **PPPoE** link, like a leased line from a provider. It is the main path, and SSTP takes over when it goes down.

| Part | What is done | Recorded result |
|---|---|---|
| A | CA and server certificate on HQ; SSTP server | `LAB-CA` has flags `KAT`, `HQ-SSTP` has `KI` |
| B | SSTP client on BRANCH, first without certificate verification, then with it | Connects both times; Wireshark shows only TLS on port 443 |
| C | PPPoE server on HQ `ether4`, client on BRANCH `ether4` | Link up with MTU 1492; 1492 bytes pass, 1493 do not |
| D | Routes: PPPoE distance 1, SSTP distance 2 | Traffic uses PPPoE, moves to SSTP and comes back; a wrong server address is refused |

## 🗺️ Topology

![LAB-09 GNS3 topology: CHR-HQ and CHR-BRANCH connect through CHR-ISP and also directly, ether4 to ether4](<Topology.png>)

The LAB-07/08 network plus one direct cable, HQ `ether4` to BRANCH `ether4`. SSTP runs across CHR-ISP; PPPoE runs on the direct cable.

### Addressing

| Device | Item | Value |
|---|---|---|
| CHR-HQ | `ether1` management / `ether2` public / `ether3` LAN | `192.168.56.101/24` / `172.16.1.2/30` / `192.168.10.1/24` |
| CHR-ISP | `ether1` / `ether2` / `ether3` | `192.168.56.102/24` / `172.16.1.1/30` / `172.16.2.1/30` |
| CHR-BRANCH | `ether1` management / `ether2` public / `ether3` LAN | `192.168.56.103/24` / `172.16.2.2/30` / `192.168.20.1/24` |
| HQ and BRANCH | `ether4`, direct cable | No IP address; PPPoE does not need one |
| SSTP | HQ / BRANCH tunnel address | `10.20.20.1` / `10.20.20.2` |
| SSTP | HQ binding / BRANCH client / user | `sstp-branch` / `sstp-to-hq` / `branch` |
| PPPoE | HQ / BRANCH tunnel address | `10.20.30.1` / `10.20.30.2` |
| PPPoE | HQ binding / BRANCH client / user | `pppoe-branch` / `pppoe-to-hq` / `branch-line` |
| PPPoE | Service name | `LAB-LINE` |
| Certificates | CA / server | `LAB-CA` / `HQ-SSTP`, issued for `172.16.1.2` |
| PC1 / PC2 | Ethernet | `192.168.10.10/24` gw `.1` / `192.168.20.10/24` gw `.1` |

`172.16.x.x` plays the role of public addresses here. Both users have the password `<PPP_PASSWORD>`: use your own value for each.

## 📚 Theory

The ideas each step needs are explained inside that step in [Rebuild and verify](#-rebuild-and-verify). This section holds the overview and the reference tables.

### Two PPP links, two carriers

**PPP** (Point-to-Point Protocol) sets up a link between two ends: it checks the login and hands out addresses. Something has to carry it, and that carrier is the difference between the two links:

| | SSTP | PPPoE |
|---|---|---|
| Carried by | TLS over TCP port 443 | Ethernet frames, no IP underneath |
| Can cross the internet | Yes | No, both ends must share one Ethernet network |
| Finds the server by | IP address or name | Broadcast on the cable, by service name |
| Proves who the server is | Certificate | Nothing in this lab |
| Encryption | TLS | None in this lab |
| Interface MTU in this lab | 1500 | 1492 |

### Certificates in short

| Item | Role |
|---|---|
| **CA** (certificate authority) | Signs other certificates. Here: `LAB-CA`, on HQ |
| **Server certificate** | Says "I am `172.16.1.2`" and is signed by the CA. Here: `HQ-SSTP` |
| **Private key** | The secret half of a certificate. It stays on HQ and proves that HQ owns the certificate |
| **CN / SAN** | Common Name / Subject Alternative Name: the names or addresses the certificate is valid for |
| **Trust** | BRANCH imports the CA certificate only, without a key, and then accepts what that CA has signed |

### Flags and symbols in the screenshots

| Text | Where | Meaning |
|---|---|---|
| `K` | Certificates | The private key is on this router |
| `A` | Certificates | Authority: this certificate can sign others |
| `T` | Certificates | Trusted |
| `I` | Certificates | Issued: signed by a CA on this router |
| `IP:172.16.1.2` | Certificates, Subject Alt. Name | The certificate is valid for this IP address |
| `akid`, `skid`, `fingerprint` | Certificate detail | Identifiers of the signing key, the certificate's own key, and the whole certificate (covered) |
| `R` | Interfaces | Running: the link is up |
| `X`, `XS` | Interfaces, Routes | Disabled; `S` = static for a route, slave (bridge port) for the EoIP interface |
| `I`, `IX` | Bridge → Ports | Inactive port / inactive and disabled |
| `L` | Active Connections | Local: the user was checked in this router's own Secrets list |
| Caller ID | Active Connections | Where the client calls from: a public IP address for SSTP, a MAC address for PPPoE (covered) |
| Encoding `AES256-CBC` | Active Connections | The TLS encryption in use. Empty for PPPoE: no encryption |
| `DAC` | Routes | Dynamic, active, connected: made by the router from its own address |
| `AS` | Routes | Active, static: typed by hand and in use |
| `S`, blue line | Routes | Static and usable, but another route with a lower distance is in use |
| `USI` | Routes | Unreachable, static, inactive: the gateway interface is down |
| `unknown` | Immediate Gateway | Placeholder in the route window while the gateway is not looked up yet |
| Red text about PPTP | Interface list | RouterOS warns that PPTP, left over from LAB-08, is unsafe |
| `ttl=62` | PC ping | Two routers on the way back: the PC starts at 64 and each router takes 1 |
| `ICMP type:3, code:3` | PC trace | "Port unreachable" from the destination: the normal end of a VPCS trace |

## 🚀 Rebuild and verify

> Run on 2026-12-25 and captured in the screenshots shown (`recorded`). The steps use WinBox, with the terminal for the server certificate; the same settings as commands are in [Configuration](#-configuration). Passwords, MAC addresses and certificate identifiers are covered in the screenshots.

**You need:** the finished [LAB-08](../LAB-08%20PPTP%20and%20L2TP%20Site-to-Site/) configuration (this lab reuses its PPP profile `S2S-PROFILE` and user `branch`), the GNS3 canvas [`GNS3/LAB-09-MTCRE/LAB-09-MTCRE.gns3`](../GNS3/LAB-09-MTCRE/LAB-09-MTCRE.gns3), which already has the extra `ether4` cable, WinBox, and Wireshark.

### Before you start

**Save a restore point** on each router, in New Terminal. Change the name for `CHR-ISP` and `CHR-BRANCH`. The backup is what the reset loads; the export is the readable copy.

```routeros
/system backup save name=before-LAB-09-CHR-HQ
/export file=before-LAB-09-CHR-HQ
```

| CHR-HQ | CHR-ISP | CHR-BRANCH |
|---|---|---|
| ![CHR-HQ backup saved and export before-LAB-09-CHR-HQ](<HQ - Restore Point.png>) | ![CHR-ISP backup saved and export before-LAB-09-CHR-ISP](<ISP - Restore Point.png>) | ![CHR-BRANCH backup saved and export before-LAB-09-CHR-BRANCH](<BRANCH - Restore Point.png>) |

### Part A: certificates and the SSTP server

1. **Disable the older entries that would interfere.** Disable, do not remove: one click on **Enable** brings the older lab back.

   | Entry | Menu | Why |
   |---|---|---|
   | `l2tp-to-hq` (BRANCH) | PPP → Interface | Only one tunnel should carry the test |
   | `LAB08` route (both) | IP → Routes | Same destination as the new routes |
   | Bridge port `ether4` (both) | Bridge → Ports | PPPoE needs `ether4` for itself, not as a member of the LAB-07 bridge |
   | EoIP tunnel (both) | Interfaces | Belongs to the same LAB-07 bridge |

   ✅ Each entry turns grey with an `X`.

   | Entry | CHR-HQ | CHR-BRANCH |
   |---|---|---|
   | L2TP client | Not on this router | ![BRANCH PPP interfaces: l2tp-to-hq disabled, flag X](<BRANCH - L2TP Client Disabled.png>) |
   | Route | ![HQ routes: LAB08-BRANCH-LAN disabled, flag XS](<HQ - LAB-08 Route Disabled.png>) | ![BRANCH routes: LAB08-HQ-LAN disabled, flag XS](<BRANCH - LAB-08 Route Disabled.png>) |
   | Bridge port | ![HQ bridge ports: ether4 disabled, flag IX](<HQ - Bridge Port Disabled.png>) | ![BRANCH bridge ports: ether4 disabled, flag IX](<BRANCH - Bridge Port Disabled.png>) |
   | EoIP | ![HQ interfaces: eoip-to-branch disabled, ether4 running](<HQ - EoIP Disabled.png>) | ![BRANCH interfaces: eoip-to-hq disabled, ether4 running](<BRANCH - EoIP Disabled.png>) |

2. **Check the starting point.** On HQ: Tools → Ping to `172.16.2.2`. On PC1: `ping 192.168.20.10`.

   ✅ HQ reaches BRANCH's public address, 5 of 5. PC1 gets 5 timeouts, because no tunnel carries the office LANs yet.

   | HQ → BRANCH public address | PC1 → PC2 |
   |---|---|
   | ![HQ ping to 172.16.2.2: 5 of 5 received](<HQ - Ping BRANCH WAN.png>) | ![PC1 ping to 192.168.20.10: five timeouts](<PC1 - Ping PC2 Without Tunnel.png>) |

3. **Create the CA on HQ.** Anyone can make a certificate that says "I am HQ". It is worth something only when a party the client trusts has signed it. That party is the CA, and this lab makes its own. System → **Certificates** → **New**:

   | Tab | Field | Value | Why |
   |---|---|---|---|
   | General | Name, Common Name | `LAB-CA` | |
   | General | Key Size / Days Valid | `2048` / `365` | |
   | Key Usage | Only **key cert. sign** and **crl sign** | ticked | This key may sign certificates and revocation lists (CRL, the list of cancelled certificates), nothing else |

   Click **Apply**, then **Sign** on the right, leave **CA** empty, and click **Start**. With no CA chosen, the certificate signs itself: it is the top of the chain.

   ✅ Progress shows `done`, and the window shows `PRIVATE KEY`, `AUTHORITY`, `TRUSTED`.

   | General | Key Usage | Signed |
   |---|---|---|
   | ![HQ new certificate LAB-CA, key size 2048, 365 days](<HQ - CA Template.png>) | ![HQ LAB-CA key usage: only key cert. sign and crl sign ticked](<HQ - CA Key Usage.png>) | ![HQ Sign window for LAB-CA with progress done; flags private key, authority, trusted](<HQ - CA Signed.png>) |

4. **Create and sign the server certificate, in New Terminal on HQ.** `subject-alt-name` is the field that matters later: it must hold the exact address BRANCH will dial.

   ```routeros
   /certificate add name=HQ-SSTP common-name=172.16.1.2 subject-alt-name=IP:172.16.1.2 key-size=2048 days-valid=365 key-usage=digital-signature,key-encipherment,tls-server
   /certificate sign HQ-SSTP ca=LAB-CA
   ```

   `tls-server` allows the certificate to be used by a TLS server; `digital-signature` and `key-encipherment` allow the two operations TLS needs to set up its keys.

   ✅ `progress: done`. In the detail, check `K` and `I`, `subject-alt-name=IP:172.16.1.2`, `digest-algorithm=sha256` and `ca=LAB-CA`.

   ![HQ terminal: certificate sign HQ-SSTP ca=LAB-CA, progress done](<HQ - Server Certificate Signed.png>)

   ![HQ certificate detail: HQ-SSTP, flags K and I, sha256, SAN IP 172.16.1.2, key usage digital-signature, key-encipherment, tls-server, signed by LAB-CA; identifiers covered](<HQ - Server Certificate Detail.png>)

   ✅ The list shows `LAB-CA` with `KAT` and `HQ-SSTP` with `KI`.

   ![HQ certificate list: HQ-SSTP KI with SAN IP 172.16.1.2, LAB-CA KAT](<HQ - Certificates List.png>)

   **Why the terminal here:** in this run the WinBox **Sign** window refused `HQ-SSTP` with `Selection expected!`, although the certificate was selected. The terminal command signed it without a problem. The cause was not found in the manual.

   ![HQ WinBox Sign window for HQ-SSTP with the error: Error in Certificate - Selection expected](<HQ - Sign Dialog Error.png>)

5. **Turn on the SSTP server on HQ.** PPP → Interface → **SSTP Server**. Tick **Enabled**, Default Profile `S2S-PROFILE`, Authentication only `mschap2`, Certificate `HQ-SSTP`.

   ![HQ SSTP server enabled on port 443, profile S2S-PROFILE, mschap2, certificate HQ-SSTP](<HQ - SSTP Server.png>)

6. **Add the server binding.** A binding gives this caller a fixed interface name, so a route can point at it. PPP → Interface → **New** → **SSTP Server Binding**: Name `sstp-branch`, User `branch`, Comment `LAB09`.

   ![HQ SSTP server binding sstp-branch for user branch](<HQ - SSTP Server Binding.png>)

### Part B: the SSTP client, without and with verification

**How SSTP works.** BRANCH opens a TCP connection to port 443 and starts TLS, as a browser does for an `https://` page. HQ sends its certificate, both sides agree on keys, and PPP then runs inside:

```text
[ IP 172.16.2.2 → 172.16.1.2 | TCP 443 | TLS ███ SSTP | PPP | private packet ███ ]
```

TLS always encrypts. Whether BRANCH also **checks** the certificate is a separate setting. Without the check, someone in the middle can answer in HQ's place, and BRANCH would build a well-encrypted tunnel to the wrong router.

1. **Start a capture** in GNS3 on the CHR-ISP ↔ CHR-HQ link, with the filter `tcp.port == 443`: only packets to or from the SSTP port. Save it as `ISP-HQ Link - SSTP Capture.pcapng`.

2. **Dial from BRANCH without verification.** PPP → Interface → **New** → **SSTP Client**.

   | Tab | Field | Value |
   |---|---|---|
   | General | Name / Comment | `sstp-to-hq` / `LAB09` |
   | Dial Out | Connect To / Port | `172.16.1.2` / `443` |
   | Dial Out | Verify Server Certificate | Not ticked, for now |
   | Dial Out | User / Password | `branch` / `<PPP_PASSWORD>` |
   | Dial Out | Profile | `default-encryption` |
   | Dial Out | Allow | Only `mschap2` |

   | General | Dial Out, top | Dial Out, bottom |
   |---|---|---|
   | ![BRANCH SSTP client sstp-to-hq, General tab, Max MTU 1500](<BRANCH - SSTP Client.png>) | ![BRANCH SSTP client dialling 172.16.1.2 port 443, Verify Server Certificate not ticked](<BRANCH - SSTP Client Dial Out.png>) | ![BRANCH SSTP client login: user branch, password covered, profile default-encryption, only mschap2 allowed](<BRANCH - SSTP Client Login.png>) |

   ✅ `sstp-to-hq` shows `R`, MTU 1500, and BRANCH can ping `10.20.20.1`, 5 of 5.

   | Interface | Ping through the tunnel |
   |---|---|
   | ![BRANCH sstp-to-hq running, MTU 1500](<BRANCH - SSTP Running.png>) | ![BRANCH ping to 10.20.20.1: 5 of 5 received](<BRANCH - Ping HQ over SSTP.png>) |

   ✅ On HQ, PPP → Active Connections lists `branch` with service `sstp` and encoding `AES256-CBC`.

   ![HQ active connection: branch, service sstp, caller ID 172.16.2.2, AES256-CBC, address 10.20.20.2](<HQ - SSTP Active Connection.png>)

3. **Read the capture.** Stop it and look at the start of the call.

   | Packets | Meaning |
   |---|---|
   | `SYN`, `SYN, ACK`, `ACK` | TCP opens the connection |
   | `Client Hello` / `Server Hello` | The two sides choose TLS version and encryption |
   | `Certificate` | HQ sends `HQ-SSTP`; this is what BRANCH can check |
   | `Client Key Exchange`, `Change Cipher Spec` | Keys are agreed; from here on everything is encrypted |
   | `Application Data` | SSTP, PPP, the login and the traffic, all unreadable |

   ![Wireshark, filter tcp.port == 443: TCP handshake, Client Hello, Server Hello, Certificate, key exchange, then Application Data](<Wireshark - SSTP TLS Handshake.png>)

   ✅ Each ping is a 183-byte `Application Data` packet. No login name, tunnel address or ICMP can be read.

   ![Wireshark: pings through SSTP appear only as 183-byte TLS Application Data packets](<Wireshark - SSTP Application Data.png>)

4. **Copy the CA certificate to BRANCH.** On HQ open `LAB-CA` and click **Export**: Type `PEM` (a text format for certificates), Export Passphrase empty. Without a passphrase RouterOS exports the certificate only, never the private key. In **Files**, download `cert_export_LAB-CA.crt` to the PC, then upload it in **Files** on BRANCH.

   ![HQ export window for LAB-CA, type PEM, no passphrase](<HQ - CA Export.png>)

   ![HQ file list entry cert_export_LAB-CA.crt, 1066 bytes](<HQ - CA File.png>)

   ![BRANCH file list with cert_export_LAB-CA.crt, 1066 bytes](<BRANCH - CA File.png>)

5. **Import it on BRANCH.** System → Certificates → **Import**, File Name `cert_export_LAB-CA.crt`, no passphrase.

   ✅ The entry has the flag `T` only: trusted, and no `K`, because the key stayed on HQ.

   ![BRANCH certificate list: imported LAB-CA certificate with flag T](<BRANCH - CA Imported.png>)

6. **Turn verification on.** On BRANCH open `sstp-to-hq` → **Dial Out** and tick **Verify Server Certificate**. The box below it is already ticked. They check two things:

   | Setting | Question it answers |
   |---|---|
   | Verify Server Certificate | Was this certificate signed by a CA I trust? |
   | Verify Server Address From Certificate | Was it issued for the address I dialled? |

   Click **OK**, then **Disable** and **Enable** the client, so that it dials again under the new rule.

   ✅ `sstp-to-hq` returns to `R`: HQ passed both checks.

   | Setting | After dialling again |
   |---|---|
   | ![BRANCH SSTP client with Verify Server Certificate and Verify Server Address From Certificate ticked](<BRANCH - SSTP Verify On.png>) | ![BRANCH sstp-to-hq running again with verification on](<BRANCH - SSTP Running Verified.png>) |

### Part C: PPPoE on the direct cable

**How PPPoE works.** The client has no address to dial, so it shouts on the cable and a server answers. This is the **discovery** stage, four packets:

| Packet | Sent by | Meaning |
|---|---|---|
| PADI (Initiation) | BRANCH, to everyone | "Is there a server for `LAB-LINE`?" |
| PADO (Offer) | HQ | "Yes, I am `CHR-HQ`" |
| PADR (Request) | BRANCH | "I want a session with you" |
| PADS (Session confirmation) | HQ | "Here is your session number" |

After that, PPP runs as usual: link rules (LCP), login (CHAP), addresses (IPCP).

**Why the MTU is 1492.** An Ethernet frame carries 1500 bytes. PPPoE takes 6 of them and PPP takes 2, which leaves 1492 for the IP packet. The **MSS** is the largest piece of data TCP puts in one packet. **Change TCP MSS** lowers it for connections through the tunnel, so TCP never builds packets that are too big for it.

1. **Create a PPP profile on HQ.** PPP → Profiles → **New**: Name `PPPOE-LINK`, Local Address `10.20.30.1`, Change TCP MSS `yes`, Comment `LAB09`. On **Protocols**: Use Encryption `no`, so that the capture shows what PPPoE itself protects.

   | General, top | General, bottom | Protocols |
   |---|---|---|
   | ![HQ PPP profile PPPOE-LINK with local address 10.20.30.1](<HQ - PPPoE Profile.png>) | ![HQ PPP profile: Change TCP MSS yes](<HQ - PPPoE Profile MSS.png>) | ![HQ PPP profile, Protocols tab: Use Encryption no](<HQ - PPPoE Profile Encryption.png>) |

2. **Create the user on HQ.** PPP → Secrets → **New**: Name `branch-line`, Password `<PPP_PASSWORD>`, Service `pppoe`, Profile `PPPOE-LINK`, Remote Address `10.20.30.2`. "Remote" is seen from HQ: it is the address BRANCH gets.

   ![HQ PPP secret branch-line, service pppoe, profile PPPOE-LINK, remote address 10.20.30.2, password covered](<HQ - PPPoE Secret.png>)

3. **Create the PPPoE server on HQ.** PPP → **PPPoE Servers** → **New**: Service Name `LAB-LINE`, Interface `ether4`, Default Profile `PPPOE-LINK`, tick **One Session Per Host** (a client that dials again replaces its old session), Authentication only `mschap2`.

   ![HQ PPPoE server LAB-LINE on ether4, profile PPPOE-LINK, one session per host, mschap2](<HQ - PPPoE Server.png>)

4. **Add the server binding on HQ.** PPP → Interface → **New** → **PPPoE Server Binding**: Name `pppoe-branch`, User `branch-line`, **Service `LAB-LINE`**, Comment `LAB09`. Unlike the SSTP binding, this one also needs the service name, the same as on the server.

   ![HQ PPPoE server binding pppoe-branch, user branch-line, service LAB-LINE](<HQ - PPPoE Server Binding.png>)

5. **Start a capture** on the CHR-HQ ↔ CHR-BRANCH link, with the filter `pppoed || pppoes`: PPPoE discovery or PPPoE session packets. Save it as `HQ-BRANCH Link - PPPoE Capture.pcapng`.

6. **Dial from BRANCH.** PPP → Interface → **New** → **PPPoE Client**. General: Name `pppoe-to-hq`, Interfaces `ether4`, Comment `LAB09`. Dial Out: Service `LAB-LINE`, User `branch-line`, the password, Allow only `mschap2`. Untick **Add Default Route**: this link leads to the other office, not to the internet.

   | General | Dial Out |
   |---|---|
   | ![BRANCH PPPoE client pppoe-to-hq on ether4](<BRANCH - PPPoE Client.png>) | ![BRANCH PPPoE client: service LAB-LINE, user branch-line, password covered, no default route, only mschap2](<BRANCH - PPPoE Client Dial Out.png>) |

   ✅ Both clients on BRANCH show `R`, and on HQ `pppoe-branch` shows `R` with MTU 1492.

   | CHR-BRANCH | CHR-HQ |
   |---|---|
   | ![BRANCH interfaces: pppoe-to-hq running with MTU 1492 and sstp-to-hq running with MTU 1500](<BRANCH - SSTP and PPPoE Running.png>) | ![HQ interfaces: pppoe-branch running with MTU 1492 and sstp-branch running with MTU 1500](<HQ - PPPoE Binding Running.png>) |

   ✅ The client's Status tab shows MTU and MRU 1492 (MRU is the same limit for receiving), local `10.20.30.2`, remote `10.20.30.1`, and an empty Encoding.

   ![BRANCH PPPoE status: connected, MTU and MRU 1492, local 10.20.30.2, remote 10.20.30.1, encoding empty](<BRANCH - PPPoE Status.png>)

   ✅ HQ now has two callers at the same time.

   ![HQ active connections: branch over sstp with AES256-CBC and branch-line over pppoe without encoding, MAC covered](<HQ - Both Active Connections.png>)

7. **Read the capture.** ✅ The four discovery packets come first, then the PPP stages. The login name can be read.

   ![Wireshark, filter pppoed || pppoes: PADI, PADO, PADR, PADS, then LCP, CHAP and IPCP; MAC addresses and login values covered](<Wireshark - PPPoE Discovery.png>)

8. **Test the link and its MTU.** On BRANCH: Tools → Ping to `10.20.30.1`. Then on **Advanced** set Packet Size `1492`, tick **Dont Fragment** (forbid routers to cut the packet), and repeat with `1493`.

   ✅ The normal ping and 1492 bytes: 5 of 5. With 1493 bytes nothing passes: `packet too large and cannot be fragmented`.

   | Normal | 1492 bytes | 1493 bytes |
   |---|---|---|
   | ![BRANCH ping to 10.20.30.1: 5 of 5 received](<BRANCH - Ping HQ over PPPoE.png>) | ![BRANCH ping with 1492 bytes and Dont Fragment: 5 of 5 received](<BRANCH - Ping 1492 Bytes.png>) | ![BRANCH ping with 1493 bytes and Dont Fragment: packet too large and cannot be fragmented](<BRANCH - Ping 1493 Bytes.png>) |

   ✅ With the filter `icmp`, the same capture shows these pings in clear, which never happened with SSTP. A normal ping is 78 bytes on the cable: 56 of ping, 2 of PPP, 6 of PPPoE and 14 of Ethernet.

   ![Wireshark, filter icmp: readable pings between 10.20.30.2 and 10.20.30.1, 78 bytes each](<Wireshark - PPPoE Ping.png>)

   ✅ The 1492-byte ping is 1514 bytes on the cable: 1492 plus the same 22. That is a full Ethernet frame (1500 plus the 14-byte header), so not one byte more fits.

   ![Wireshark, filter icmp: pings of 1492 bytes between 10.20.30.2 and 10.20.30.1, 1514 bytes each on the cable](<Wireshark - PPPoE Ping 1492 Bytes.png>)

### Part D: main path, backup path, and a wrong certificate name

**How the failover works.** Both routers get two routes to the same LAN. The lower **distance** wins, and the other route waits. When a PPP session ends, its interface goes down and the route through it becomes inactive, so the waiting route takes over. No `check-gateway` is needed, unlike LAB-03.

1. **Add the routes.** IP → Routes → **New**, two on each router:

   | Router | Dst. Address | Gateway | Distance | Comment |
   |---|---|---|---|---|
   | CHR-HQ | `192.168.20.0/24` | `pppoe-branch` | `1` | `LAB09-via-PPPoE` |
   | CHR-HQ | `192.168.20.0/24` | `sstp-branch` | `2` | `LAB09-via-SSTP` |
   | CHR-BRANCH | `192.168.10.0/24` | `pppoe-to-hq` | `1` | `LAB09-via-PPPoE` |
   | CHR-BRANCH | `192.168.10.0/24` | `sstp-to-hq` | `2` | `LAB09-via-SSTP` |

   | BRANCH, main route | BRANCH, backup route |
   |---|---|
   | ![BRANCH route 192.168.10.0/24 via pppoe-to-hq, distance 1](<BRANCH - Route via PPPoE.png>) | ![BRANCH route 192.168.10.0/24 via sstp-to-hq, distance 2](<BRANCH - Route via SSTP.png>) |

   ✅ On both routers the PPPoE route is `AS` and the SSTP route is `S`, without `A`.

   | CHR-HQ | CHR-BRANCH |
   |---|---|
   | ![HQ routes: 192.168.20.0/24 via pppoe-branch AS distance 1, via sstp-branch S distance 2](<HQ - Routes PPPoE Active.png>) | ![BRANCH routes: 192.168.10.0/24 via pppoe-to-hq AS distance 1, via sstp-to-hq S distance 2](<BRANCH - Routes PPPoE Active.png>) |

   > **Check the route table on both routers, not only the trace.** Hop 2 of a trace from PC1 is the address BRANCH uses to *answer*. It says how the reply leaves BRANCH, not how HQ sent the packet.

2. **Test the main path.** On PC1: `ping 192.168.20.10`, then `trace 192.168.20.10`.

   ✅ 5 replies with `ttl=62`; hop 2 is `10.20.30.2`, the PPPoE address.

   ![PC1 ping to PC2 with five replies, and trace through 192.168.10.1 and 10.20.30.2](<PC1 - Trace over PPPoE.png>)

3. **Take the main path down.** On BRANCH disable `pppoe-to-hq`, then trace again from PC1.

   ✅ The PPPoE route turns `USI`, the SSTP route turns `AS`, and hop 2 is now `10.20.20.2`, the SSTP address.

   | PPPoE client off | BRANCH routes |
   |---|---|
   | ![BRANCH pppoe-to-hq disabled, sstp-to-hq still running](<BRANCH - PPPoE Client Disabled.png>) | ![BRANCH routes with PPPoE down: via pppoe-to-hq USI, via sstp-to-hq AS distance 2](<BRANCH - Routes SSTP Active.png>) |

   ![PC1 trace to PC2 through 192.168.10.1 and 10.20.20.2](<PC1 - Trace over SSTP.png>)

4. **Bring it back.** Enable `pppoe-to-hq`, wait for `R`, and trace once more.

   ✅ Hop 2 is `10.20.30.2` again. Nobody edited a route.

   ![PC1 trace after PPPoE returns, through 192.168.10.1 and 10.20.30.2](<PC1 - Trace After Failback.png>)

5. **Prove that the certificate check works.** HQ also answers SSTP on its PPPoE address, `10.20.30.1`. It is the same router with the same certificate, but the certificate was issued for `172.16.1.2` only. On BRANCH open `sstp-to-hq` → Dial Out, set Connect To `10.20.30.1`, click OK, and open **Log**.

   ✅ BRANCH refuses the server and keeps retrying: `ssl: name verification failed for: "CN=172.16.1.2"`.

   | Wrong address | Log |
   |---|---|
   | ![BRANCH SSTP client dialling 10.20.30.1 with both verification boxes ticked](<BRANCH - SSTP Wrong Address.png>) | ![BRANCH log: ssl name verification failed for CN=172.16.1.2, repeated on every retry](<BRANCH - Certificate Error Log.png>) |

   Set Connect To back to `172.16.1.2`. ✅ `sstp-to-hq` returns to `R`.

### Export

In New Terminal on both routers, then copy the files out with WinBox → Files. The export leaves out passwords (RouterOS hides them unless `show-sensitive` is given) and does not contain certificates. The published copies have the `system id` line removed and the generated EoIP MAC addresses replaced with documentation addresses. CHR-ISP did not change in this lab, so its LAB-07 export still applies.

| CHR-HQ | CHR-BRANCH |
|---|---|
| ![CHR-HQ export LAB-09-CHR-HQ](<HQ - Export.png>) | ![CHR-BRANCH export LAB-09-CHR-BRANCH](<BRANCH - Export.png>) |

**Reset:** load the restore point on each router, for example `/system backup load name=before-LAB-09-CHR-HQ.backup`. To return to LAB-08 only, disable the entries with comment `LAB09`, then enable the LAB-08 route on both routers and `l2tp-to-hq` on BRANCH.

## 🔧 Configuration

The same settings as RouterOS commands, matching the exports. The signing command and the exports were typed in this run; the other commands are `traced`, because WinBox was used for those steps. Replace `<PPP_PASSWORD>` with your own values.

### 1. Disable the older entries

```routeros
# CHR-HQ
/ip route disable [find comment=LAB08-BRANCH-LAN]
/interface bridge port disable [find interface=ether4]
/interface eoip disable eoip-to-branch

# CHR-BRANCH
/interface l2tp-client disable l2tp-to-hq
/ip route disable [find comment=LAB08-HQ-LAN]
/interface bridge port disable [find interface=ether4]
/interface eoip disable eoip-to-hq
```

### 2. CA, server certificate and SSTP server (HQ)

```routeros
/certificate add name=LAB-CA common-name=LAB-CA key-size=2048 days-valid=365 \
    key-usage=key-cert-sign,crl-sign
/certificate sign LAB-CA
/certificate add name=HQ-SSTP common-name=172.16.1.2 subject-alt-name=IP:172.16.1.2 \
    key-size=2048 days-valid=365 key-usage=digital-signature,key-encipherment,tls-server
/certificate sign HQ-SSTP ca=LAB-CA
/certificate print

/interface sstp-server server set enabled=yes certificate=HQ-SSTP default-profile=S2S-PROFILE \
    authentication=mschap2
/interface sstp-server add name=sstp-branch user=branch comment=LAB09
```

### 3. SSTP client and verification

```routeros
# CHR-BRANCH: first without verification
/interface sstp-client add name=sstp-to-hq connect-to=172.16.1.2 user=branch \
    password=<PPP_PASSWORD> profile=default-encryption authentication=mschap2 \
    verify-server-certificate=no disabled=no comment=LAB09

# CHR-HQ: export the CA certificate, no passphrase, so no private key
/certificate export-certificate LAB-CA

# CHR-BRANCH: after copying cert_export_LAB-CA.crt over with WinBox
/certificate import file-name=cert_export_LAB-CA.crt passphrase=""
/interface sstp-client set sstp-to-hq verify-server-certificate=yes

# Check (HQ)
/ppp active print
```

### 4. PPPoE link

```routeros
# CHR-HQ
/ppp profile add name=PPPOE-LINK local-address=10.20.30.1 change-tcp-mss=yes \
    use-encryption=no comment=LAB09
/ppp secret add name=branch-line password=<PPP_PASSWORD> service=pppoe profile=PPPOE-LINK \
    remote-address=10.20.30.2 comment=LAB09
/interface pppoe-server server add service-name=LAB-LINE interface=ether4 \
    default-profile=PPPOE-LINK one-session-per-host=yes authentication=mschap2 disabled=no
/interface pppoe-server add name=pppoe-branch user=branch-line service=LAB-LINE comment=LAB09

# CHR-BRANCH
/interface pppoe-client add name=pppoe-to-hq interface=ether4 service-name=LAB-LINE \
    user=branch-line password=<PPP_PASSWORD> allow=mschap2 add-default-route=no \
    disabled=no comment=LAB09
/interface pppoe-client monitor pppoe-to-hq once
```

### 5. Main and backup routes

```routeros
# CHR-HQ
/ip route add dst-address=192.168.20.0/24 gateway=pppoe-branch distance=1 comment=LAB09-via-PPPoE
/ip route add dst-address=192.168.20.0/24 gateway=sstp-branch distance=2 comment=LAB09-via-SSTP

# CHR-BRANCH
/ip route add dst-address=192.168.10.0/24 gateway=pppoe-to-hq distance=1 comment=LAB09-via-PPPoE
/ip route add dst-address=192.168.10.0/24 gateway=sstp-to-hq distance=2 comment=LAB09-via-SSTP
```

## 📊 Results

Recorded on 2026-12-25.

| Test | Expected | Recorded |
|---|---|---|
| Part A: PC1 → PC2 without tunnel | Fails | ✅ 5 timeouts; HQ → `172.16.2.2` works, 5/5 |
| Part A: certificates on HQ | CA trusted, server certificate signed by it | ✅ `LAB-CA` `KAT`, `HQ-SSTP` `KI`, SAN `IP:172.16.1.2` |
| Part B: SSTP without verification | Connects | ✅ `R`, MTU 1500, ping 5/5, `AES256-CBC` |
| Part B: Wireshark | Only TLS on TCP 443 | ✅ Handshake, then `Application Data`; 183 bytes per ping |
| Part B: SSTP with verification | Connects | ✅ `R` after dialling again |
| Part C: PPPoE session | Up, MTU 1492 | ✅ MTU and MRU 1492, `10.20.30.2` ↔ `10.20.30.1` |
| Part C: largest packet | 1492 passes, 1493 fails | ✅ 5/5; then `packet too large and cannot be fragmented` |
| Part C: Wireshark | Discovery, then readable PPP | ✅ PADI, PADO, PADR, PADS; pings readable, 78 bytes each, 1514 for the 1492-byte ping |
| Part D: both links up | Traffic over PPPoE | ✅ PPPoE `AS` on both routers; trace hop 2 `10.20.30.2` |
| Part D: PPPoE down | Traffic over SSTP | ✅ SSTP `AS`; trace hop 2 `10.20.20.2` |
| Part D: PPPoE back | Traffic returns to PPPoE | ✅ Trace hop 2 `10.20.30.2`, no route edits |
| Part D: address not in the certificate | Refused | ✅ `ssl: name verification failed for: "CN=172.16.1.2"` |

## 🛠️ Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| WinBox **Sign** says `Selection expected!` | Seen in this run with `HQ-SSTP`; cause not found | Sign in the terminal: `/certificate sign HQ-SSTP ca=LAB-CA` |
| SSTP client never gets `R` | Server off, or its certificate is not signed | SSTP Server → Enabled, Certificate `HQ-SSTP`; the certificate needs `K` and `I` |
| SSTP fails only with verification on | The CA is not on BRANCH, or is not trusted | BRANCH Certificates: `LAB-CA` with `T` |
| Log: `name verification failed` | Connect To is not in the certificate's CN or SAN | Dial `172.16.1.2`, or issue a certificate for the other address |
| PPPoE client finds no server | Service name differs, or `ether4` is still a bridge port | Same `LAB-LINE` on both sides; Bridge → Ports, `ether4` disabled |
| PPPoE client is `R`, but `pppoe-branch` is not, and its route is `USI` | The session is on a dynamic interface `<pppoe-branch-line>` instead of the binding | Set User `branch-line` and Service `LAB-LINE` on the binding, then dial again |
| Both routes are active, one with `+` | Same distance on both: the router shares traffic (ECMP) | Distance `1` for PPPoE, `2` for SSTP |
| Ping works, large transfers stall over PPPoE | TCP packets are bigger than 1492 | Change TCP MSS `yes` in the profile |

## ⚠️ Limitations

- The CA lives on HQ itself. In a real network its key is kept elsewhere, because whoever holds it can issue a certificate for any name.
- The certificate names an IP address; real ones usually name a DNS host. It expires after 365 days, and SSTP with verification stops working then.
- PPPoE is unencrypted here. That is acceptable on a private cable, not on a line shared with others.
- Failover was tested by disabling the client. A cut cable is noticed only after the keepalive timeout (10 seconds in this setup); this was not measured.
- Change TCP MSS was configured but not tested with a TCP transfer; only ping was used.

## 💡 Lessons learned

- Encryption and identity are two different things. SSTP was encrypted from the first call, but only verification proved that the other side was HQ.
- A certificate is valid for a name, not for a router. The same HQ was refused when it was dialled at an address the certificate does not mention.
- Only the CA certificate travels to the client. The flag `T` without `K` on BRANCH shows that no private key left HQ.
- PPPoE costs exactly 8 bytes: 1492 passes and 1493 does not.
- A PPPoE binding matches the user **and** the service name.
- Two routes with different distances are enough for failover over PPP links, because the interface goes down with the session.
- A trace shows the replies' path. To know which way a router sends, read its own route table.

## 📖 Glossary

| Term | Meaning |
|---|---|
| **VPN / tunnel** | A private link carried inside another network. |
| **PPP** | A protocol for links with two ends that adds login and addressing. |
| **SSTP** | Secure Socket Tunneling Protocol: PPP inside TLS on TCP port 443. |
| **PPPoE** | PPP over Ethernet: PPP directly in Ethernet frames, without IP underneath. |
| **TLS** | The encryption behind `https://`. |
| **Certificate** | A signed file that proves who a server is. |
| **CA** | Certificate authority: the signer that clients trust. |
| **CN / SAN** | The name fields inside a certificate. |
| **Private key** | The secret half of a certificate; it never leaves its owner. |
| **CRL** | Certificate revocation list: certificates cancelled before they expire. |
| **PEM** | A text file format for certificates. |
| **SHA-256** | The method that makes the short fingerprint a CA signs. |
| **AES256-CBC** | A strong encryption method, here used by TLS. |
| **Handshake** | The first messages of a connection, in which both sides agree on the rules. |
| **PADI, PADO, PADR, PADS** | The four PPPoE discovery packets. |
| **Service name** | The label a PPPoE client asks for when it looks for a server. |
| **LCP, CHAP, IPCP** | The PPP stages for link rules, login, and addresses. |
| **MS-CHAPv2** | A login by challenge and response, so the password itself is not sent. |
| **PPP profile / secret** | Shared settings for calls / one user's login and options. |
| **Server binding** | A fixed interface on the server for one PPP user. |
| **MAC address** | The hardware address of a network card. |
| **MTU / MRU** | The largest packet a link can send / receive. |
| **MSS** | The largest piece of data TCP puts in one packet. |
| **Fragmentation** | Cutting a packet into smaller ones; "Dont Fragment" forbids it. |
| **Distance** | The preference of a route; the lowest one wins. |
| **Failover** | Moving traffic to a backup path when the main one fails. |
| **ECMP** | Equal-cost multipath: several equal routes used at the same time. |
| **TTL** | Time to live: a counter that every router lowers by 1. |

## 🗂️ Files

| File | Content |
|---|---|
| [`Topology.png`](Topology.png) | GNS3 topology |
| [`LAB-09-CHR-HQ.rsc`](LAB-09-CHR-HQ.rsc) | HQ export after the run |
| [`LAB-09-CHR-BRANCH.rsc`](LAB-09-CHR-BRANCH.rsc) | BRANCH export after the run |
| `*.png` | Screenshots of each step, named `<device> - <what it shows>.png` |

The packet captures stay local: they hold the routers' MAC addresses and the PPPoE login exchange. The exported CA certificate is not published either; create your own in Part A.

## ⬅️ Back to index

[All labs](../README.md) · Previous: [LAB-08](../LAB-08%20PPTP%20and%20L2TP%20Site-to-Site/) · Next: [LAB-10 — VLAN, Managed Switch and QinQ](../LAB-10%20VLAN%2C%20Managed%20Switch%20and%20QinQ/)
