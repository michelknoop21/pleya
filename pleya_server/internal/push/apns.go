package push

import (
	"bytes"
	"context"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"regexp"
	"strconv"
	"time"
)

const bundleID = "nl.michelknoop.pleya"

// apnsRetention is how long Apple may keep an alert for a device it cannot
// reach (owner decision of 24 December 2026, see docs/DECISIONS.md). Apple
// keeps one alert per app and device, and cannot be told to drop it.
const apnsRetention = time.Hour

var appleID = regexp.MustCompile("^[A-Z0-9]{10}$")

type APNs struct {
	key                  *ecdsa.PrivateKey
	teamID, keyID, topic string
	environment, host    string
	client               *http.Client
	token                string
	signedAt             time.Time
	// now is the clock; nil means time.Now.
	now func() time.Time
}

// OpenAPNs reads the configuration and key from an operator-owned read-only mount.
// configDir is the server's /config: everything in it goes into each backup,
// and the backup only keeps .key and owner-only files secret.
func OpenAPNs(path, configDir string) (*APNs, error) {
	if path == "" {
		return nil, nil
	}
	var cfg struct {
		TeamID      string `json:"team_id"`
		KeyID       string `json:"key_id"`
		Environment string `json:"environment"`
	}
	data, err := os.ReadFile(path)
	if err != nil {
		return nil, errors.New("cannot read APNs configuration")
	}
	if json.Unmarshal(data, &cfg) != nil || !appleID.MatchString(cfg.TeamID) || !appleID.MatchString(cfg.KeyID) {
		return nil, errors.New("invalid APNs team or key identifier")
	}
	host := "https://api.push.apple.com"
	switch cfg.Environment {
	case "sandbox":
		host = "https://api.sandbox.push.apple.com"
	case "production":
	default:
		return nil, errors.New("invalid APNs environment")
	}
	keyPath := filepath.Join(filepath.Dir(path), "AuthKey.p8")
	if err := checkKeyFile(keyPath, configDir); err != nil {
		return nil, err
	}
	data, err = os.ReadFile(keyPath)
	if err != nil {
		return nil, errors.New("cannot read APNs key")
	}
	block, _ := pem.Decode(data)
	if block == nil || block.Type != "PRIVATE KEY" {
		return nil, errors.New("invalid APNs key")
	}
	privateKey, err := x509.ParsePKCS8PrivateKey(block.Bytes)
	key, ok := privateKey.(*ecdsa.PrivateKey)
	if err != nil || !ok || key.Curve != elliptic.P256() {
		return nil, errors.New("APNs requires a P-256 private key")
	}
	return &APNs{key: key, teamID: cfg.TeamID, keyID: cfg.KeyID, topic: bundleID,
		environment: cfg.Environment, host: host, client: &http.Client{
			Timeout:       8 * time.Second,
			CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
		}}, nil
}

func checkKeyFile(keyPath, configDir string) error {
	info, err := os.Stat(keyPath)
	if err != nil {
		return errors.New("cannot read APNs key")
	}
	if info.Mode().Perm()&0o077 != 0 {
		return fmt.Errorf("APNs key %s is readable by group or others; restrict it to the server user (chmod 600)", keyPath)
	}
	if configDir != "" {
		if rel, err := filepath.Rel(resolvePath(configDir), resolvePath(keyPath)); err == nil && filepath.IsLocal(rel) {
			return fmt.Errorf("APNs key %s is inside the config directory %s and would end up in backups; mount it elsewhere", keyPath, configDir)
		}
	}
	return nil
}

func resolvePath(path string) string {
	if resolved, err := filepath.EvalSymlinks(path); err == nil {
		return resolved
	}
	abs, _ := filepath.Abs(path)
	return abs
}

func (a *APNs) providerToken(now time.Time) (string, error) {
	if a.token != "" && now.Sub(a.signedAt) < 45*time.Minute && !now.Before(a.signedAt) {
		return a.token, nil
	}
	encode := base64.RawURLEncoding.EncodeToString
	header := fmt.Sprintf(`{"alg":"ES256","kid":%q}`, a.keyID)
	claims := fmt.Sprintf(`{"iss":%q,"iat":%d}`, a.teamID, now.Unix())
	unsigned := encode([]byte(header)) + "." + encode([]byte(claims))
	digest := sha256.Sum256([]byte(unsigned))
	r, s, err := ecdsa.Sign(rand.Reader, a.key, digest[:])
	if err != nil {
		return "", err
	}
	var signature [64]byte
	r.FillBytes(signature[:32])
	s.FillBytes(signature[32:])
	a.token = unsigned + "." + encode(signature[:])
	a.signedAt = now
	return a.token, nil
}

type outcome int

const (
	accepted outcome = iota
	retry
	invalidDevice
	rejected
)

// maxPayload is Apple's limit for an alert's JSON body.
const maxPayload = 4096

// payload is the JSON Apple sees: always the generic, localized alert. With
// sealed content it adds mutable-content and the ciphertext for the
// Notification Service Extension, unless that would exceed Apple's limit;
// then the generic alert goes alone.
func payload(locale, notificationID, installation, sealed string) []byte {
	body := "There’s something new in your library."
	if locale == "nl" {
		body = "Er staat iets nieuws in je bibliotheek."
	}
	type alert struct {
		Title string `json:"title"`
		Body  string `json:"body"`
	}
	type aps struct {
		Alert          alert `json:"alert"`
		MutableContent int   `json:"mutable-content,omitempty"`
	}
	type rich struct {
		Installation string `json:"i"`
		Content      string `json:"c"`
	}
	type message struct {
		APS            aps    `json:"aps"`
		NotificationID string `json:"notification_id"`
		Pleya          *rich  `json:"pleya,omitempty"`
	}
	msg := message{APS: aps{Alert: alert{Title: "Pleya", Body: body}}, NotificationID: notificationID}
	generic, _ := json.Marshal(msg)
	if sealed == "" {
		return generic
	}
	msg.APS.MutableContent = 1
	msg.Pleya = &rich{Installation: installation, Content: sealed}
	if out, _ := json.Marshal(msg); len(out) <= maxPayload {
		return out
	}
	return generic
}

// send returns the outcome plus the HTTP status and Apple's reason for the log.
// The installation id doubles as collapse id; sealed is the base64 rich content
// or empty. notAfter is when the queue itself gives up on this alert; the zero
// time means no such bound.
func (a *APNs) send(ctx context.Context, device, locale, notificationID, installation, sealed string, notAfter time.Time) (outcome, int, string) {
	now := time.Now()
	if a.now != nil {
		now = a.now()
	}
	token, err := a.providerToken(now)
	if err != nil {
		return retry, 0, ""
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, a.host+"/3/device/"+device,
		bytes.NewReader(payload(locale, notificationID, installation, sealed)))
	if err != nil {
		return rejected, 0, ""
	}
	req.Header.Set("Authorization", "bearer "+token)
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("apns-topic", a.topic)
	req.Header.Set("apns-push-type", "alert")
	// 10 delivers a visible alert at once; 5 waits for the device's power budget.
	req.Header.Set("apns-priority", "10")
	req.Header.Set("apns-id", notificationID)
	req.Header.Set("apns-collapse-id", installation)
	// An alert Apple holds for an unreachable device can still arrive up to
	// apnsRetention after an opt-out or a revoked session: it cannot be recalled.
	// Apple does not hold it past the moment the queue would have dropped it.
	expiration := now.Add(apnsRetention)
	if !notAfter.IsZero() && notAfter.Before(expiration) {
		expiration = notAfter
	}
	req.Header.Set("apns-expiration", strconv.FormatInt(expiration.Unix(), 10))
	resp, err := a.client.Do(req)
	if err != nil {
		return retry, 0, ""
	}
	defer resp.Body.Close()
	var failure struct{ Reason string }
	_ = json.NewDecoder(io.LimitReader(resp.Body, 4096)).Decode(&failure)
	switch {
	case resp.StatusCode == http.StatusOK:
		return accepted, resp.StatusCode, failure.Reason
	case failure.Reason == "BadDeviceToken", failure.Reason == "Unregistered", failure.Reason == "DeviceTokenNotForTopic":
		return invalidDevice, resp.StatusCode, failure.Reason
	case failure.Reason == "ExpiredProviderToken", failure.Reason == "InvalidProviderToken":
		// The provider token is at fault, not this delivery: sign a new one and retry.
		// At least 20 minutes after the last signing, natural or not: Apple
		// answers more frequent new tokens with TooManyProviderTokenUpdates,
		// and a key that stays invalid would otherwise sign one every tick.
		if now.Sub(a.signedAt) >= 20*time.Minute {
			a.token = ""
		}
		return retry, resp.StatusCode, failure.Reason
	case resp.StatusCode >= 500, resp.StatusCode == http.StatusTooManyRequests:
		return retry, resp.StatusCode, failure.Reason
	default:
		return rejected, resp.StatusCode, failure.Reason
	}
}
