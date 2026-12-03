# netmap — Espresso OS network map

A themed nmap "mod": renders `nmap -oX` XML as a coffee/red host-port map.
Static, dependency-free C. GPL-2.0. (Espresso OS pentest edition.)

Espresso bundles static Nmap 7.993 and its data files. To check the live
pipeline, bring up the VM's loopback interface and scan its HTTP port.

```sh
ip link set lo up
nmap -n -sT -p 80 -oX - 127.0.0.1 | netmap
```

On a stock boot the map shows one host and zero open ports. A listener on
TCP port 80 appears as `80/tcp  http`.

```sh
nmap -oX - 10.0.2.0/24 | netmap    # pipe a live scan
netmap scan.xml                    # or an existing XML file
netmap -n scan.xml                 # no color
```

Shows each up host as a node with its open ports/services; closed/filtered
ports are omitted. Red frame (pentest), amber hosts, green services.
