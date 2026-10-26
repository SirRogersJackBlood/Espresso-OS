# netmap — Espresso OS network map

A themed nmap "mod": renders `nmap -oX` XML as a coffee/red host-port map.
Static, dependency-free C. GPL-2.0. (Espresso OS pentest edition.)

```sh
nmap -oX - 10.0.2.0/24 | netmap    # pipe a live scan
netmap scan.xml                    # or an existing XML file
netmap -n scan.xml                 # no color
```

Shows each up host as a node with its open ports/services; closed/filtered
ports are omitted. Red frame (pentest), amber hosts, green services.
