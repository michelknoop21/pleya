package push

import (
	"context"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/x509"
	"encoding/pem"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func TestOpenAPNsRefusesAKeyThatWouldLeakIntoBackups(t *testing.T) {
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	der, err := x509.MarshalPKCS8PrivateKey(key)
	if err != nil {
		t.Fatal(err)
	}
	pemKey := pem.EncodeToMemory(&pem.Block{Type: "PRIVATE KEY", Bytes: der})
	root := t.TempDir()
	configDir := filepath.Join(root, "config")
	write := func(dir string, mode os.FileMode) string {
		t.Helper()
		if err := os.MkdirAll(dir, 0o700); err != nil {
			t.Fatal(err)
		}
		cfg := filepath.Join(dir, "apns.json")
		if err := os.WriteFile(cfg, []byte(`{"team_id":"AAAAAAAAAA","key_id":"BBBBBBBBBB","environment":"sandbox"}`), 0o644); err != nil {
			t.Fatal(err)
		}
		keyPath := filepath.Join(dir, "AuthKey.p8")
		if err := os.WriteFile(keyPath, pemKey, mode); err != nil {
			t.Fatal(err)
		}
		if err := os.Chmod(keyPath, mode); err != nil {
			t.Fatal(err)
		}
		return cfg
	}

	secrets := write(filepath.Join(root, "secrets"), 0o600)
	if a, err := OpenAPNs(secrets, configDir); err != nil || a == nil {
		t.Fatalf("owner-only key outside /config refused: %v", err)
	}
	if _, err := OpenAPNs(write(filepath.Join(root, "secrets"), 0o644), configDir); err == nil || !strings.Contains(err.Error(), "chmod 600") {
		t.Fatalf("world-readable key accepted: %v", err)
	}
	if _, err := OpenAPNs(write(filepath.Join(configDir, "apns"), 0o600), configDir); err == nil || !strings.Contains(err.Error(), "config directory") {
		t.Fatalf("key inside /config accepted: %v", err)
	}
}

func TestProviderTokenRejectionRetriesWithAFreshToken(t *testing.T) {
	var auths []string
	reasons := []string{"ExpiredProviderToken", "InvalidProviderToken", ""}
	apns := httptest.NewUnstartedServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		auths = append(auths, r.Header.Get("Authorization"))
		reason := reasons[len(auths)-1]
		if reason == "" {
			w.WriteHeader(http.StatusOK)
			return
		}
		w.WriteHeader(http.StatusForbidden)
		_, _ = io.WriteString(w, `{"reason":"`+reason+`"}`)
	}))
	apns.EnableHTTP2 = true
	apns.StartTLS()
	defer apns.Close()
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	a := &APNs{key: key, topic: bundleID, environment: "sandbox", host: apns.URL, client: apns.Client()}
	ctx := context.Background()
	clock := time.Date(2026, 11, 10, 12, 0, 0, 0, time.UTC)
	a.now = func() time.Time { return clock }
	for i, want := range []outcome{retry, retry, accepted} {
		if got, _, _ := a.send(ctx, "aabb", "en", "n", "c", "", time.Time{}); got != want {
			t.Fatalf("send %d: outcome %d, want %d", i, got, want)
		}
		clock = clock.Add(21 * time.Minute)
	}
	// A token signed moments ago is not replaced (Apple limits new tokens to
	// one per 20 minutes); once it is older than that, a rejection re-signs.
	if auths[0] != auths[1] {
		t.Fatal("a token signed moments ago was replaced after one rejection")
	}
	if auths[1] == auths[2] {
		t.Fatal("a rejected token older than 20 minutes was reused")
	}
}

func TestDeviceTokenNotForTopicDropsTheInstallation(t *testing.T) {
	apns := httptest.NewUnstartedServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusBadRequest)
		_, _ = io.WriteString(w, `{"reason":"DeviceTokenNotForTopic"}`)
	}))
	apns.EnableHTTP2 = true
	apns.StartTLS()
	defer apns.Close()
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	a := &APNs{key: key, topic: bundleID, environment: "sandbox", host: apns.URL, client: apns.Client()}
	if got, _, _ := a.send(context.Background(), "aabb", "en", "n", "c", "", time.Time{}); got != invalidDevice {
		t.Fatalf("outcome %d, want invalidDevice", got)
	}
}

func TestAnInvalidProviderTokenIsResignedAtMostEveryTwentyMinutes(t *testing.T) {
	var auths []string
	apns := httptest.NewUnstartedServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		auths = append(auths, r.Header.Get("Authorization"))
		w.WriteHeader(http.StatusForbidden)
		_, _ = io.WriteString(w, `{"reason":"InvalidProviderToken"}`)
	}))
	apns.EnableHTTP2 = true
	apns.StartTLS()
	defer apns.Close()
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	clock := time.Date(2026, 11, 10, 12, 0, 0, 0, time.UTC)
	a := &APNs{key: key, topic: bundleID, environment: "sandbox", host: apns.URL, client: apns.Client(),
		now: func() time.Time { return clock }}
	// Queue ticks are 30 seconds apart; a key that stays invalid keeps failing.
	for range 50 {
		if got, status, reason := a.send(context.Background(), "aabb", "en", "n", "c", "", time.Time{}); got != retry || status != http.StatusForbidden || reason != "InvalidProviderToken" {
			t.Fatalf("outcome %d, status %d, reason %q", got, status, reason)
		}
		clock = clock.Add(30 * time.Second)
	}
	distinct := map[string]bool{}
	for _, auth := range auths {
		distinct[auth] = true
	}
	// 25 minutes of rejections: the first token and one re-sign 20 minutes
	// after it was signed. Not one per tick.
	if len(distinct) != 2 {
		t.Fatalf("%d distinct provider tokens in 25 minutes, want 2", len(distinct))
	}
}

func TestAlertIsSentAtOnceAndKeptByAppleForOneHour(t *testing.T) {
	var headers http.Header
	apns := httptest.NewUnstartedServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		headers = r.Header.Clone()
		w.WriteHeader(http.StatusOK)
	}))
	apns.EnableHTTP2 = true
	apns.StartTLS()
	defer apns.Close()
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	clock := time.Date(2026, 12, 24, 12, 0, 0, 0, time.UTC)
	a := &APNs{key: key, topic: bundleID, environment: "sandbox", host: apns.URL, client: apns.Client(),
		now: func() time.Time { return clock }}
	if got, _, _ := a.send(context.Background(), "aabb", "en", "n", "installation", "", time.Time{}); got != accepted {
		t.Fatalf("outcome %d, want accepted", got)
	}
	if got := headers.Get("apns-push-type"); got != "alert" {
		t.Fatalf("apns-push-type %q, want alert", got)
	}
	// 10 is Apple's value for immediate delivery; 5 waits for the device.
	if got := headers.Get("apns-priority"); got != "10" {
		t.Fatalf("apns-priority %q, want 10", got)
	}
	// One hour after the send, in Unix seconds: 2026-12-24T13:00:00Z.
	if got := headers.Get("apns-expiration"); got != "1798117200" {
		t.Fatalf("apns-expiration %q, want 1798117200 (one hour after the send)", got)
	}
	// The stored alert is the one a later alert for this installation merges with.
	if got := headers.Get("apns-collapse-id"); got != "installation" {
		t.Fatalf("apns-collapse-id %q, want the installation id", got)
	}
	// The queue drops this alert in ten minutes: Apple may not hold it longer.
	// 2026-12-24T12:10:00Z.
	if got, _, _ := a.send(context.Background(), "aabb", "en", "n", "installation", "", clock.Add(10*time.Minute)); got != accepted {
		t.Fatalf("outcome %d, want accepted", got)
	}
	if got := headers.Get("apns-expiration"); got != "1798114200" {
		t.Fatalf("apns-expiration %q, want 1798114200 (the queue's own expiry)", got)
	}
	// A queue expiry beyond the hour does not stretch the retention.
	if got, _, _ := a.send(context.Background(), "aabb", "en", "n", "installation", "", clock.Add(20*time.Hour)); got != accepted {
		t.Fatalf("outcome %d, want accepted", got)
	}
	if got := headers.Get("apns-expiration"); got != "1798117200" {
		t.Fatalf("apns-expiration %q, want 1798117200 (one hour after the send)", got)
	}
}
