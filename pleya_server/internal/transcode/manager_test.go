package transcode_test

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/mediafile"
	"github.com/edde746/plezy/pleya_server/internal/transcode"
)

// source maakt een kort bronbestand met AC-3 geluid, zodat direct_stream echt
// iets om te zetten heeft. De test slaat over zonder ffmpeg.
func source(t *testing.T) string {
	t.Helper()
	if _, err := exec.LookPath("ffmpeg"); err != nil {
		t.Skip("ffmpeg ontbreekt")
	}
	path := filepath.Join(t.TempDir(), "bron.mkv")
	out, err := exec.Command("ffmpeg", "-v", "error", "-f", "lavfi", "-i", "testsrc=duration=8:size=320x180:rate=25",
		"-f", "lavfi", "-i", "sine=duration=8", "-c:v", "libx264", "-preset", "ultrafast", "-c:a", "ac3", path).CombinedOutput()
	if err != nil {
		t.Fatalf("bron maken: %v: %s", err, out)
	}
	return path
}

// aviSource maakt een H.264-bron met B-frames in een AVI-container: de
// container bewaart geen presentatietijden, dus zonder +genpts kent de
// HLS-muxer de duur van een gekopieerd segment niet.
func aviSource(t *testing.T) string {
	t.Helper()
	if _, err := exec.LookPath("ffmpeg"); err != nil {
		t.Skip("ffmpeg ontbreekt")
	}
	path := filepath.Join(t.TempDir(), "bron.avi")
	out, err := exec.Command("ffmpeg", "-v", "error", "-f", "lavfi", "-i", "testsrc=duration=12:size=320x180:rate=25",
		"-f", "lavfi", "-i", "sine=duration=12", "-c:v", "libx264", "-preset", "ultrafast", "-bf", "2", "-g", "50",
		"-c:a", "mp3", path).CombinedOutput()
	if err != nil {
		t.Fatalf("avi-bron maken: %v: %s", err, out)
	}
	return path
}

func manager(t *testing.T, max int, idle time.Duration) *transcode.Manager {
	t.Helper()
	m, err := transcode.New(transcode.Options{
		Dir: t.TempDir(), Max: max, IdleTimeout: idle, StartTimeout: 40 * time.Second,
	})
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(m.Close)
	return m
}

func params(src string, mode transcode.Mode) transcode.Params {
	return transcode.Params{
		UserID: id.New(), VersionID: id.New(),
		Job: transcode.Job{Input: mediafile.Local(src), Mode: mode, AudioCodec: "aac", AudioChannels: 2},
	}
}

func TestSessionProducesPlayableHLSAndCleansUp(t *testing.T) {
	src := source(t)
	m := manager(t, 2, time.Minute)

	for _, mode := range []transcode.Mode{transcode.ModeRemux, transcode.ModeDirectStream, transcode.ModeTranscode} {
		s, err := m.Start(context.Background(), params(src, mode))
		if err != nil {
			t.Fatalf("%s: %v", mode, err)
		}
		for _, name := range []string{transcode.PlaylistName, transcode.InitName, "seg_00000.m4s"} {
			if _, err := os.Stat(filepath.Join(s.Dir, name)); err != nil {
				t.Fatalf("%s: %s ontbreekt: %v", mode, name, err)
			}
		}
		if err := m.Stop(s.ID); err != nil {
			t.Fatal(err)
		}
		if _, err := os.Stat(s.Dir); !os.IsNotExist(err) {
			t.Fatalf("%s: de sessiemap staat er nog: %v", mode, err)
		}
		if _, ok := m.Get(s.ID); ok {
			t.Fatalf("%s: de sessie is niet verwijderd", mode)
		}
	}
}

func TestThirdSessionIsBusy(t *testing.T) {
	src := source(t)
	m := manager(t, 2, time.Minute)
	for range 2 {
		if _, err := m.Start(context.Background(), params(src, transcode.ModeRemux)); err != nil {
			t.Fatal(err)
		}
	}
	if _, err := m.Start(context.Background(), params(src, transcode.ModeRemux)); !errors.Is(err, transcode.ErrBusy) {
		t.Fatalf("derde sessie gaf %v", err)
	}
	// Een sessie die stopt maakt ruimte.
	list := m.List()
	_ = m.Stop(list[0].ID)
	if _, err := m.Start(context.Background(), params(src, transcode.ModeRemux)); err != nil {
		t.Fatalf("na stoppen: %v", err)
	}
}

// Een client die verdwijnt (crash, wifi weg) stuurt geen DELETE. De sessie
// verdwijnt dan vanzelf na de inactiviteitstermijn.
func TestSessionWithoutHeartbeatIsReaped(t *testing.T) {
	src := source(t)
	m := manager(t, 1, 2*time.Second)
	s, err := m.Start(context.Background(), params(src, transcode.ModeRemux))
	if err != nil {
		t.Fatal(err)
	}
	deadline := time.Now().Add(15 * time.Second)
	for {
		if _, ok := m.Get(s.ID); !ok {
			break
		}
		if time.Now().After(deadline) {
			t.Fatal("sessie werd niet opgeruimd")
		}
		time.Sleep(200 * time.Millisecond)
	}
	if _, err := os.Stat(s.Dir); !os.IsNotExist(err) {
		t.Fatalf("map staat er nog: %v", err)
	}
}

func TestHeartbeatKeepsASessionAlive(t *testing.T) {
	src := source(t)
	m := manager(t, 1, 2*time.Second)
	s, err := m.Start(context.Background(), params(src, transcode.ModeRemux))
	if err != nil {
		t.Fatal(err)
	}
	for range 8 {
		time.Sleep(500 * time.Millisecond)
		if !m.Touch(s.ID) {
			t.Fatal("hartslag geweigerd")
		}
	}
	if _, ok := m.Get(s.ID); !ok {
		t.Fatal("sessie weg ondanks hartslag")
	}
}

func TestBrokenInputFailsWithoutLeavingASession(t *testing.T) {
	if _, err := exec.LookPath("ffmpeg"); err != nil {
		t.Skip("ffmpeg ontbreekt")
	}
	m := manager(t, 1, time.Minute)
	_, err := m.Start(context.Background(), params("/bestaat/niet.mkv", transcode.ModeRemux))
	if !errors.Is(err, transcode.ErrFailed) {
		t.Fatalf("fout %v", err)
	}
	if len(m.List()) != 0 {
		t.Fatal("een mislukte start liet een sessie achter")
	}
}

// Faalt de hardware, dan levert een tweede poging in software toch een sessie.
// De "ffmpeg" hier weigert elke aanroep met -init_hw_device en doet verder niets.
func TestHardwareFailureFallsBackToSoftware(t *testing.T) {
	src := source(t)
	real, err := exec.LookPath("ffmpeg")
	if err != nil {
		t.Skip("ffmpeg ontbreekt")
	}
	wrapper := filepath.Join(t.TempDir(), "ffmpeg")
	script := "#!/bin/sh\nfor a; do [ \"$a\" = -init_hw_device ] && { echo 'geen gpu' >&2; exit 1; }; done\nexec " + real + " \"$@\"\n"
	if err := os.WriteFile(wrapper, []byte(script), 0o755); err != nil {
		t.Fatal(err)
	}
	m, err := transcode.New(transcode.Options{
		FFmpegPath: wrapper, Dir: t.TempDir(), Max: 1, StartTimeout: 40 * time.Second,
		HW: transcode.HWVAAPI, RenderNode: "/dev/dri/renderD128",
	})
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(m.Close)

	s, err := m.Start(context.Background(), params(src, transcode.ModeTranscode))
	if err != nil {
		t.Fatalf("de terugval in software faalde: %v", err)
	}
	if s.HW != transcode.HWNone {
		t.Fatalf("sessie meldt hardware %q terwijl de GPU weigerde", s.HW)
	}
}

// Stopt iemand een sessie terwijl hij opstart, dan komt er geen sessie terug:
// geen ErrFailed en dus ook geen tweede poging in software.
func TestStopDuringStartDoesNotRestartInSoftware(t *testing.T) {
	src := source(t)
	real, err := exec.LookPath("ffmpeg")
	if err != nil {
		t.Skip("ffmpeg ontbreekt")
	}
	// Een ffmpeg die traag opstart: de manager wacht op het eerste segment.
	wrapper := filepath.Join(t.TempDir(), "ffmpeg")
	if err := os.WriteFile(wrapper, []byte("#!/bin/sh\nsleep 3\nexec "+real+" \"$@\"\n"), 0o755); err != nil {
		t.Fatal(err)
	}
	m, err := transcode.New(transcode.Options{
		FFmpegPath: wrapper, Dir: t.TempDir(), Max: 2, StartTimeout: 40 * time.Second,
		HW: transcode.HWVAAPI, RenderNode: "/dev/dri/renderD128",
	})
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(m.Close)

	done := make(chan error, 1)
	go func() {
		_, err := m.Start(context.Background(), params(src, transcode.ModeTranscode))
		done <- err
	}()
	var sid id.ID
	deadline := time.Now().Add(10 * time.Second)
	for time.Now().Before(deadline) {
		if l := m.List(); len(l) == 1 {
			sid = l[0].ID
			break
		}
		time.Sleep(50 * time.Millisecond)
	}
	if sid == id.Nil {
		t.Fatal("de sessie startte niet")
	}
	if err := m.Stop(sid); err != nil {
		t.Fatal(err)
	}
	if err := <-done; !errors.Is(err, transcode.ErrStopped) {
		t.Fatalf("start gaf %v, verwacht ErrStopped", err)
	}
	if len(m.List()) != 0 {
		t.Fatal("er staat een sessie terwijl hij gestopt was")
	}
}

// Remux en direct_stream uit een AVI gaven een afspeellijst met
// TARGETDURATION:0 en een segment van 0 s (gezien in de browserspeler, 26
// oktober 2026). De duur moet uit de volgorde van de pakketten komen.
func TestCopiedAviGivesPlaylistWithRealDurations(t *testing.T) {
	src := aviSource(t)
	m := manager(t, 2, time.Minute)
	for _, mode := range []transcode.Mode{transcode.ModeRemux, transcode.ModeDirectStream} {
		s, err := m.Start(context.Background(), params(src, mode))
		if err != nil {
			t.Fatalf("%s: %v", mode, err)
		}
		raw, err := os.ReadFile(filepath.Join(s.Dir, transcode.PlaylistName))
		if err != nil {
			t.Fatal(err)
		}
		text := string(raw)
		if strings.Contains(text, "TARGETDURATION:0") || strings.Contains(text, "EXTINF:0.000000") {
			t.Fatalf("%s: de afspeellijst heeft duur 0:\n%s", mode, text)
		}
		if !strings.Contains(text, "#EXTINF:") {
			t.Fatalf("%s: nog geen segment in de afspeellijst:\n%s", mode, text)
		}
		if err := m.Stop(s.ID); err != nil {
			t.Fatal(err)
		}
	}
}

func TestQualityOutputAndSelectedAudioAreMeasured(t *testing.T) {
	if _, err := exec.LookPath("ffmpeg"); err != nil {
		t.Skip("ffmpeg ontbreekt")
	}
	if _, err := exec.LookPath("ffprobe"); err != nil {
		t.Skip("ffprobe ontbreekt")
	}
	root := t.TempDir()
	input := filepath.Join(root, "two-audio.mkv")
	cmd := exec.Command("ffmpeg", "-v", "error", "-f", "lavfi", "-i", "testsrc=size=640x360:rate=25",
		"-f", "lavfi", "-i", "sine=sample_rate=44100", "-f", "lavfi", "-i", "anullsrc=channel_layout=stereo:sample_rate=48000",
		"-t", "2", "-map", "0:v", "-map", "1:a", "-map", "2:a", "-c:v", "libx264", "-pix_fmt", "yuv420p", "-c:a", "aac", input)
	if out, err := cmd.CombinedOutput(); err != nil {
		t.Fatalf("fixture: %v %s", err, out)
	}
	for _, height := range []int{180, 720} {
		dir := filepath.Join(root, fmt.Sprint(height))
		if err := os.Mkdir(dir, 0700); err != nil {
			t.Fatal(err)
		}
		index := 2
		args, err := transcode.BuildArgs(transcode.Job{InputPath: input, OutDir: dir, Mode: transcode.ModeTranscode,
			MaxVideoBitrateKbps: 500, MaxHeight: height, AudioStreamIndex: &index})
		if err != nil {
			t.Fatal(err)
		}
		if out, err := exec.Command("ffmpeg", args...).CombinedOutput(); err != nil {
			t.Fatalf("encode: %v %s", err, out)
		}
		out, err := exec.Command("ffprobe", "-v", "error", "-show_streams", "-of", "json", filepath.Join(dir, transcode.PlaylistName)).Output()
		if err != nil {
			t.Fatal(err)
		}
		var probe struct {
			Streams []struct {
				CodecType string `json:"codec_type"`
				Height    int    `json:"height"`
				Channels  int    `json:"channels"`
			} `json:"streams"`
		}
		if err := json.Unmarshal(out, &probe); err != nil {
			t.Fatal(err)
		}
		video, audio := false, false
		for _, stream := range probe.Streams {
			if stream.CodecType == "video" {
				video = true
				if stream.Height != min(height, 360) {
					t.Fatalf("height %d for cap %d", stream.Height, height)
				}
			}
			if stream.CodecType == "audio" {
				audio = true
				if stream.Channels != 2 {
					t.Fatalf("wrong audio: %+v", stream)
				}
			}
		}
		if !video || !audio {
			t.Fatalf("missing output streams: %s", out)
		}
	}
}

func TestTextSubtitleBurnRendersPixelsWithSpecialCachePath(t *testing.T) {
	if _, err := exec.LookPath("ffmpeg"); err != nil {
		t.Skip("ffmpeg ontbreekt")
	}
	root := t.TempDir()
	input, caption := filepath.Join(root, "black.mp4"), filepath.Join(root, "caption.srt")
	if err := os.WriteFile(caption, []byte("1\n00:00:00,000 --> 00:00:03,000\nPleya visible subtitle\n"), 0600); err != nil {
		t.Fatal(err)
	}
	out, err := exec.Command("ffmpeg", "-v", "error", "-f", "lavfi", "-i", "color=c=black:size=640x360:rate=25:duration=4", "-c:v", "libx264", "-pix_fmt", "yuv420p", input).CombinedOutput()
	if err != nil {
		t.Fatalf("fixture: %v %s", err, out)
	}
	m, err := transcode.New(transcode.Options{FFmpegPath: "ffmpeg", Dir: filepath.Join(root, "cache's: [x],;"), Max: 1})
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(m.Close)
	session, err := m.Start(context.Background(), transcode.Params{UserID: id.New(), VersionID: id.New(), Job: transcode.Job{
		Input: mediafile.Local(input), Mode: transcode.ModeTranscode, SubtitlePath: caption, MaxVideoBitrateKbps: 500, MaxHeight: 180,
	}})
	if err != nil {
		t.Fatal(err)
	}
	frame, err := exec.Command("ffmpeg", "-v", "error", "-i", filepath.Join(session.Dir, transcode.PlaylistName), "-ss", "1", "-frames:v", "1", "-pix_fmt", "gray", "-f", "rawvideo", "pipe:1").Output()
	if err != nil {
		t.Fatal(err)
	}
	if len(frame) != 320*180 {
		details, _ := exec.Command("ffprobe", "-v", "error", "-show_streams", "-show_format", "-of", "json", filepath.Join(session.Dir, transcode.PlaylistName)).CombinedOutput()
		playlist, _ := os.ReadFile(filepath.Join(session.Dir, transcode.PlaylistName))
		t.Fatalf("unexpected resolution: %d bytes; playlist %s; probe %s", len(frame), playlist, details)
	}
	bright := 0
	for _, pixel := range frame {
		if pixel > 150 {
			bright++
		}
	}
	if bright < 20 {
		t.Fatalf("caption not burned into black source: %d bright pixels", bright)
	}
}
