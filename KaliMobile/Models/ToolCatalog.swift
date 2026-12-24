import Foundation

// swiftlint:disable file_length

/// Built-in launch profiles for common Kali Linux tools.
///
/// Every command is generated locally and shown in a preview before it is sent
/// to the connected Kali host. Nothing in this catalog runs on the iPhone.
enum ToolCatalog {
    static let all: [Tool] = [
        // MARK: Recon & OSINT
        Tool(
            id: "nmap",
            name: "Nmap Service Scan",
            binary: "nmap",
            category: .recon,
            summary: "Discover open ports and identify services, versions, and default NSE script findings on a target.",
            commandTemplate: "nmap -sV -sC -p {ports} {extra} {target}",
            parameters: [
                target("192.168.1.20 or example.com"),
                ports("1-1000"),
                extra("", "Extra Nmap options placed before the target, for example -Pn -T4.")
            ],
            examples: [
                ex("Quick web server", ["target": "192.168.1.20", "ports": "80,443", "extra": "-Pn"]),
                ex("Full TCP sweep", ["target": "10.10.10.25", "ports": "1-65535", "extra": "-Pn -T4 --min-rate 1000"]),
                ex("Vulnerability scripts", ["target": "192.168.1.20", "ports": "80,443", "extra": "-Pn --script vuln"])
            ],
            notes: [
                "Runs a TCP connect scan when not root. For a SYN scan use the Nmap SYN + OS Scan tool or sudo.",
                "Use -Pn when the host blocks ping probes, and --script vuln to run NSE vulnerability checks."
            ],
            caution: "Port scanning is active reconnaissance and may be logged or disrupt fragile services. Scan only in-scope assets.",
            icon: "network"
        ),
        Tool(
            id: "nmap-syn",
            name: "Nmap SYN + OS Scan",
            binary: "nmap",
            category: .recon,
            summary: "Stealth SYN scan with service detection and OS fingerprinting (runs through sudo).",
            commandTemplate: "sudo nmap -sS -sV -O -p {ports} {extra} {target}",
            parameters: [
                target("192.168.1.20 or example.com"),
                ports("1-1000"),
                extra("", "Add -Pn if the host does not respond to ping, or -T4 for a faster scan.")
            ],
            examples: [
                ex("Discovery scan", ["target": "192.168.1.20", "ports": "1-1000", "extra": "-Pn -T4"]),
                ex("Top web ports", ["target": "10.10.10.25", "ports": "80,443,8000,8080,8443", "extra": "-Pn"])
            ],
            notes: [
                "SYN scanning and OS detection require root, so the command starts with sudo.",
                "OS detection is unreliable against devices that do not match a known TCP/IP stack."
            ],
            caution: "SYN and OS scans are active reconnaissance and may trigger IDS/IPS alerts. Scan only authorized hosts.",
            icon: "bolt.fill"
        ),
        Tool(
            id: "masscan",
            name: "Masscan Port Sweep",
            binary: "masscan",
            category: .recon,
            summary: "Very fast asynchronous port scanner for sweeping large authorized ranges.",
            commandTemplate: "sudo masscan -p {ports} --rate {rate} {extra} {target}",
            parameters: [
                target("192.168.1.0/24"),
                ports("80,443,22"),
                textField("rate", "Packet rate", default: "1000", placeholder: "packets per second", help: "Keep this modest (1000 or less) on shared links.", required: true),
                extra("", "Add --open to show only open ports, or --banners for light banner grabbing.")
            ],
            examples: [
                ex("Web ports on a lab subnet", ["target": "192.168.56.0/24", "ports": "80,443,8080", "rate": "1000", "extra": "--open"]),
                ex("Single host, top ports", ["target": "10.10.10.25", "ports": "21,22,80,443,445,3389", "rate": "500", "extra": "--open"])
            ],
            notes: [
                "Masscan sends raw packets and needs root.",
                "It can conflict with Nmap while running; let one scan finish before starting the other."
            ],
            caution: "High packet rates can overwhelm links and devices. Use low rates and only scan networks you are authorized to test.",
            icon: "forward.fill"
        ),
        Tool(
            id: "whois",
            name: "Whois Lookup",
            binary: "whois",
            category: .recon,
            summary: "Look up domain registration, registrar, and nameserver records.",
            commandTemplate: "whois {target}",
            parameters: [
                ToolParameter(key: "target", label: "Domain or IP", kind: .target, placeholder: "example.com", help: "Domain name or IP address to query.", isRequired: true)
            ],
            examples: [
                ex("Domain registration", ["target": "example.com"]),
                ex("IP allocation", ["target": "8.8.8.8"])
            ],
            notes: ["Results come from the registry and registrar whois servers and may vary by TLD."],
            icon: "magnifyingglass"
        ),
        Tool(
            id: "dig",
            name: "DNS Query (dig)",
            binary: "dig",
            category: .recon,
            summary: "Query DNS records for a domain and print a concise answer.",
            commandTemplate: "dig {target} {recordType} +short {extra}",
            parameters: [
                ToolParameter(key: "target", label: "Domain", kind: .target, placeholder: "example.com", help: "Domain name to resolve.", isRequired: true),
                choice("recordType", "Record type", ["A", "AAAA", "MX", "NS", "TXT", "CNAME", "SOA", "ANY"], "A"),
                extra("", "Add @1.1.1.1 to use a specific resolver, or +trace to follow delegation.")
            ],
            examples: [
                ex("IPv4 address", ["target": "example.com", "recordType": "A", "extra": ""]),
                ex("Mail records", ["target": "example.com", "recordType": "MX", "extra": ""]),
                ex("TXT records via a public resolver", ["target": "example.com", "recordType": "TXT", "extra": "@1.1.1.1"])
            ],
            notes: ["Remove +short in the Terminal for the full DNS response, including TTLs and authority records."],
            icon: "magnifyingglass"
        ),
        Tool(
            id: "dnsrecon",
            name: "DNSRecon",
            binary: "dnsrecon",
            category: .recon,
            summary: "Enumerate DNS records, subdomains, and zone-transfer weaknesses.",
            commandTemplate: "dnsrecon -d {target} -t {scanType} {extra}",
            parameters: [
                ToolParameter(key: "target", label: "Domain", kind: .target, placeholder: "example.com", help: "Domain you are authorized to enumerate.", isRequired: true),
                choice("scanType", "Scan type", ["std", "brt", "zone", "axfr", "srv", "tld"], "std", help: "std = standard records, brt = brute force, zone = zone walk, axfr = zone transfer."),
                extra("", "Add -D /path/wordlist.txt -f for a custom brute-force list, or -j out.json to save JSON.")
            ],
            examples: [
                ex("Standard enumeration", ["target": "example.com", "scanType": "std", "extra": ""]),
                ex("Zone transfer test", ["target": "example.com", "scanType": "axfr", "extra": ""]),
                ex("Subdomain brute force", ["target": "example.com", "scanType": "brt", "extra": "-D /usr/share/seclists/Discovery/DNS/subdomains-top1million-5000.txt"])
            ],
            notes: ["The brt scan type generates DNS queries and can be slow; start with a small wordlist."],
            caution: "Brute-force and zone-transfer checks are noisy. Only enumerate domains you are authorized to assess.",
            icon: "globe"
        ),
        Tool(
            id: "theharvester",
            name: "theHarvester",
            binary: "theHarvester",
            category: .recon,
            summary: "Collect public emails, subdomains, hosts, and names from open sources.",
            commandTemplate: "theHarvester -d {target} -b {source} -l {limit} {extra}",
            parameters: [
                ToolParameter(key: "target", label: "Domain", kind: .target, placeholder: "example.com", help: "Domain you are authorized to research.", isRequired: true),
                choice("source", "Source", ["crtsh", "bing", "duckduckgo", "google", "otx"], "crtsh"),
                textField("limit", "Result limit", default: "200", placeholder: "200", help: "Maximum results to request from the source.", required: true),
                extra("", "Add -f report.html to save an HTML report.")
            ],
            examples: [
                ex("Certificate transparency search", ["target": "example.com", "source": "crtsh", "limit": "200", "extra": ""]),
                ex("DuckDuckGo search", ["target": "example.com", "source": "duckduckgo", "limit": "100", "extra": ""])
            ],
            notes: ["Some sources require API keys; crtsh and otx usually work without them."],
            icon: "binoculars.fill"
        ),
        Tool(
            id: "amass",
            name: "OWASP Amass (passive)",
            binary: "amass",
            category: .recon,
            summary: "Map an organization's external attack surface with passive subdomain enumeration.",
            commandTemplate: "amass enum -passive -d {target} {extra}",
            parameters: [
                ToolParameter(key: "target", label: "Domain", kind: .target, placeholder: "example.com", help: "Root domain to enumerate.", isRequired: true),
                extra("", "Add -o amass.txt to save results. Remove -passive in the Terminal for active enumeration.")
            ],
            examples: [
                ex("Passive subdomain map", ["target": "example.com", "extra": "-o amass-example.txt"])
            ],
            notes: [
                "Passive mode uses public data sources and does not send probes to the target's systems.",
                "Active enumeration can be slow and noisy; use it only within your authorized scope."
            ],
            icon: "point.3.filled.connected.trianglepath.dotted"
        ),
        Tool(
            id: "sublist3r",
            name: "Sublist3r",
            binary: "sublist3r",
            category: .recon,
            summary: "Fast subdomain enumeration using search engines and public sources.",
            commandTemplate: "sublist3r -d {target} -o {output} {extra}",
            parameters: [
                ToolParameter(key: "target", label: "Domain", kind: .target, placeholder: "example.com", help: "Domain you are authorized to enumerate.", isRequired: true),
                output("subdomains.txt", help: "File written in the Kali home directory (or an absolute path)."),
                extra("", "Add -t 20 for more threads, or -p 80,443 to probe ports.")
            ],
            examples: [
                ex("Enumerate subdomains", ["target": "example.com", "output": "subdomains.txt", "extra": ""])
            ],
            notes: ["Some search engine sources throttle requests; results may vary between runs."],
            icon: "list.bullet.rectangle"
        ),
        Tool(
            id: "fierce",
            name: "Fierce DNS Recon",
            binary: "fierce",
            category: .recon,
            summary: "Locate non-contiguous IP space and enumerate DNS hosts for a domain.",
            commandTemplate: "fierce --domain {target} {extra}",
            parameters: [
                ToolParameter(key: "target", label: "Domain", kind: .target, placeholder: "example.com", help: "Domain to enumerate.", isRequired: true),
                extra("", "Add --subdomains subdomains.txt to test a custom list.")
            ],
            examples: [
                ex("Domain reconnaissance", ["target": "example.com", "extra": ""])
            ],
            notes: ["Fierce performs active DNS lookups and can take a few minutes."],
            caution: "Use only on domains you own or have explicit permission to enumerate.",
            icon: "scope"
        ),
        Tool(
            id: "netdiscover",
            name: "Netdiscover",
            binary: "netdiscover",
            category: .recon,
            summary: "Find live hosts on a local subnet using ARP requests.",
            commandTemplate: "sudo netdiscover -r {range} {extra}",
            parameters: [
                textField("range", "Subnet range", default: "192.168.1.0/24", placeholder: "192.168.1.0/24", help: "Local subnet you own or are authorized to inventory.", required: true),
                extra("", "Add -P to print results and exit instead of using the interactive view.")
            ],
            examples: [
                ex("Inventory a lab subnet", ["range": "192.168.56.0/24", "extra": "-P"])
            ],
            notes: ["ARP only works on the local broadcast domain. Containers need a bridged interface to see LAN hosts."],
            caution: "Active mode sends ARP requests to every address in the range. Use only on networks you own or are authorized to inventory.",
            icon: "dot.radiowaves.left.and.right"
        ),

        // MARK: Network & Utils
        Tool(
            id: "ping",
            name: "Ping",
            binary: "ping",
            category: .network,
            summary: "Send ICMP echo requests to check whether a host is reachable.",
            commandTemplate: "ping -c {count} {extra} {target}",
            parameters: [
                target("example.com or 10.0.0.5"),
                textField("count", "Packet count", default: "4", placeholder: "4", help: "Number of echo requests to send.", required: true),
                extra("", "Add -i 0.2 for faster pings (root may be required), or -s 1472 to test MTU.")
            ],
            examples: [
                ex("Basic reachability", ["target": "1.1.1.1", "count": "4", "extra": ""]),
                ex("Quick lab check", ["target": "192.168.1.20", "count": "2", "extra": "-W 1"])
            ],
            notes: ["Some hosts and firewalls block ICMP even when services are reachable."],
            icon: "waveform.path"
        ),
        Tool(
            id: "traceroute",
            name: "Traceroute",
            binary: "traceroute",
            category: .network,
            summary: "Trace the network path and per-hop latency to a host.",
            commandTemplate: "traceroute {extra} {target}",
            parameters: [
                target("example.com or 10.0.0.5"),
                extra("", "Add -T for TCP SYN probes (root), -n to skip DNS lookups, or -p 443.")
            ],
            examples: [
                ex("Path to a public host", ["target": "1.1.1.1", "extra": "-n"]),
                ex("TCP traceroute on 443", ["target": "example.com", "extra": "-T -p 443 -n"])
            ],
            notes: ["Hops marked with * did not reply to the probe but may still forward traffic."],
            icon: "point.topleft.down.to.point.bottomright.curvepath"
        ),
        Tool(
            id: "nc-connect",
            name: "Netcat Connect",
            binary: "nc",
            category: .network,
            summary: "Open a raw TCP connection for banner grabbing or talking to a service.",
            commandTemplate: "nc -nv {extra} {target} {port}",
            parameters: [
                target("10.0.0.5"),
                textField("port", "Port", default: "80", placeholder: "80", help: "TCP port to connect to.", required: true),
                extra("", "Add -w 5 for a timeout, or -u for UDP.")
            ],
            examples: [
                ex("Grab an SSH banner", ["target": "192.168.1.20", "port": "22", "extra": "-w 5"]),
                ex("Connect to a web port", ["target": "192.168.1.20", "port": "80", "extra": "-w 5"])
            ],
            notes: ["Type data and press Enter to send it. Press Ctrl+C to close the connection."],
            caution: "Only connect to hosts and ports within your authorized scope.",
            icon: "link"
        ),
        Tool(
            id: "nc-listen",
            name: "Netcat Listener",
            binary: "nc",
            category: .network,
            summary: "Listen for a single inbound TCP connection during authorized lab tests.",
            commandTemplate: "nc -lvnp {port}",
            parameters: [
                textField("port", "Listen port", default: "4444", placeholder: "4444", help: "Local TCP port to listen on.", required: true)
            ],
            examples: [
                ex("Lab listener on 4444", ["port": "4444"]),
                ex("Lab listener on 9001", ["port": "9001"])
            ],
            notes: ["Waits for one inbound TCP connection. Press Ctrl+C to stop.", "Use for authorized testing and lab exercises only."],
            caution: "Opens a listening port on your Kali host. Stop it when your test is complete.",
            icon: "dot.radiowaves.left.and.right"
        ),
        Tool(
            id: "socat",
            name: "Socat TCP Connect",
            binary: "socat",
            category: .network,
            summary: "Relay stdin/stdout to a TCP service with a simple socat connection.",
            commandTemplate: "socat - TCP:{target}:{port}",
            parameters: [
                target("10.0.0.5"),
                textField("port", "Port", default: "80", placeholder: "80", help: "TCP port to connect to.", required: true)
            ],
            examples: [
                ex("Talk to a TCP service", ["target": "192.168.1.20", "port": "80"])
            ],
            notes: ["Type data and press Enter; Ctrl+C closes the connection."],
            caution: "Only connect to services you are authorized to test.",
            icon: "arrow.left.arrow.right"
        ),
        Tool(
            id: "openssl-sclient",
            name: "TLS Certificate Check",
            binary: "openssl",
            category: .network,
            summary: "Inspect a TLS service's certificate chain and handshake details.",
            commandTemplate: "openssl s_client -connect {target}:{port} -servername {target} {extra}",
            parameters: [
                target("example.com"),
                textField("port", "Port", default: "443", placeholder: "443", help: "TLS port, usually 443.", required: true),
                extra("", "Add -showcerts to print the chain, or -tls1_2 to test a specific version.")
            ],
            examples: [
                ex("Inspect a public TLS endpoint", ["target": "example.com", "port": "443", "extra": ""]),
                ex("Show the full chain", ["target": "example.com", "port": "443", "extra": "-showcerts"])
            ],
            notes: [
                "Type Q and press Enter to close the TLS session.",
                "In the Terminal, print only the validity dates: openssl s_client -connect host:443 -servername host </dev/null 2>/dev/null | openssl x509 -noout -dates"
            ],
            icon: "lock.fill"
        ),
        Tool(
            id: "ssh",
            name: "SSH Client",
            binary: "ssh",
            category: .network,
            summary: "Open an interactive SSH session to another host you are authorized to access.",
            commandTemplate: "ssh {extra} {username}@{target}",
            parameters: [
                target("10.0.0.5"),
                textField("username", "Username", placeholder: "user", help: "Remote account you are authorized to use.", required: true),
                extra("", "Add -p 2222 for a custom port, -i ~/.ssh/key for a key, or -L 8080:localhost:80 for a local tunnel.")
            ],
            examples: [
                ex("SSH to a lab host", ["target": "192.168.1.30", "username": "kali", "extra": ""]),
                ex("Non-standard port", ["target": "192.168.1.30", "username": "kali", "extra": "-p 2222"])
            ],
            notes: ["Password, key passphrase, and host-key prompts appear in the terminal. Type exit to close the session."],
            caution: "Only connect to systems you own or have explicit permission to access.",
            icon: "terminal.fill"
        ),

        // MARK: Web
        Tool(
            id: "whatweb",
            name: "WhatWeb",
            binary: "whatweb",
            category: .web,
            summary: "Fingerprint web servers, CMS platforms, JavaScript libraries, and versions.",
            commandTemplate: "whatweb {extra} {target}",
            parameters: [
                ToolParameter(key: "target", label: "Target URL", kind: .target, placeholder: "http://10.0.0.5", help: "Web application you are authorized to assess.", isRequired: true),
                extra("", "Add -a 3 for aggressive mode, or --no-errors to hide 404 noise.")
            ],
            examples: [
                ex("Standard fingerprint", ["target": "http://10.0.0.5", "extra": ""]),
                ex("Aggressive fingerprint", ["target": "http://10.0.0.5", "extra": "-a 3"]),
                ex("Quiet output", ["target": "http://10.0.0.5", "extra": "--no-errors"])
            ],
            notes: ["Aggressive mode sends extra requests and can be more noticeable."],
            caution: "Only fingerprint web applications you are authorized to test.",
            icon: "globe"
        ),
        Tool(
            id: "nikto",
            name: "Nikto Web Scanner",
            binary: "nikto",
            category: .web,
            summary: "Scan a web server for dangerous files, outdated components, and misconfigurations.",
            commandTemplate: "nikto -h {target} {extra}",
            parameters: [
                ToolParameter(key: "target", label: "Target URL", kind: .target, placeholder: "http://10.0.0.5", help: "Web server you are authorized to scan.", isRequired: true),
                extra("", "Add -Tuning 123 to limit tests, -ssl for HTTPS, or -o report.html -Format html to save a report.")
            ],
            examples: [
                ex("Basic web scan", ["target": "http://10.0.0.5", "extra": ""]),
                ex("HTTPS with a saved HTML report", ["target": "https://10.0.0.5", "extra": "-ssl -o nikto-report.html -Format html"])
            ],
            notes: ["Nikto is noisy and can take several minutes against a large application."],
            caution: "Nikto sends many requests and may trigger IDS/WAF alerts or be logged. Scan only authorized web servers.",
            icon: "globe"
        ),
        Tool(
            id: "gobuster",
            name: "Gobuster (dir)",
            binary: "gobuster",
            category: .web,
            summary: "Brute-force directories, files, and virtual hosts on a web server.",
            commandTemplate: "gobuster dir -u {target} -w {wordlist} -t {threads} {extra}",
            parameters: [
                ToolParameter(key: "target", label: "Target URL", kind: .target, placeholder: "http://10.0.0.5", help: "Web application root URL in scope.", isRequired: true),
                wordlist("/usr/share/wordlists/dirb/common.txt"),
                textField("threads", "Threads", default: "20", placeholder: "20", help: "Concurrent requests. Lower this for fragile apps.", required: true),
                extra("", "Add -x php,html,txt for extensions, or -k to skip TLS verification.")
            ],
            examples: [
                ex("Common directories", ["target": "http://10.0.0.5", "wordlist": "/usr/share/wordlists/dirb/common.txt", "threads": "20", "extra": ""]),
                ex("PHP and text files", ["target": "http://10.0.0.5", "wordlist": "/usr/share/wordlists/dirb/common.txt", "threads": "15", "extra": "-x php,txt,html"]),
                ex("Seclists medium list", ["target": "http://10.0.0.5", "wordlist": "/usr/share/seclists/Discovery/Web-Content/raft-medium-directories.txt", "threads": "25", "extra": ""])
            ],
            notes: ["If a wordlist is missing on Kali, install them with: sudo apt install wordlists seclists"],
            caution: "Directory brute forcing generates significant traffic. Only run it against authorized applications.",
            icon: "folder.fill"
        ),
        Tool(
            id: "ffuf",
            name: "ffuf Web Fuzzer",
            binary: "ffuf",
            category: .web,
            summary: "Fuzz web paths, parameters, and virtual hosts using the FUZZ keyword.",
            commandTemplate: "ffuf -u {target}/FUZZ -w {wordlist} -t {threads} -mc 200,204,301,302,307,401,403 {extra}",
            parameters: [
                ToolParameter(key: "target", label: "Base URL", kind: .target, placeholder: "http://10.0.0.5", help: "Base URL without a trailing slash. FUZZ marks the part that gets replaced.", isRequired: true),
                wordlist("/usr/share/wordlists/dirb/common.txt", help: "Wordlist on Kali. Each line replaces FUZZ."),
                textField("threads", "Threads", default: "40", placeholder: "40", help: "Concurrent requests. Lower this for fragile apps.", required: true),
                extra("", "Add -fs 1234 to hide a default response size, or -H 'Host: FUZZ.example.com' for vhost fuzzing.")
            ],
            examples: [
                ex("Fuzz directories", ["target": "http://10.0.0.5", "wordlist": "/usr/share/wordlists/dirb/common.txt", "threads": "40", "extra": ""]),
                ex("Hide responses of size 0", ["target": "http://10.0.0.5", "wordlist": "/usr/share/seclists/Discovery/Web-Content/common.txt", "threads": "30", "extra": "-fs 0"]),
                ex("Fuzz with extensions", ["target": "http://10.0.0.5", "wordlist": "/usr/share/wordlists/dirb/common.txt", "threads": "25", "extra": "-e .php,.html,.bak"]),
                ex("Save findings", ["target": "http://10.0.0.5", "wordlist": "/usr/share/seclists/Discovery/Web-Content/raft-small-words.txt", "threads": "30", "extra": "-o ffuf-results.json -of json"])
            ],
            notes: ["Install missing wordlists with: sudo apt install wordlists seclists", "Use -rate to cap requests per second on sensitive applications."],
            caution: "Fuzzing sends many requests and may be logged or destabilize weak applications. Stay within your authorized scope.",
            icon: "text.magnifyingglass"
        ),
        Tool(
            id: "feroxbuster",
            name: "Feroxbuster",
            binary: "feroxbuster",
            category: .web,
            summary: "Recursive content discovery that keeps finding paths inside discovered directories.",
            commandTemplate: "feroxbuster -u {target} -w {wordlist} -t {threads} {extra}",
            parameters: [
                ToolParameter(key: "target", label: "Target URL", kind: .target, placeholder: "http://10.0.0.5", help: "Web application root URL in scope.", isRequired: true),
                wordlist("/usr/share/wordlists/dirb/common.txt"),
                textField("threads", "Threads", default: "30", placeholder: "30", help: "Concurrent requests.", required: true),
                extra("", "Add --depth 2 to limit recursion, -x php,html for extensions, or -k for self-signed TLS.")
            ],
            examples: [
                ex("Recursive discovery", ["target": "http://10.0.0.5", "wordlist": "/usr/share/wordlists/dirb/common.txt", "threads": "30", "extra": ""]),
                ex("Depth 1 with extensions", ["target": "http://10.0.0.5", "wordlist": "/usr/share/wordlists/dirb/common.txt", "threads": "20", "extra": "--depth 1 -x php,html,txt"])
            ],
            notes: ["Recursion can produce a lot of requests. Use --depth on large sites."],
            caution: "Content discovery generates significant traffic. Only test authorized applications.",
            icon: "arrow.triangle.branch"
        ),
        Tool(
            id: "dirb",
            name: "Dirb",
            binary: "dirb",
            category: .web,
            summary: "Classic dictionary-based web content scanner.",
            commandTemplate: "dirb {target} {wordlist} {extra}",
            parameters: [
                ToolParameter(key: "target", label: "Target URL", kind: .target, placeholder: "http://10.0.0.5", help: "Web application root URL in scope.", isRequired: true),
                wordlist("/usr/share/wordlists/dirb/common.txt"),
                extra("-S", "Add -X .php,.html for extensions, -w to continue on errors, or -o dirb.txt to save output.")
            ],
            examples: [
                ex("Common directories", ["target": "http://10.0.0.5", "wordlist": "/usr/share/wordlists/dirb/common.txt", "extra": "-S"]),
                ex("With extensions", ["target": "http://10.0.0.5", "wordlist": "/usr/share/wordlists/dirb/common.txt", "extra": "-S -X .php,.txt"])
            ],
            notes: ["Dirb prints every discovered path and its response code. -S hides tested 404 lines."],
            caution: "Dirb is noisy. Only scan web applications you are authorized to test.",
            icon: "folder"
        ),
        Tool(
            id: "sqlmap",
            name: "sqlmap",
            binary: "sqlmap",
            category: .web,
            summary: "Detect and verify SQL injection flaws in authorized web applications.",
            commandTemplate: "sqlmap -u {target} --batch --level {level} --risk {risk} {extra}",
            parameters: [
                ToolParameter(key: "target", label: "Target URL", kind: .target, placeholder: "http://10.0.0.5/item.php?id=1", help: "URL with parameters, inside your authorized scope.", isRequired: true),
                choice("level", "Test level", ["1", "2", "3", "4", "5"], "1", help: "1 = few requests, 5 = many. Start at 1."),
                choice("risk", "Risk level", ["1", "2", "3"], "1", help: "1 = safe tests, 3 = heavy time-based tests that may affect the app."),
                extra("", "Add --dbms=mysql (or another engine) when known, --cookie=PHPSESSID=example for an authorized session, or --dbs to list databases.")
            ],
            examples: [
                ex("Careful detection", ["target": "http://10.0.0.5/item.php?id=1", "level": "1", "risk": "1", "extra": ""]),
                ex("Enumerate databases (authorized only)", ["target": "http://10.0.0.5/item.php?id=1", "level": "2", "risk": "1", "extra": "--dbs"]),
                ex("With a session cookie", ["target": "http://10.0.0.5/item.php?id=1", "level": "2", "risk": "1", "extra": "--cookie=PHPSESSID=example"])
            ],
            notes: [
                "Starts at level 1 and risk 1. Raise them only when necessary and with explicit permission.",
                "--batch accepts sqlmap's default answers so the run can complete unattended.",
                "Data extraction flags like --dump are intentionally left for you to type in the Terminal when your authorization covers it."
            ],
            caution: "sqlmap sends attack payloads and higher risk levels can modify or delete data. Only test applications you own or are explicitly authorized to assess.",
            icon: "cylinder.split.1x2.fill"
        ),
        Tool(
            id: "wpscan",
            name: "WPScan",
            binary: "wpscan",
            category: .web,
            summary: "Enumerate WordPress versions, plugins, themes, and users on authorized sites.",
            commandTemplate: "wpscan --url {target} {extra}",
            parameters: [
                ToolParameter(key: "target", label: "WordPress URL", kind: .target, placeholder: "https://wordpress.example.com", help: "WordPress site you are authorized to assess.", isRequired: true),
                extra("--enumerate vp,vt,u", "Default enumerates vulnerable plugins, vulnerable themes, and users. Add --api-token TOKEN for vulnerability data, or --stealthy to reduce noise.")
            ],
            examples: [
                ex("Vulnerable plugins, themes, users", ["target": "https://wordpress.example.com", "extra": "--enumerate vp,vt,u"]),
                ex("With an API token", ["target": "https://wordpress.example.com", "extra": "--enumerate vp,vt,u --api-token YOUR_TOKEN"]),
                ex("Stealthy mode", ["target": "https://wordpress.example.com", "extra": "--stealthy"])
            ],
            notes: ["WPScan works without an API token, but vulnerability data for plugins and themes needs one."],
            caution: "Enumeration is noisy and may reveal usernames. Only test WordPress sites you own or are authorized to assess.",
            icon: "globe"
        ),
        Tool(
            id: "nuclei",
            name: "Nuclei",
            binary: "nuclei",
            category: .web,
            summary: "Run community-maintained YAML templates to check for known exposures and CVEs.",
            commandTemplate: "nuclei -u {target} -severity {severity} {extra}",
            parameters: [
                ToolParameter(key: "target", label: "Target URL", kind: .target, placeholder: "https://example.com", help: "Web application in your authorized scope.", isRequired: true),
                choice("severity", "Severity filter", [
                    "info,low,medium,high,critical",
                    "low,medium,high,critical",
                    "medium,high,critical",
                    "high,critical"
                ], "low,medium,high,critical"),
                extra("", "Add -tags cve, -rl 50 to rate limit, or -jsonl -o nuclei.jsonl to save findings.")
            ],
            examples: [
                ex("Medium+ checks", ["target": "https://example.com", "severity": "medium,high,critical", "extra": ""]),
                ex("High and critical only", ["target": "https://example.com", "severity": "high,critical", "extra": "-rl 50"]),
                ex("Only CVE templates", ["target": "https://example.com", "severity": "low,medium,high,critical", "extra": "-tags cve"])
            ],
            notes: ["Update templates from the Terminal with: sudo nuclei -update-templates", "Use -rl to limit request rate on sensitive applications."],
            caution: "Templates can include intrusive checks and exploit verification requests. Run only on authorized targets.",
            icon: "atom"
        ),
        Tool(
            id: "httpx",
            name: "httpx (ProjectDiscovery)",
            binary: "httpx",
            category: .web,
            summary: "Probe URLs for live status codes, page titles, TLS details, and technology fingerprints.",
            commandTemplate: "httpx -u {target} -status-code -title -tech-detect {extra}",
            parameters: [
                ToolParameter(key: "target", label: "Target URL", kind: .target, placeholder: "https://example.com", help: "URL or host to probe within scope.", isRequired: true),
                extra("", "Add -ports 80,443,8080, -tls-grab, -web-server, or -silent.")
            ],
            examples: [
                ex("Quick live check", ["target": "https://example.com", "extra": ""]),
                ex("Extended ports and TLS info", ["target": "example.com", "extra": "-ports 80,443,8080,8443 -tls-grab"])
            ],
            notes: ["This is ProjectDiscovery's httpx binary from Kali, not the Python HTTP library."],
            caution: "Only probe hosts and URLs you are authorized to test.",
            icon: "bolt.horizontal.fill"
        ),

        // MARK: Passwords
        Tool(
            id: "hydra",
            name: "Hydra",
            binary: "hydra",
            category: .passwords,
            summary: "Audit login strength on authorized services by trying usernames against a wordlist.",
            commandTemplate: "hydra -l {username} -P {wordlist} -t {tasks} {extra} {target} {service}",
            parameters: [
                target("192.168.1.50"),
                textField("username", "Username", default: "admin", placeholder: "admin", help: "Single account you are authorized to test.", required: true),
                wordlist("/usr/share/wordlists/rockyou.txt"),
                textField("tasks", "Parallel tasks", default: "4", placeholder: "4", help: "Concurrent login attempts. Keep low to avoid lockouts.", required: true),
                extra("", "Add -f to stop after the first valid pair, or -s 2222 for a custom port."),
                choice("service", "Service", ["ssh", "ftp", "rdp", "smb", "mysql", "telnet", "imap", "pop3"], "ssh")
            ],
            examples: [
                ex("SSH audit with a small list", ["target": "192.168.56.10", "username": "labuser", "wordlist": "/usr/share/wordlists/rockyou.txt", "tasks": "2", "extra": "-f -s 22", "service": "ssh"]),
                ex("FTP audit", ["target": "192.168.56.10", "username": "labuser", "wordlist": "/usr/share/wordlists/rockyou.txt", "tasks": "2", "extra": "-f", "service": "ftp"]),
                ex("RDP audit", ["target": "192.168.56.20", "username": "labadmin", "wordlist": "/usr/share/wordlists/rockyou.txt", "tasks": "1", "extra": "-f", "service": "rdp"])
            ],
            notes: [
                "rockyou ships compressed on Kali. Decompress it once with: sudo gunzip /usr/share/wordlists/rockyou.txt.gz",
                "Start with a small, targeted wordlist; large lists are slow and noisy."
            ],
            caution: "Credential guessing can lock out accounts and is noisy. Use only against accounts and systems you own or are explicitly authorized to test.",
            icon: "key.fill"
        ),
        Tool(
            id: "medusa",
            name: "Medusa",
            binary: "medusa",
            category: .passwords,
            summary: "Parallel, modular login auditor for authorized services.",
            commandTemplate: "medusa -h {target} -u {username} -P {wordlist} -M {service} -t {tasks} {extra}",
            parameters: [
                target("192.168.1.50"),
                textField("username", "Username", default: "admin", placeholder: "admin", help: "Single account you are authorized to test.", required: true),
                wordlist("/usr/share/wordlists/rockyou.txt"),
                choice("service", "Module", ["ssh", "ftp", "rdp", "smb", "mysql", "telnet"], "ssh"),
                textField("tasks", "Parallel tasks", default: "4", placeholder: "4", help: "Concurrent login attempts.", required: true),
                extra("", "Add -f to stop after the first valid pair, or -n 22 for a custom port.")
            ],
            examples: [
                ex("SSH audit", ["target": "192.168.56.10", "username": "labuser", "wordlist": "/usr/share/wordlists/rockyou.txt", "service": "ssh", "tasks": "2", "extra": "-f"]),
                ex("MySQL audit", ["target": "192.168.56.10", "username": "labuser", "wordlist": "/usr/share/wordlists/rockyou.txt", "service": "mysql", "tasks": "2", "extra": "-f -n 3306"])
            ],
            notes: ["Decompress rockyou first if needed: sudo gunzip /usr/share/wordlists/rockyou.txt.gz"],
            caution: "Password guessing can lock out accounts and is noisy. Use only on accounts and systems you are explicitly authorized to test.",
            icon: "key.horizontal.fill"
        ),
        Tool(
            id: "john",
            name: "John the Ripper",
            binary: "john",
            category: .passwords,
            summary: "Offline password auditing with John's wordlist and rule engine.",
            commandTemplate: "john --wordlist={wordlist} {hashfile} {extra}",
            parameters: [
                wordlist("/usr/share/wordlists/rockyou.txt"),
                fileParam("hashfile", "Hash file", placeholder: "/home/kali/hashes.txt", help: "File containing hashes you are authorized to audit."),
                extra("", "Add --format=raw-md5 (or another format) if John cannot detect the hash type, or --rules to enable mangling rules.")
            ],
            examples: [
                ex("Wordlist attack", ["wordlist": "/usr/share/wordlists/rockyou.txt", "hashfile": "/home/kali/hashes.txt", "extra": ""]),
                ex("Wordlist with rules", ["wordlist": "/usr/share/wordlists/rockyou.txt", "hashfile": "/home/kali/hashes.txt", "extra": "--rules"]),
                ex("Explicit format", ["wordlist": "/usr/share/wordlists/rockyou.txt", "hashfile": "/home/kali/ntlm.txt", "extra": "--format=nt"])
            ],
            notes: [
                "John stores cracked results in ~/.john/john.pot. Review them with: john --show hashes.txt",
                "Add --format=<name> when automatic hash detection fails."
            ],
            caution: "Cracking hashes is only appropriate for hashes you are authorized to test (for example, hashes from your own lab or an engagement).",
            icon: "lock.open.fill"
        ),
        Tool(
            id: "hashcat",
            name: "Hashcat",
            binary: "hashcat",
            category: .passwords,
            summary: "GPU-accelerated offline password recovery for authorized hash audits.",
            commandTemplate: "hashcat -m {mode} -a 0 {extra} {hashfile} {wordlist}",
            parameters: [
                choice("mode", "Hash mode", ["0", "1000", "1800", "2200", "22000", "5600", "13100"], "0", help: "0 = MD5, 1000 = NTLM, 1800 = sha512crypt, 2200 = WPA-PBKDF2-PMKID+EAPOL, 22000 = WPA-PMKID+EAPOL, 5600 = NetNTLMv2, 13100 = Kerberoast TGS-REP."),
                fileParam("hashfile", "Hash file", placeholder: "/home/kali/hashes.txt", help: "File containing hashes you are authorized to audit."),
                wordlist("/usr/share/wordlists/rockyou.txt"),
                extra("", "Add --force if hashcat rejects a virtual GPU, -r rules/best64.rule for rules, or -d 1 to pick a device.")
            ],
            examples: [
                ex("MD5 wordlist attack", ["mode": "0", "hashfile": "/home/kali/md5.txt", "wordlist": "/usr/share/wordlists/rockyou.txt", "extra": "--force"]),
                ex("NTLM wordlist attack", ["mode": "1000", "hashfile": "/home/kali/ntlm.txt", "wordlist": "/usr/share/wordlists/rockyou.txt", "extra": "--force"]),
                ex("WPA handshake", ["mode": "22000", "hashfile": "/home/kali/handshake.22000", "wordlist": "/usr/share/wordlists/rockyou.txt", "extra": "--force"])
            ],
            notes: [
                "Mode reference: 0 MD5, 1000 NTLM, 1800 sha512crypt, 2200 WPA-PBKDF2-PMKID+EAPOL, 22000 WPA-PMKID+EAPOL, 5600 NetNTLMv2, 13100 Kerberoast TGS-REP.",
                "Run hashcat --help for the full mode list. CPU-only cracking is very slow; a GPU is strongly recommended."
            ],
            caution: "Cracking is compute-heavy and only appropriate for hashes you own or are authorized to audit.",
            icon: "cpu"
        ),
        Tool(
            id: "crunch",
            name: "Crunch Wordlist Generator",
            binary: "crunch",
            category: .passwords,
            summary: "Generate custom wordlists from a character set and length range for lab use.",
            commandTemplate: "crunch {min} {max} {charset} -o {output} {extra}",
            parameters: [
                textField("min", "Minimum length", default: "6", placeholder: "6", help: "Shortest word to generate.", required: true),
                textField("max", "Maximum length", default: "8", placeholder: "8", help: "Longest word to generate.", required: true),
                textField("charset", "Character set", default: "abc123", placeholder: "abc123 or ABCDEF0123", help: "Characters to build words from.", required: true),
                output("crunch.txt", help: "Output file on Kali (or an absolute path)."),
                extra("", "Add -t @,%^ for a pattern: @ = lowercase, , = uppercase, % = digit, ^ = symbol.")
            ],
            examples: [
                ex("Small lowercase list", ["min": "4", "max": "5", "charset": "abc", "output": "crunch-small.txt", "extra": ""]),
                ex("Pattern: word + two digits", ["min": "6", "max": "6", "charset": "abc123", "output": "crunch-pattern.txt", "extra": "-t @@@%%"])
            ],
            notes: [
                "Generate smaller keyspaces first. Output size grows exponentially.",
                "Check free disk space with df -h before generating large lists."
            ],
            caution: "A short character set with a long length can fill your disk or run for days. Use only to build lists for authorized audits.",
            icon: "character.cursor.ibeam"
        ),
        Tool(
            id: "cewl",
            name: "CeWL",
            binary: "cewl",
            category: .passwords,
            summary: "Spider an authorized website and build a custom wordlist from its content.",
            commandTemplate: "cewl {target} -d {depth} -m {minLength} -w {output} {extra}",
            parameters: [
                ToolParameter(key: "target", label: "Target URL", kind: .target, placeholder: "https://example.com", help: "Site you own or are authorized to crawl.", isRequired: true),
                textField("depth", "Crawl depth", default: "2", placeholder: "2", help: "How many links deep to follow.", required: true),
                textField("minLength", "Minimum word length", default: "4", placeholder: "4", help: "Words shorter than this are ignored.", required: true),
                output("cewl.txt", help: "Wordlist output file on Kali."),
                extra("", "Add --with-numbers to keep numbers, or -e to include email addresses.")
            ],
            examples: [
                ex("Build a site wordlist", ["target": "https://example.com", "depth": "2", "minLength": "5", "output": "cewl.txt", "extra": ""]),
                ex("Include emails and numbers", ["target": "https://example.com", "depth": "2", "minLength": "5", "output": "cewl.txt", "extra": "--with-numbers -e"])
            ],
            notes: ["Review and trim the generated list before using it for an authorized password audit."],
            caution: "Only crawl websites you own or have explicit permission to test, and respect the site's terms and rate limits.",
            icon: "text.word.spacing"
        ),
        Tool(
            id: "fcrackzip",
            name: "fcrackzip",
            binary: "fcrackzip",
            category: .passwords,
            summary: "Recover or audit passwords on ZIP archives you are authorized to test.",
            commandTemplate: "fcrackzip -u -D -p {wordlist} {extra} {zipfile}",
            parameters: [
                wordlist("/usr/share/wordlists/rockyou.txt"),
                fileParam("zipfile", "ZIP file", placeholder: "/home/kali/archive.zip", help: "ZIP archive on Kali that you are authorized to test."),
                extra("", "Add -c aA1! to brute force a character set instead of -p (remove -p in the Terminal for that mode).")
            ],
            examples: [
                ex("Dictionary attack", ["wordlist": "/usr/share/wordlists/rockyou.txt", "zipfile": "/home/kali/archive.zip", "extra": ""])
            ],
            notes: ["fcrackzip's -D dictionary mode uses the wordlist passed with -p."],
            caution: "Only test ZIP archives you own or are explicitly authorized to audit.",
            icon: "doc.zipper"
        ),

        // MARK: Exploitation
        Tool(
            id: "msfconsole",
            name: "Metasploit Console",
            binary: "msfconsole",
            category: .exploitation,
            summary: "Open the interactive Metasploit Framework console for scoped exploitation work.",
            commandTemplate: "msfconsole {extra}",
            parameters: [
                extra("-q", "Default -q starts the console quietly. Add -n to skip database setup if startup is slow.")
            ],
            examples: [
                ex("Quiet console", ["extra": "-q"]),
                ex("Console without database init", ["extra": "-q -n"])
            ],
            notes: [
                "Interactive console. Try: search <term>, use <module>, info, set RHOSTS <authorized target>, run.",
                "Type exit or press Ctrl+C to leave.",
                "The first launch can take a little while while Metasploit initializes."
            ],
            caution: "Metasploit modules can exploit systems and change data. Use them only against assets in your authorized scope.",
            icon: "bolt.fill"
        ),
        Tool(
            id: "msfvenom",
            name: "msfvenom Payload Builder",
            binary: "msfvenom",
            category: .exploitation,
            summary: "Generate payload files for authorized lab and engagement testing.",
            commandTemplate: "msfvenom -p {payload} LHOST={lhost} LPORT={lport} -f {format} -o {output} {extra}",
            parameters: [
                textField("payload", "Payload", default: "linux/x64/shell_reverse_tcp", placeholder: "linux/x64/shell_reverse_tcp", help: "Module name, for example windows/x64/meterpreter/reverse_tcp.", required: true),
                ToolParameter(key: "lhost", label: "Callback host (LHOST)", kind: .target, placeholder: "10.0.0.5", help: "Your authorized Kali/listener address.", isRequired: true),
                textField("lport", "Callback port (LPORT)", default: "4444", placeholder: "4444", help: "Port your handler will listen on.", required: true),
                textField("format", "Output format", default: "elf", placeholder: "elf, exe, raw, c, python", help: "Common formats: elf, exe, raw, c, python, bash.", required: true),
                output("payload.elf", help: "Output file on Kali."),
                extra("", "Add -e <encoder> -i 3 for encoding, or --bad-chars '\\x00\\x0a' for a lab exercise.")
            ],
            examples: [
                ex("Linux ELF reverse TCP (lab)", ["payload": "linux/x64/shell_reverse_tcp", "lhost": "10.10.14.5", "lport": "4444", "format": "elf", "output": "payload.elf", "extra": ""]),
                ex("Windows EXE Meterpreter (lab)", ["payload": "windows/x64/meterpreter/reverse_tcp", "lhost": "10.10.14.5", "lport": "443", "format": "exe", "output": "payload.exe", "extra": ""]),
                ex("Python stub for a report", ["payload": "linux/x64/shell_reverse_tcp", "lhost": "10.10.14.5", "lport": "4444", "format": "python", "output": "payload.py", "extra": ""])
            ],
            notes: [
                "Start a matching handler (exploit/multi/handler) in msfconsole before running a reverse payload.",
                "Use only in labs or engagements where you have explicit permission to generate and test payloads."
            ],
            caution: "Payloads can give remote control of a system. Never deliver them to systems or people without explicit authorization.",
            icon: "exclamationmark.triangle.fill"
        ),
        Tool(
            id: "searchsploit",
            name: "SearchSploit",
            binary: "searchsploit",
            category: .exploitation,
            summary: "Search the local Exploit-DB database for public exploits and proof-of-concepts.",
            commandTemplate: "searchsploit {extra} {query}",
            parameters: [
                textField("query", "Search term", placeholder: "Apache 2.4.49", help: "Product, version, CVE, or platform.", required: true),
                extra("", "Add -w to show Exploit-DB links, or -m <EDB-ID> to copy an exploit into the current directory.")
            ],
            examples: [
                ex("Search a product and version", ["query": "Apache 2.4.49", "extra": ""]),
                ex("Show web links", ["query": "OpenSSH 8.2", "extra": "-w"]),
                ex("Search by CVE", ["query": "CVE-2021-41773", "extra": ""])
            ],
            notes: [
                "Update the local database from the Terminal with: sudo searchsploit -u",
                "Inspect an exploit with: searchsploit -p <EDB-ID>"
            ],
            caution: "Public exploits may crash services or be outdated. Read the code before running anything, and only use it inside your authorized scope.",
            icon: "doc.text.fill"
        ),

        // MARK: Post-Exploitation
        Tool(
            id: "enum4linux-ng",
            name: "enum4linux-ng",
            binary: "enum4linux-ng",
            category: .postExploitation,
            summary: "Enumerate Windows and Samba hosts over SMB, RPC, NetBIOS, and LDAP.",
            commandTemplate: "enum4linux-ng -A {extra} {target}",
            parameters: [
                target("192.168.1.50"),
                extra("", "Add -u user -p pass for authenticated enumeration, or -oA report to export JSON and YAML.")
            ],
            examples: [
                ex("Full unauthenticated enumeration", ["target": "192.168.56.10", "extra": ""]),
                ex("Authenticated with report export", ["target": "192.168.56.10", "extra": "-u labuser -p LabPass123 -oA enum-report"]),
                ex("JSON export", ["target": "192.168.56.10", "extra": "-oJ enum-report"])
            ],
            notes: [
                "If enum4linux-ng is missing, install it with: sudo apt install enum4linux-ng",
                "Exports are written to the current directory (the Kali home directory by default)."
            ],
            caution: "SMB/RPC/LDAP enumeration is logged by the target and may trigger lockouts or alerts. Only enumerate hosts you are authorized to assess.",
            icon: "server.rack"
        ),
        Tool(
            id: "smbclient",
            name: "smbclient Share Lister",
            binary: "smbclient",
            category: .postExploitation,
            summary: "List SMB shares on a host and test session access during authorized assessments.",
            commandTemplate: "smbclient -L //{target} {extra}",
            parameters: [
                target("192.168.1.50"),
                extra("-N", "-N tries a null session. Use -U 'DOMAIN/user%password' for an authorized account.")
            ],
            examples: [
                ex("Null session share list", ["target": "192.168.56.10", "extra": "-N"]),
                ex("Authenticated share list", ["target": "192.168.56.10", "extra": "-U 'LAB\\labuser%LabPass123'"])
            ],
            notes: [
                "Share names appear in the Sharename column.",
                "To browse a share interactively, run in the Terminal: smbclient //server/share -U user%pass"
            ],
            caution: "Only list or access shares you are authorized to assess, and do not open data outside your scope.",
            icon: "folder.fill"
        ),
        Tool(
            id: "netexec",
            name: "NetExec (nxc)",
            binary: "netexec",
            category: .postExploitation,
            summary: "Enumerate and validate access across SMB, LDAP, WinRM, and other services with authorized credentials.",
            commandTemplate: "netexec {protocol} {extra} {target} -u {username} -p {password}",
            parameters: [
                choice("protocol", "Protocol", ["smb", "ldap", "winrm", "ssh", "mssql", "rdp", "ftp"], "smb"),
                target("192.168.1.50"),
                extra("--shares", "Try --shares, --users, --groups, --sessions, or --local-auth."),
                textField("username", "Username", placeholder: "authorized username", help: "Use a known authorized account first.", required: true),
                textField("password", "Password", placeholder: "password", help: "Only credentials you are authorized to use.", required: true)
            ],
            examples: [
                ex("List SMB shares", ["protocol": "smb", "target": "192.168.56.10", "extra": "--shares", "username": "labuser", "password": "LabPass123"]),
                ex("SMB users and groups", ["protocol": "smb", "target": "192.168.56.10", "extra": "--users --groups", "username": "labuser", "password": "LabPass123"]),
                ex("Local account authentication", ["protocol": "smb", "target": "192.168.56.10", "extra": "--shares --local-auth", "username": "administrator", "password": "LabPass123"]),
                ex("LDAP enumeration", ["protocol": "ldap", "target": "192.168.56.10", "extra": "--users", "username": "labuser", "password": "LabPass123"])
            ],
            notes: [
                "Start with a known authorized account to avoid account lockouts from password guessing.",
                "Pass-the-hash is available in the Terminal: netexec smb <target> -u <user> -H <hash>"
            ],
            caution: "NetExec automates authenticated enumeration and can execute commands on Windows/AD networks. Stay strictly inside the authorized scope and avoid intrusive modules unless your rules of engagement allow them.",
            icon: "server.rack"
        ),
        Tool(
            id: "bloodhound-python",
            name: "BloodHound Collector",
            binary: "bloodhound-python",
            category: .postExploitation,
            summary: "Collect Active Directory objects and relationships for BloodHound analysis.",
            commandTemplate: "bloodhound-python -d {domain} -u {username} -p {password} -ns {dc} -c All {extra}",
            parameters: [
                textField("domain", "Domain", placeholder: "corp.example.com", help: "Active Directory domain in scope.", required: true),
                textField("username", "Username", placeholder: "authorized user", help: "Account authorized to query AD.", required: true),
                textField("password", "Password", placeholder: "password", help: "Password for the authorized account.", required: true),
                textField("dc", "Domain controller / DNS", placeholder: "10.0.0.10", help: "Domain controller IP or hostname also used as the DNS resolver.", required: true),
                extra("", "Add --zip to package the JSON output, or -k for Kerberos authentication.")
            ],
            examples: [
                ex("Collect all AD data", ["domain": "corp.example.com", "username": "labuser", "password": "LabPass123", "dc": "10.0.0.10", "extra": "--zip"]),
                ex("Kerberos collection", ["domain": "corp.example.com", "username": "labuser", "password": "LabPass123", "dc": "dc01.corp.example.com", "extra": "--zip -k"])
            ],
            notes: ["Collects users, groups, computers, and trusts. Zip files are written to the current directory on Kali for import into BloodHound."],
            caution: "Only collect Active Directory data with explicit permission from the directory owner. Collection queries are logged by domain controllers.",
            icon: "square.stack.3d.up.fill"
        ),
        Tool(
            id: "ldapsearch",
            name: "ldapsearch",
            binary: "ldapsearch",
            category: .postExploitation,
            summary: "Query an LDAP directory such as Active Directory for authorized enumeration.",
            commandTemplate: "ldapsearch -x -H ldap://{target} -b {baseDN} {extra}",
            parameters: [
                target("10.0.0.10"),
                textField("baseDN", "Base DN", placeholder: "dc=corp,dc=example,dc=com", help: "Search root in the directory.", required: true),
                extra("", "Add -D 'user@domain' -W for an authenticated search (you will be prompted for the password).")
            ],
            examples: [
                ex("Base-level query", ["target": "10.0.0.10", "baseDN": "dc=corp,dc=example,dc=com", "extra": "-s base -LLL"]),
                ex("Search for users", ["target": "10.0.0.10", "baseDN": "dc=corp,dc=example,dc=com", "extra": "'(objectClass=user)' sAMAccountName"])
            ],
            notes: [
                "Anonymous binds are often disabled. Add authorized credentials in extra arguments when needed.",
                "LDAPv3 simple binds are sent in cleartext unless you use ldaps:// (port 636)."
            ],
            caution: "Directory queries may be logged and can expose sensitive organizational data. Only query directories you are authorized to assess.",
            icon: "list.bullet.indent"
        ),
        Tool(
            id: "evil-winrm",
            name: "Evil-WinRM",
            binary: "evil-winrm",
            category: .postExploitation,
            summary: "Open an interactive PowerShell remoting session with authorized Windows credentials.",
            commandTemplate: "evil-winrm -i {target} -u {username} -p {password} {extra}",
            parameters: [
                target("192.168.1.50"),
                textField("username", "Username", placeholder: "authorized user", help: "Account authorized to use WinRM on the target.", required: true),
                textField("password", "Password", placeholder: "password", help: "Only credentials you are authorized to use.", required: true),
                extra("", "Add -S for SSL (5986), or -P <port> for a custom WinRM port.")
            ],
            examples: [
                ex("WinRM session", ["target": "192.168.56.10", "username": "labadmin", "password": "LabPass123", "extra": ""]),
                ex("WinRM over SSL", ["target": "192.168.56.10", "username": "labadmin", "password": "LabPass123", "extra": "-S"])
            ],
            notes: ["Opens an interactive PowerShell session. Type exit to leave.", "Requires WinRM (TCP 5985, or 5986 for SSL) to be reachable."],
            caution: "Remote command execution is highly invasive. Use only on systems you are explicitly authorized to administer or test.",
            icon: "terminal.fill"
        ),

        // MARK: Sniffing & Spoofing
        Tool(
            id: "tcpdump",
            name: "tcpdump",
            binary: "tcpdump",
            category: .sniffing,
            summary: "Capture and display network packets on an interface with a BPF filter.",
            commandTemplate: "sudo tcpdump -i {interface} -nn {extra}",
            parameters: [
                textField("interface", "Interface", default: "any", placeholder: "any, eth0, wlan0", help: "Use any to capture on all interfaces, or name a specific one.", required: true),
                extra("", "BPF capture filter, for example port 53 or host 10.0.0.5. Add -c 20 to stop after 20 packets, or -w capture.pcap to save.")
            ],
            examples: [
                ex("DNS traffic, 20 packets", ["interface": "any", "extra": "port 53 -c 20"]),
                ex("Traffic to one host", ["interface": "any", "extra": "host 192.168.1.20 -c 30"]),
                ex("Save web traffic to a file", ["interface": "eth0", "extra": "tcp port 80 -w web.pcap"])
            ],
            notes: ["Press Ctrl+C to stop. Add -c 20 to limit the packet count.", "Saved .pcap files stay on the Kali host for tshark/Wireshark analysis."],
            caution: "Packet capture exposes network traffic. Only capture on networks and systems you are authorized to monitor.",
            icon: "eye.fill"
        ),
        Tool(
            id: "tshark",
            name: "tshark",
            binary: "tshark",
            category: .sniffing,
            summary: "Terminal packet analyzer, the command-line companion to Wireshark.",
            commandTemplate: "sudo tshark -i {interface} {extra}",
            parameters: [
                textField("interface", "Interface", default: "eth0", placeholder: "eth0 or any", help: "Interface to capture on.", required: true),
                extra("-c 20", "Try -c 20 for 20 packets, -f 'port 53' for a capture filter, or -V for packet details. Add -w capture.pcap to save.")
            ],
            examples: [
                ex("First 20 packets", ["interface": "eth0", "extra": "-c 20"]),
                ex("DNS packets only", ["interface": "any", "extra": "-f 'port 53' -c 20"]),
                ex("Save a capture", ["interface": "eth0", "extra": "-w capture.pcap -c 100"])
            ],
            notes: ["Press Ctrl+C to stop a capture without a packet limit."],
            caution: "Only capture traffic on networks and systems you are authorized to monitor.",
            icon: "eye.fill"
        ),
        Tool(
            id: "bettercap",
            name: "BetterCAP",
            binary: "bettercap",
            category: .sniffing,
            summary: "Interactive network recon and attack framework with modular ARP, DNS, and HTTP(S) proxies.",
            commandTemplate: "sudo bettercap -iface {interface} {extra}",
            parameters: [
                textField("interface", "Interface", default: "eth0", placeholder: "eth0", help: "Bridged interface with visibility of the target network.", required: true),
                extra("", "Add -eval 'net.probe on; net.show' to run discovery commands at startup.")
            ],
            examples: [
                ex("Interactive session", ["interface": "eth0", "extra": ""]),
                ex("Start with network discovery", ["interface": "eth0", "extra": "-eval 'net.probe on; net.show'"])
            ],
            notes: ["Interactive session. Try help, net.probe on, net.show; type exit to quit.", "Requires a bridged interface that can see the lab network."],
            caution: "BetterCAP can intercept and modify network traffic. Use only on networks you own or have explicit written permission to test.",
            icon: "antenna.radiowaves.left.and.right"
        ),
        Tool(
            id: "responder",
            name: "Responder",
            binary: "responder",
            category: .sniffing,
            summary: "Capture NetNTLM challenge-response hashes during authorized AD assessments.",
            commandTemplate: "sudo responder -I {interface} {extra}",
            parameters: [
                textField("interface", "Interface", default: "eth0", placeholder: "eth0", help: "Bridged interface that sees target broadcast traffic.", required: true),
                extra("-v", "Add -A for analyze mode (passive), or -w for the WPAD proxy.")
            ],
            examples: [
                ex("Standard lab run", ["interface": "eth0", "extra": "-v"]),
                ex("Analyze mode only", ["interface": "eth0", "extra": "-A"])
            ],
            notes: [
                "Captures NetNTLMv2 challenge-response hashes from hosts that broadcast LLMNR/NBT-NS/mDNS lookups.",
                "Logs are written under /usr/share/responder/logs on Kali. Ctrl+C stops the poisoner."
            ],
            caution: "Name-resolution poisoning disrupts other users and can poison production networks. Never run on shared or production networks without explicit authorization.",
            icon: "eye.fill"
        ),
        Tool(
            id: "ettercap",
            name: "Ettercap (text mode)",
            binary: "ettercap",
            category: .sniffing,
            summary: "Text-mode network sniffer and man-in-the-middle testing tool.",
            commandTemplate: "sudo ettercap -T -q -i {interface} {extra}",
            parameters: [
                textField("interface", "Interface", default: "eth0", placeholder: "eth0", help: "Interface on the isolated lab network.", required: true),
                extra("", "Add -M arp:remote /<gateway>// /<target>// for an ARP MITM test in your own lab, or -L capture for logging.")
            ],
            examples: [
                ex("Passive text-mode sniffing", ["interface": "eth0", "extra": "-L ettercap-capture"]),
                ex("ARP MITM in an isolated lab", ["interface": "eth0", "extra": "-M arp:remote /192.168.56.1// /192.168.56.10//"])
            ],
            notes: ["Text-mode keyboard shortcuts require the terminal to stay focused. Press q or Ctrl+C to quit.", "Test ARP spoofing only in isolated lab networks you control."],
            caution: "Traffic interception and ARP poisoning can disrupt networks and expose sensitive data. Use only with explicit authorization.",
            icon: "eye.fill"
        ),
        Tool(
            id: "macchanger",
            name: "MAC Changer",
            binary: "macchanger",
            category: .sniffing,
            summary: "View or change the MAC address of a Kali network interface.",
            commandTemplate: "sudo macchanger -r {interface}",
            parameters: [
                textField("interface", "Interface", default: "eth0", placeholder: "eth0 or wlan0", help: "Interface to modify. Changing it briefly drops connectivity.", required: true)
            ],
            examples: [
                ex("Random MAC on eth0", ["interface": "eth0"]),
                ex("Random MAC on wlan0", ["interface": "wlan0"])
            ],
            notes: ["-r assigns a random vendor MAC. Restore the original from the Terminal with: sudo macchanger -p <interface>"],
            caution: "Only change MAC addresses on interfaces and networks you are authorized to test. Some networks block unknown MACs.",
            icon: "network"
        ),

        // MARK: Wireless
        Tool(
            id: "airmon-ng",
            name: "airmon-ng",
            binary: "airmon-ng",
            category: .wireless,
            summary: "Start, stop, or check monitor mode on a compatible wireless adapter.",
            commandTemplate: "sudo airmon-ng {action} {interface}",
            parameters: [
                choice("action", "Action", ["start", "stop", "check"], "start", help: "check lists adapters, start enables monitor mode, stop returns to managed mode."),
                textField("interface", "Interface", default: "wlan0", placeholder: "wlan0", help: "Wireless interface (use check first to find its name).", required: true)
            ],
            examples: [
                ex("Check adapters and processes", ["action": "check", "interface": "wlan0"]),
                ex("Start monitor mode", ["action": "start", "interface": "wlan0"]),
                ex("Stop monitor mode", ["action": "stop", "interface": "wlan0mon"])
            ],
            notes: ["Run check first, then start to create a monitor-mode interface (often wlan0mon).", "Requires a compatible USB Wi-Fi adapter. A Docker container needs that adapter passed through explicitly."],
            caution: "Monitor mode takes the adapter off its managed network. Use a dedicated adapter you own.",
            icon: "wifi"
        ),
        Tool(
            id: "airodump-ng",
            name: "airodump-ng",
            binary: "airodump-ng",
            category: .wireless,
            summary: "Capture nearby wireless frames and save handshakes for authorized Wi-Fi testing.",
            commandTemplate: "sudo airodump-ng {extra} {interface}",
            parameters: [
                textField("interface", "Monitor interface", default: "wlan0mon", placeholder: "wlan0mon", help: "Interface in monitor mode (from airmon-ng).", required: true),
                extra("", "Add -w /home/kali/capture to save, or --bssid <BSSID> --channel <n> to focus on one access point.")
            ],
            examples: [
                ex("Scan nearby networks", ["interface": "wlan0mon", "extra": ""]),
                ex("Save a capture", ["interface": "wlan0mon", "extra": "-w /home/kali/capture"]),
                ex("Focus on one AP and channel", ["interface": "wlan0mon", "extra": "--bssid AA:BB:CC:DD:EE:FF --channel 6 -w /home/kali/capture"])
            ],
            notes: ["Press Ctrl+C to stop. Saved captures usually land in /home/kali/capture-01.cap.", "Only capture wireless networks you own or are authorized to test."],
            caution: "Wireless capture records radio frames from nearby networks; use only where authorized.",
            icon: "wifi"
        ),
        Tool(
            id: "aircrack-ng",
            name: "aircrack-ng",
            binary: "aircrack-ng",
            category: .wireless,
            summary: "Test captured WPA/WEP handshakes against a wordlist during authorized wireless audits.",
            commandTemplate: "aircrack-ng -w {wordlist} {extra} {capture}",
            parameters: [
                wordlist("/usr/share/wordlists/rockyou.txt"),
                fileParam("capture", "Capture file", placeholder: "/home/kali/capture-01.cap", help: "Capture file on Kali containing the handshake."),
                extra("", "Add -b <BSSID> to select one network, or -e <ESSID>.")
            ],
            examples: [
                ex("Crack a lab handshake", ["wordlist": "/usr/share/wordlists/rockyou.txt", "capture": "/home/kali/capture-01.cap", "extra": ""]),
                ex("Select one AP by BSSID", ["wordlist": "/usr/share/wordlists/rockyou.txt", "capture": "/home/kali/capture-01.cap", "extra": "-b AA:BB:CC:DD:EE:FF"])
            ],
            notes: ["Capture a WPA handshake with airodump-ng first.", "Decompress rockyou once if needed: sudo gunzip /usr/share/wordlists/rockyou.txt.gz"],
            caution: "Only test wireless networks you own or have explicit written authorization to assess.",
            icon: "lock.open.fill"
        ),
        Tool(
            id: "reaver",
            name: "Reaver (WPS)",
            binary: "reaver",
            category: .wireless,
            summary: "Audit WPS PIN strength on authorized wireless access points.",
            commandTemplate: "sudo reaver -i {interface} -b {bssid} {extra} -vv",
            parameters: [
                textField("interface", "Monitor interface", default: "wlan0mon", placeholder: "wlan0mon", help: "Interface in monitor mode.", required: true),
                textField("bssid", "Access point BSSID", placeholder: "AA:BB:CC:DD:EE:FF", help: "BSSID of an access point you own or are authorized to test.", required: true),
                extra("-d 2", "Add -d <seconds> to slow attempts, or -L to test lockout behavior.")
            ],
            examples: [
                ex("Test an authorized lab AP", ["interface": "wlan0mon", "bssid": "AA:BB:CC:DD:EE:FF", "extra": "-d 2"])
            ],
            notes: ["Targets WPS-enabled access points during authorized wireless assessments.", "Many modern access points rate-limit or lock WPS after repeated attempts."],
            caution: "WPS brute force can lock or destabilize access points. Only run against APs you own or are explicitly authorized to test.",
            icon: "wifi"
        ),

        // MARK: Forensics
        Tool(
            id: "binwalk",
            name: "Binwalk",
            binary: "binwalk",
            category: .forensics,
            summary: "Identify embedded filesystems, archives, and signatures inside firmware or images.",
            commandTemplate: "binwalk {extra} {file}",
            parameters: [
                fileParam("file", "Firmware / image file", placeholder: "/home/kali/firmware.bin", help: "Evidence or firmware file on Kali."),
                extra("", "Add -e to extract embedded files, or -E for entropy analysis.")
            ],
            examples: [
                ex("Scan firmware signatures", ["file": "/home/kali/firmware.bin", "extra": ""]),
                ex("Extract embedded contents", ["file": "/home/kali/firmware.bin", "extra": "-e"]),
                ex("Entropy analysis", ["file": "/home/kali/firmware.bin", "extra": "-E"])
            ],
            notes: ["Extracted files are written under _<filename>.extracted/ in the current directory."],
            icon: "shippingbox.fill"
        ),
        Tool(
            id: "foremost",
            name: "Foremost",
            binary: "foremost",
            category: .forensics,
            summary: "Carve files from disk images or raw evidence by file signature.",
            commandTemplate: "foremost -i {file} -o {output} {extra}",
            parameters: [
                fileParam("file", "Evidence file", placeholder: "/home/kali/evidence.dd", help: "Disk image or raw evidence file on Kali."),
                output("foremost_output", help: "Directory where carved files are written."),
                extra("", "Add -t jpg,pdf,zip to limit file types, or -v for verbose output.")
            ],
            examples: [
                ex("Carve all supported types", ["file": "/home/kali/evidence.dd", "output": "foremost_output", "extra": ""]),
                ex("Only images and documents", ["file": "/home/kali/evidence.dd", "output": "foremost_output", "extra": "-t jpg,png,pdf"])
            ],
            notes: ["The output directory is created relative to the Kali home directory unless you enter an absolute path.", "Review foremost's audit.txt inside the output directory for a summary."],
            icon: "archivebox.fill"
        ),
        Tool(
            id: "exiftool",
            name: "ExifTool",
            binary: "exiftool",
            category: .forensics,
            summary: "Read metadata and EXIF fields from images, documents, and other files.",
            commandTemplate: "exiftool {extra} {file}",
            parameters: [
                fileParam("file", "File", placeholder: "/home/kali/photo.jpg", help: "File on Kali to inspect."),
                extra("", "Add -a -G to show duplicate and grouped tags, or -json for JSON output.")
            ],
            examples: [
                ex("Show all metadata", ["file": "/home/kali/photo.jpg", "extra": ""]),
                ex("Grouped tags", ["file": "/home/kali/photo.jpg", "extra": "-a -G"]),
                ex("JSON output", ["file": "/home/kali/document.pdf", "extra": "-json"])
            ],
            notes: ["ExifTool reads metadata by default; writing tags requires explicit -overwrite_original in the Terminal."],
            icon: "photo.on.rectangle.angled"
        ),
        Tool(
            id: "steghide",
            name: "Steghide",
            binary: "steghide",
            category: .forensics,
            summary: "Extract embedded data from JPEG, BMP, WAV, and AU steganography carriers.",
            commandTemplate: "steghide extract -sf {file} {extra}",
            parameters: [
                fileParam("file", "Carrier file", placeholder: "/home/kali/image.jpg", help: "Image or audio file on Kali to inspect."),
                extra("", "Add -p '' to try an empty passphrase without a prompt, or -p passphrase for a known lab passphrase.")
            ],
            examples: [
                ex("Extract with a prompt", ["file": "/home/kali/image.jpg", "extra": ""]),
                ex("Try an empty passphrase", ["file": "/home/kali/image.jpg", "extra": "-p ''"])
            ],
            notes: ["You will be prompted for the passphrase in the terminal unless you pass -p.", "In the Terminal, embed a test file with: steghide embed -cf cover.jpg -ef secret.txt"],
            icon: "photo.fill"
        ),
        Tool(
            id: "fls",
            name: "The Sleuth Kit: fls",
            binary: "fls",
            category: .forensics,
            summary: "List allocated and deleted filesystem entries inside a disk image.",
            commandTemplate: "fls -r {extra} {image}",
            parameters: [
                fileParam("image", "Disk image", placeholder: "/home/kali/evidence.dd", help: "Disk image on Kali to examine."),
                extra("", "Add -o <sector offset> for a partition, or -p for full paths. Deleted entries are marked with *.")
            ],
            examples: [
                ex("Recursive listing", ["image": "/home/kali/evidence.dd", "extra": ""]),
                ex("Partition at offset 2048", ["image": "/home/kali/evidence.dd", "extra": "-o 2048"])
            ],
            notes: ["Extract a file found by fls from the Terminal with: icat -r evidence.dd <inode> > recovered.bin"],
            icon: "externaldrive.fill"
        ),

        // MARK: Reverse Engineering
        Tool(
            id: "radare2",
            name: "radare2",
            binary: "r2",
            category: .reverseEngineering,
            summary: "Open a binary in the interactive radare2 reverse-engineering framework.",
            commandTemplate: "r2 {extra} {file}",
            parameters: [
                fileParam("file", "Binary", placeholder: "/home/kali/challenge", help: "Binary you are authorized to analyze."),
                extra("", "Add -A to analyze on open, -d for debug mode, or -w for write mode (use with care).")
            ],
            examples: [
                ex("Open a binary", ["file": "/home/kali/challenge", "extra": ""]),
                ex("Analyze on open", ["file": "/home/kali/challenge", "extra": "-A"])
            ],
            notes: ["Interactive. Try: aaa, afl, pdf @ main, iz, q to quit.", "Use -A in extra arguments to run analysis at startup."],
            icon: "cpu"
        ),
        Tool(
            id: "rabin2",
            name: "rabin2",
            binary: "rabin2",
            category: .reverseEngineering,
            summary: "Inspect binary headers, imports, exports, symbols, sections, and strings.",
            commandTemplate: "rabin2 -I {extra} {file}",
            parameters: [
                fileParam("file", "Binary", placeholder: "/home/kali/challenge", help: "Binary you are authorized to analyze."),
                extra("", "Use -i for imports, -z for strings, -s for symbols, or -zzz for all strings.")
            ],
            examples: [
                ex("Binary info", ["file": "/home/kali/challenge", "extra": ""]),
                ex("Imports", ["file": "/home/kali/challenge", "extra": "-i"]),
                ex("All strings", ["file": "/home/kali/challenge", "extra": "-zzz"])
            ],
            notes: ["A fast first pass before disassembly: headers, imports, strings, and sections."],
            icon: "doc.text.magnifyingglass"
        ),
        Tool(
            id: "objdump",
            name: "objdump",
            binary: "objdump",
            category: .reverseEngineering,
            summary: "Disassemble a binary and inspect its code sections.",
            commandTemplate: "objdump -d {extra} {file}",
            parameters: [
                fileParam("file", "Binary", placeholder: "/home/kali/challenge", help: "Binary you are authorized to analyze."),
                extra("", "Add -M intel for Intel syntax, or -t to list symbols.")
            ],
            examples: [
                ex("Disassemble in AT&T syntax", ["file": "/home/kali/challenge", "extra": ""]),
                ex("Intel syntax", ["file": "/home/kali/challenge", "extra": "-M intel"]),
                ex("Show the symbol table", ["file": "/home/kali/challenge", "extra": "-t"])
            ],
            notes: ["Output can be very long. In the Terminal, redirect it with: objdump -d challenge > disasm.txt"],
            icon: "cpu"
        ),
        Tool(
            id: "strings",
            name: "strings",
            binary: "strings",
            category: .reverseEngineering,
            summary: "Print readable text sequences embedded in binaries, firmware, or memory dumps.",
            commandTemplate: "strings -n {minLength} {extra} {file}",
            parameters: [
                fileParam("file", "Binary / file", placeholder: "/home/kali/challenge", help: "File you are authorized to analyze."),
                textField("minLength", "Minimum length", default: "6", placeholder: "6", help: "Minimum run of printable characters.", required: true),
                extra("", "Add -e l for 16-bit little-endian strings often found in Windows binaries.")
            ],
            examples: [
                ex("Default extraction", ["file": "/home/kali/challenge", "minLength": "6", "extra": ""]),
                ex("Longer strings only", ["file": "/home/kali/firmware.bin", "minLength": "10", "extra": ""]),
                ex("Windows 16-bit strings", ["file": "/home/kali/app.exe", "minLength": "6", "extra": "-e l"])
            ],
            notes: ["Great for spotting URLs, file paths, error messages, and hard-coded secrets in authorized analysis."],
            icon: "doc.plaintext"
        )
    ]

    /// Unique executable names checked on the connected Kali host.
    static let binaries: [String] = Array(Set(all.map(\.binary))).sorted()

    static let categories: [ToolCategory] = ToolCategory.allCases.filter { category in
        all.contains { $0.category == category }
    }

    static func tools(in category: ToolCategory) -> [Tool] {
        all.filter { $0.category == category }
    }

    static func tool(id: String) -> Tool? {
        all.first { $0.id == id }
    }

    static func count(in category: ToolCategory) -> Int {
        all.reduce(0) { $0 + ($1.category == category ? 1 : 0) }
    }
}

// MARK: - Catalog definition helpers

private func ex(_ name: String, _ values: [String: String]) -> ToolExample {
    ToolExample(name: name, values: values)
}

private func target(
    _ placeholder: String = "10.0.0.5 or example.com",
    help: String? = nil
) -> ToolParameter {
    ToolParameter(
        key: "target",
        label: "Target",
        kind: .target,
        defaultValue: "",
        placeholder: placeholder,
        help: help ?? "Hostname, IP address, or URL you own or are explicitly authorized to test.",
        isRequired: true
    )
}

private func ports(
    _ defaultValue: String = "1-1000",
    help: String? = nil
) -> ToolParameter {
    ToolParameter(
        key: "ports",
        label: "Ports",
        kind: .text,
        defaultValue: defaultValue,
        placeholder: "22,80,443 or 1-1000",
        help: help ?? "Port list or range, for example 22,80,443 or 1-65535.",
        isRequired: true
    )
}

private func wordlist(
    _ defaultValue: String = "/usr/share/wordlists/rockyou.txt",
    help: String? = nil
) -> ToolParameter {
    ToolParameter(
        key: "wordlist",
        label: "Wordlist",
        kind: .text,
        defaultValue: defaultValue,
        placeholder: "/usr/share/wordlists/rockyou.txt",
        help: help ?? "Wordlist path on Kali. The file must exist on the host.",
        isRequired: true
    )
}

private func fileParam(
    _ key: String = "file",
    _ label: String = "File path",
    placeholder: String = "/home/kali/sample.bin",
    help: String? = nil
) -> ToolParameter {
    ToolParameter(
        key: key,
        label: label,
        kind: .text,
        defaultValue: "",
        placeholder: placeholder,
        help: help ?? "Path to the file on the Kali host.",
        isRequired: true
    )
}

private func output(
    _ defaultValue: String = "results.txt",
    help: String? = nil
) -> ToolParameter {
    ToolParameter(
        key: "output",
        label: "Output path",
        kind: .text,
        defaultValue: defaultValue,
        placeholder: "results.txt",
        help: help ?? "Output file on Kali. Relative paths are created in the home directory.",
        isRequired: true
    )
}

private func extra(
    _ defaultValue: String = "",
    _ help: String? = nil
) -> ToolParameter {
    ToolParameter(
        key: "extra",
        label: "Extra arguments",
        kind: .extra,
        defaultValue: defaultValue,
        placeholder: "optional flags and values",
        help: help ?? "Appended to the command exactly as typed. Do not add line breaks.",
        isRequired: false
    )
}

private func textField(
    _ key: String,
    _ label: String,
    default defaultValue: String = "",
    placeholder: String = "",
    help: String? = nil,
    required: Bool = false
) -> ToolParameter {
    ToolParameter(
        key: key,
        label: label,
        kind: .text,
        defaultValue: defaultValue,
        placeholder: placeholder,
        help: help,
        isRequired: required
    )
}

private func choice(
    _ key: String,
    _ label: String,
    _ options: [String],
    _ defaultValue: String,
    help: String? = nil
) -> ToolParameter {
    ToolParameter(
        key: key,
        label: label,
        kind: .choice(options: options),
        defaultValue: defaultValue,
        placeholder: "",
        help: help,
        isRequired: true
    )
}
