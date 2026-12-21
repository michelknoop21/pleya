package metadata

// De adresgrens van de providerclient (K rij 28: alleen vaste hosts, geen
// redirects, geen privé-adressen).
//
// De hostnamen staan vast in de code en een redirect wordt niet gevolgd, maar
// een naam is nog geen adres: wie het DNS-antwoord voor de providerhost beheert
// of vervalst, richt de server anders alsnog op 169.254.169.254 of op een
// buurmachine. De controle zit daarom op het adres waarmee de verbinding echt
// wordt opgezet, na het opzoeken, en niet op de naam ervoor. Een controle op de
// naam gevolgd door een tweede opzoeking is te omzeilen met een wisselend
// DNS-antwoord.

import (
	"context"
	"errors"
	"net"
	"net/http"
	"net/netip"
	"net/url"
	"strings"
	"syscall"
	"time"
)

// errNonPublicAddress meldt dat een providerhost naar een adres wees dat nooit
// een publieke provider kan zijn.
var errNonPublicAddress = errors.New("providerhost wijst naar een niet-publiek adres")

var (
	sharedAddressSpace = netip.MustParsePrefix("100.64.0.0/10")
	nat64WellKnown     = netip.MustParsePrefix("64:ff9b::/96")
	sixToFour          = netip.MustParsePrefix("2002::/16")
	// Nooit een publieke provider. 198.18.0.0/15 staat er bewust niet in:
	// DNS met nep-adressen (Clash en dergelijke) laat TMDB daar landen.
	neverPublic = []netip.Prefix{
		netip.MustParsePrefix("0.0.0.0/8"),
		netip.MustParsePrefix("192.0.0.0/24"),
		netip.MustParsePrefix("240.0.0.0/4"), // ook 255.255.255.255
		netip.MustParsePrefix("fec0::/10"),   // verouderd site-local
		netip.MustParsePrefix("64:ff9b:1::/48"),
		netip.MustParsePrefix("::/96"),         // IPv4-compatible
		netip.MustParsePrefix("2001::/32"),     // Teredo, IPv4 versleuteld erin
		netip.MustParsePrefix("2001:db8::/32"), // documentatie
		netip.MustParsePrefix("100::/64"),      // discard-only
	}
)

// dialGuard bewaakt de verbindingen naar de vaste providerhosts.
type dialGuard struct {
	hosts map[string]bool
	// allowLoopback bestaat voor de tests, die tegen een nep-TMDB op 127.0.0.1
	// praten. Productiecode zet hem nooit.
	allowLoopback bool
}

func newDialGuard(bases ...*url.URL) *dialGuard {
	g := &dialGuard{hosts: map[string]bool{}}
	for _, u := range bases {
		if u != nil && u.Hostname() != "" {
			g.hosts[strings.ToLower(u.Hostname())] = true
		}
	}
	return g
}

// publicAddress zegt of een adres een publieke provider kan zijn. Alles wat
// lokaal, privé, link-local (waaronder 169.254.169.254), gedeeld (100.64/10,
// ook het bereik van mesh-VPN's), multicast of onbepaald is, valt af. Een
// NAT64- of 6to4-adres wordt beoordeeld op het IPv4-adres dat erin zit.
func publicAddress(addr netip.Addr) bool {
	addr = addr.Unmap()
	if !addr.IsValid() {
		return false
	}
	if nat64WellKnown.Contains(addr) {
		raw := addr.As16()
		return publicAddress(netip.AddrFrom4([4]byte{raw[12], raw[13], raw[14], raw[15]}))
	}
	if sixToFour.Contains(addr) {
		raw := addr.As16()
		return publicAddress(netip.AddrFrom4([4]byte{raw[2], raw[3], raw[4], raw[5]}))
	}
	for _, p := range neverPublic {
		if p.Contains(addr) {
			return false
		}
	}
	return !(addr.IsLoopback() || addr.IsPrivate() || addr.IsLinkLocalUnicast() ||
		addr.IsLinkLocalMulticast() || addr.IsInterfaceLocalMulticast() || addr.IsMulticast() ||
		addr.IsUnspecified() || sharedAddressSpace.Contains(addr))
}

// control draait vlak voor connect, met het adres dat de resolver opleverde.
func (g *dialGuard) control(_, address string, _ syscall.RawConn) error {
	ap, err := netip.ParseAddrPort(address)
	if err != nil {
		return errNonPublicAddress
	}
	addr := ap.Addr().Unmap()
	if g.allowLoopback && addr.IsLoopback() {
		return nil
	}
	if !publicAddress(addr) {
		return errNonPublicAddress
	}
	return nil
}

// dialContext bewaakt elke verbinding naar een providerhost. Een ander doel kan
// alleen de proxy uit de omgeving zijn (HTTPS_PROXY): die kiest wie de
// container draait, net als PLEYA_SERVER_PUBLIC_URL, en staat vaak op een
// privé-adres. Via een proxy ziet de server het eindadres niet; de vaste
// hostnaam en het uitblijven van redirects blijven dan de grens, en geldt de
// adresgrens dus niet: de proxy zoekt het adres op en verbindt zelf.
func (g *dialGuard) dialContext(ctx context.Context, network, address string) (net.Conn, error) {
	d := &net.Dialer{Timeout: 30 * time.Second, KeepAlive: 30 * time.Second}
	host, _, err := net.SplitHostPort(address)
	if err != nil || g.hosts[strings.ToLower(host)] {
		d.Control = g.control
	}
	return d.DialContext(ctx, network, address)
}

func (g *dialGuard) transport() *http.Transport {
	t := http.DefaultTransport.(*http.Transport).Clone()
	t.DialContext = g.dialContext
	return t
}
