package config

import (
	"errors"
	"log/slog"
	"testing"
	"time"
)

// env bouwt een Getenv uit een map, zodat een test de procesomgeving niet raakt.
func env(pairs map[string]string) Getenv {
	return func(key string) string { return pairs[key] }
}

const validDSN = "postgres://pleya:geheim@postgres:5432/pleya"

func TestLoadDefaults(t *testing.T) {
	cfg, err := Load(env(map[string]string{"DATABASE_URL": validDSN}))
	if err != nil {
		t.Fatalf("Load gaf een fout: %v", err)
	}

	if cfg.HTTPAddr != DefaultHTTPAddr {
		t.Errorf("HTTPAddr = %q, verwacht %q", cfg.HTTPAddr, DefaultHTTPAddr)
	}
	if cfg.ConfigDir != DefaultConfigDir {
		t.Errorf("ConfigDir = %q, verwacht %q", cfg.ConfigDir, DefaultConfigDir)
	}
	if cfg.CacheDir != DefaultCacheDir {
		t.Errorf("CacheDir = %q, verwacht %q", cfg.CacheDir, DefaultCacheDir)
	}
	if cfg.TranscodeDir != DefaultTranscodeDir {
		t.Errorf("TranscodeDir = %q, verwacht %q", cfg.TranscodeDir, DefaultTranscodeDir)
	}
	if cfg.LogLevel != slog.LevelInfo {
		t.Errorf("LogLevel = %v, verwacht info", cfg.LogLevel)
	}
	if cfg.ShutdownTimeout != DefaultShutdownTimeout {
		t.Errorf("ShutdownTimeout = %v, verwacht %v", cfg.ShutdownTimeout, DefaultShutdownTimeout)
	}
	if len(cfg.MediaDirs) != 1 || cfg.MediaDirs[0] != DefaultMediaDirs {
		t.Errorf("MediaDirs = %v, verwacht [%s]", cfg.MediaDirs, DefaultMediaDirs)
	}
	if cfg.MetricsAddr != DefaultMetricsAddr {
		t.Errorf("MetricsAddr = %q, verwacht loopback %q", cfg.MetricsAddr, DefaultMetricsAddr)
	}
}

func TestMetricsAddrCanBeTurnedOffOrMoved(t *testing.T) {
	off, err := Load(env(map[string]string{"DATABASE_URL": validDSN, "PLEYA_SERVER_METRICS_ADDR": "off"}))
	if err != nil || off.MetricsAddr != "" {
		t.Fatalf("off: %q, %v", off.MetricsAddr, err)
	}
	moved, err := Load(env(map[string]string{"DATABASE_URL": validDSN, "PLEYA_SERVER_METRICS_ADDR": "10.0.0.2:9000"}))
	if err != nil || moved.MetricsAddr != "10.0.0.2:9000" {
		t.Fatalf("moved: %q, %v", moved.MetricsAddr, err)
	}
	if _, err := Load(env(map[string]string{"DATABASE_URL": validDSN, "PLEYA_SERVER_METRICS_ADDR": "geen-poort"})); err == nil {
		t.Fatal("een adres zonder poort is geweigerd moeten worden")
	}
}

// Direct scannen bij een nieuw bestand staat standaard aan: lukt het bewaken
// niet, dan valt de server zelf terug op de periodieke ronde. Uitzetten kan.
func TestScanWatchIsOnByDefaultAndCanBeTurnedOff(t *testing.T) {
	def, err := Load(env(map[string]string{"DATABASE_URL": validDSN}))
	if err != nil || !def.ScanWatch {
		t.Fatalf("standaard: %v, %v", def.ScanWatch, err)
	}
	off, err := Load(env(map[string]string{"DATABASE_URL": validDSN, "PLEYA_SERVER_SCAN_WATCH": "false"}))
	if err != nil || off.ScanWatch {
		t.Fatalf("uit: %v, %v", off.ScanWatch, err)
	}
	if _, err := Load(env(map[string]string{"DATABASE_URL": validDSN, "PLEYA_SERVER_SCAN_WATCH": "soms"})); err == nil {
		t.Fatal("een waarde die geen ja of nee is hoort geweigerd te worden")
	}
}

// De databaseverbinding is de enige instelling zonder werkende default.
func TestLoadMissingDatabaseURL(t *testing.T) {
	for name, pairs := range map[string]map[string]string{
		"ontbreekt": {},
		"leeg":      {"DATABASE_URL": ""},
		"spaties":   {"DATABASE_URL": "   "},
	} {
		t.Run(name, func(t *testing.T) {
			if _, err := Load(env(pairs)); !errors.Is(err, ErrMissingDatabaseURL) {
				t.Fatalf("fout = %v, verwacht ErrMissingDatabaseURL", err)
			}
		})
	}
}

func TestLoadInvalidAddr(t *testing.T) {
	for _, addr := range []string{"8080", "geen-poort:", "localhost:poort", ":0", ":70000", ":-1"} {
		t.Run(addr, func(t *testing.T) {
			_, err := Load(env(map[string]string{
				"DATABASE_URL":           validDSN,
				"PLEYA_SERVER_HTTP_ADDR": addr,
			}))
			if err == nil {
				t.Fatalf("Load accepteerde het ongeldige adres %q", addr)
			}
		})
	}
}

func TestLoadValidAddr(t *testing.T) {
	for _, addr := range []string{":8080", "127.0.0.1:8832", "0.0.0.0:1", "[::1]:65535"} {
		t.Run(addr, func(t *testing.T) {
			cfg, err := Load(env(map[string]string{
				"DATABASE_URL":           validDSN,
				"PLEYA_SERVER_HTTP_ADDR": addr,
			}))
			if err != nil {
				t.Fatalf("Load weigerde het geldige adres %q: %v", addr, err)
			}
			if cfg.HTTPAddr != addr {
				t.Errorf("HTTPAddr = %q, verwacht %q", cfg.HTTPAddr, addr)
			}
		})
	}
}

// De NAS heeft vijf mediamounts, dus meerdere roots is de bestaande
// werkelijkheid en geen vooruitbouwen.
func TestLoadMediaDirs(t *testing.T) {
	cfg, err := Load(env(map[string]string{
		"DATABASE_URL":            validDSN,
		"PLEYA_SERVER_MEDIA_DIRS": " /media/films , /media/series ,, /media/kids ",
	}))
	if err != nil {
		t.Fatalf("Load gaf een fout: %v", err)
	}

	want := []string{"/media/films", "/media/series", "/media/kids"}
	if len(cfg.MediaDirs) != len(want) {
		t.Fatalf("MediaDirs = %v, verwacht %v", cfg.MediaDirs, want)
	}
	for i := range want {
		if cfg.MediaDirs[i] != want[i] {
			t.Errorf("MediaDirs[%d] = %q, verwacht %q", i, cfg.MediaDirs[i], want[i])
		}
	}
}

func TestLoadMediaDirsEmpty(t *testing.T) {
	_, err := Load(env(map[string]string{
		"DATABASE_URL":            validDSN,
		"PLEYA_SERVER_MEDIA_DIRS": " , , ",
	}))
	if err == nil {
		t.Fatal("Load accepteerde een lege lijst mediamounts")
	}
}

func TestLoadLogLevel(t *testing.T) {
	for raw, want := range map[string]slog.Level{
		"debug": slog.LevelDebug,
		"INFO":  slog.LevelInfo,
		"warn":  slog.LevelWarn,
		"Error": slog.LevelError,
	} {
		t.Run(raw, func(t *testing.T) {
			cfg, err := Load(env(map[string]string{
				"DATABASE_URL":           validDSN,
				"PLEYA_SERVER_LOG_LEVEL": raw,
			}))
			if err != nil {
				t.Fatalf("Load gaf een fout: %v", err)
			}
			if cfg.LogLevel != want {
				t.Errorf("LogLevel = %v, verwacht %v", cfg.LogLevel, want)
			}
		})
	}

	if _, err := Load(env(map[string]string{
		"DATABASE_URL":           validDSN,
		"PLEYA_SERVER_LOG_LEVEL": "luidruchtig",
	})); err == nil {
		t.Error("Load accepteerde een onbekend logniveau")
	}
}

func TestLoadShutdownTimeout(t *testing.T) {
	cfg, err := Load(env(map[string]string{
		"DATABASE_URL":                  validDSN,
		"PLEYA_SERVER_SHUTDOWN_TIMEOUT": "30s",
	}))
	if err != nil {
		t.Fatalf("Load gaf een fout: %v", err)
	}
	if cfg.ShutdownTimeout != 30*time.Second {
		t.Errorf("ShutdownTimeout = %v, verwacht 30s", cfg.ShutdownTimeout)
	}

	for _, raw := range []string{"nooit", "0s", "-5s"} {
		if _, err := Load(env(map[string]string{
			"DATABASE_URL":                  validDSN,
			"PLEYA_SERVER_SHUTDOWN_TIMEOUT": raw,
		})); err == nil {
			t.Errorf("Load accepteerde de ongeldige duur %q", raw)
		}
	}
}

func TestTranscodeQuotaHasADefaultAndLimits(t *testing.T) {
	load := func(raw string) (*Config, error) {
		return Load(env(map[string]string{"DATABASE_URL": validDSN, "PLEYA_SERVER_TRANSCODE_QUOTA_GB": raw}))
	}
	for raw, want := range map[string]int64{"": 20_000_000_000, "2": 2_000_000_000, "150": 150_000_000_000} {
		if cfg, err := load(raw); err != nil || cfg.TranscodeQuotaBytes != want {
			t.Errorf("%q gaf %+v, %v", raw, cfg, err)
		}
	}
	for _, raw := range []string{"0", "1", "-5", "10001", "20GB"} {
		if _, err := load(raw); err == nil {
			t.Errorf("%q werd geaccepteerd", raw)
		}
	}
}
