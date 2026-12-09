module circuitbreaker.dev/cb-agent

go 1.26.12

require (
	github.com/BurntSushi/toml v1.4.0
	github.com/flynn/noise v1.1.0
	// Pseudo-version on purpose: GO-2026-6278 (math/rand mask keys, regressed in v1.5.3) is
	// fixed only by commit d67f41855da4, and no release tag contains it yet. Do not move
	// back to the v1.5.3 tag; move to the first tagged release that is >= this commit.
	github.com/gorilla/websocket v1.5.4-0.20240701034025-d67f41855da4
	// v1.1.63 remains sufficient for the agent's DNS record queries.
	// SOA and CAA are the reason for the dependency at all: net.Resolver cannot query them.
	github.com/miekg/dns v1.1.63
	golang.org/x/crypto v0.60.0
)

// The x/sys version follows the security-supported x/crypto and x/net graph.
// unix is the reason for the dependency: reading the kernel neighbor cache over RTM_GETNEIGH
// needs the netlink constants and raw socket calls, and the stdlib syscall package is frozen.
require golang.org/x/sys v0.50.0

// x/net is kept current because it handles attacker-controlled network input.
// icmp + ipv4/ipv6 are the reason for the dependency: the stdlib cannot build ICMP echo
// messages, and the agent probes over unprivileged datagram ICMP with no CAP_NET_RAW.
require golang.org/x/net v0.63.0

require (
	golang.org/x/mod v0.40.0 // indirect
	golang.org/x/sync v0.22.0 // indirect
	golang.org/x/tools v0.49.0 // indirect
)
