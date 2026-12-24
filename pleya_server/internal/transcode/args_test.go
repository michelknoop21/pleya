package transcode_test

import (
	"slices"
	"strings"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/transcode"
)

func job(mode transcode.Mode) transcode.Job {
	return transcode.Job{
		InputPath: "/media/Film (2020)/Film.mkv", OutDir: "/transcode/s1", Mode: mode,
		AudioCodec: "aac", AudioChannels: 2,
	}
}

func TestRemuxCopiesBothTracks(t *testing.T) {
	args, err := transcode.BuildArgs(job(transcode.ModeRemux))
	if err != nil {
		t.Fatal(err)
	}
	if !slices.Contains(args, "copy") || slices.Contains(args, "libx264") || slices.Contains(args, "-c:a") {
		t.Fatalf("remux hoort alles te kopieren: %v", args)
	}
}

// Zonder +genpts schrijft ffmpeg bij het kopiëren van een bron zonder
// presentatietijden (AVI met B-frames) een afspeellijst van 0 seconden. De vlag
// is een invoeroptie en moet dus vóór -i staan, in elke modus.
func TestEveryModeGeneratesMissingTimestampsBeforeTheInput(t *testing.T) {
	for _, mode := range []transcode.Mode{transcode.ModeRemux, transcode.ModeDirectStream, transcode.ModeTranscode} {
		args, err := transcode.BuildArgs(job(mode))
		if err != nil {
			t.Fatal(err)
		}
		flag, input := slices.Index(args, "-fflags"), slices.Index(args, "-i")
		if flag < 0 || input < 0 || flag > input || args[flag+1] != "+genpts" {
			t.Fatalf("%s: -fflags +genpts hoort vóór -i: %v", mode, args)
		}
	}
}

func TestDirectStreamKeepsVideoAndConvertsAudio(t *testing.T) {
	j := job(transcode.ModeDirectStream)
	j.HEVCSource = true
	args, err := transcode.BuildArgs(j)
	if err != nil {
		t.Fatal(err)
	}
	s := strings.Join(args, " ")
	for _, want := range []string{"-c:v copy", "-tag:v hvc1", "-c:a aac", "-ac 2", "-hls_segment_type fmp4"} {
		if !strings.Contains(s, want) {
			t.Fatalf("%q ontbreekt in %s", want, s)
		}
	}
	if strings.Contains(s, "libx264") {
		t.Fatalf("direct stream mag het beeld niet coderen: %s", s)
	}
}

func TestTranscodeUsesSoftwareUnlessVAAPIAndSDR(t *testing.T) {
	soft, _ := transcode.BuildArgs(job(transcode.ModeTranscode))
	if !slices.Contains(soft, "libx264") {
		t.Fatalf("software: %v", soft)
	}

	hw := job(transcode.ModeTranscode)
	hw.HW, hw.RenderNode = transcode.HWVAAPI, "/dev/dri/renderD128"
	args, err := transcode.BuildArgs(hw)
	if err != nil {
		t.Fatal(err)
	}
	joined := strings.Join(args, " ")
	if !slices.Contains(args, "h264_vaapi") || !strings.Contains(joined, "vaapi=va:/dev/dri/renderD128") ||
		!strings.Contains(joined, "format=nv12,hwupload") || strings.Contains(joined, "-hwaccel ") {
		t.Fatalf("vaapi hoort software te decoderen en alleen te coderen op de GPU: %v", args)
	}

	// HDR gaat door de software-tonemap, ook met hardware beschikbaar.
	hw.HDR = true
	args, _ = transcode.BuildArgs(hw)
	if slices.Contains(args, "h264_vaapi") || !strings.Contains(strings.Join(args, " "), "tonemap=hable") {
		t.Fatalf("hdr: %v", args)
	}
}

func TestArgsRejectAnythingOutsideTheAllowedSet(t *testing.T) {
	for name, mut := range map[string]func(*transcode.Job){
		"audiocodec met optie erin": func(j *transcode.Job) { j.AudioCodec = "aac -f lavfi" },
		"onbekende audiocodec":      func(j *transcode.Job) { j.AudioCodec = "mp3" },
		"nul kanalen":               func(j *transcode.Job) { j.AudioChannels = 0 },
		"te veel kanalen":           func(j *transcode.Job) { j.AudioChannels = 9 },
		"onbekende modus":           func(j *transcode.Job) { j.Mode = "x" },
		"geen pad":                  func(j *transcode.Job) { j.InputPath = "" },
	} {
		j := job(transcode.ModeTranscode)
		mut(&j)
		if _, err := transcode.BuildArgs(j); err == nil {
			t.Errorf("%s werd niet geweigerd", name)
		}
	}
}

// Het invoerpad staat precies één keer in de lijst, direct na -i, en geen enkel
// ander element bevat client-invoer.
func TestInputPathAppearsOnlyAfterDashI(t *testing.T) {
	args, _ := transcode.BuildArgs(job(transcode.ModeTranscode))
	n := 0
	for i, a := range args {
		if strings.Contains(a, "Film.mkv") {
			n++
			if i == 0 || args[i-1] != "-i" {
				t.Fatalf("pad op een andere plek: %v", args)
			}
		}
	}
	if n != 1 {
		t.Fatalf("pad komt %d keer voor", n)
	}
}

// Past het geluid al, dan wordt alleen het beeld omgezet.
func TestTranscodeWithoutAudioCodecCopiesTheAudio(t *testing.T) {
	j := job(transcode.ModeTranscode)
	j.AudioCodec, j.AudioChannels = "", 0
	args, err := transcode.BuildArgs(j)
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(strings.Join(args, " "), "-c:a copy") {
		t.Fatalf("geluid niet gekopieerd: %v", args)
	}
	// Direct stream zonder doelcodec blijft een fout: daar is het geluid het werk.
	if _, err := transcode.BuildArgs(func() transcode.Job { j.Mode = transcode.ModeDirectStream; return j }()); err == nil {
		t.Fatal("direct stream zonder audiocodec werd niet geweigerd")
	}
}

func TestExplicitQualityAndAudioReachFFmpeg(t *testing.T) {
	j := job(transcode.ModeTranscode)
	j.MaxVideoBitrateKbps, j.MaxHeight = 2000, 720
	index := 3
	j.AudioStreamIndex = &index
	args, err := transcode.BuildArgs(j)
	if err != nil {
		t.Fatal(err)
	}
	joined := strings.Join(args, " ")
	for _, want := range []string{"-map 0:3", "-maxrate 2000k", "-bufsize 4000k", "min(ih,720)"} {
		if !strings.Contains(joined, want) {
			t.Fatalf("missing %q in %s", want, joined)
		}
	}
}

func TestQualityRejectsInvalidLimits(t *testing.T) {
	for _, height := range []int{-1, 4321} {
		j := job(transcode.ModeTranscode)
		j.MaxHeight, j.MaxVideoBitrateKbps = height, 2000
		if _, err := transcode.BuildArgs(j); err == nil {
			t.Fatalf("accepted height %d", height)
		}
	}
}

func TestSubtitleBurnUsesAControlledFilterFilename(t *testing.T) {
	j := job(transcode.ModeTranscode)
	j.SubtitlePath = "/cache/a'b:c,[x];/caption.srt"
	args, err := transcode.BuildArgs(j)
	if err != nil {
		t.Fatal(err)
	}
	joined := strings.Join(args, " ")
	if !strings.Contains(joined, "subtitles=subtitle") || strings.Contains(joined, j.SubtitlePath) {
		t.Fatalf("source path entered the filter: %s", joined)
	}
	j.Mode = transcode.ModeRemux
	if _, err := transcode.BuildArgs(j); err == nil {
		t.Fatal("burn silently accepted in remux")
	}
}

// Een aanvraag zonder startpositie geeft byte voor byte de argumenten van vóór
// dat veld, met alleen de begrenzing van de formaten erbij. De lijsten hieronder zijn uitgeschreven en niet afgeleid, zodat een
// wijziging aan het pad zonder startpositie hier zichtbaar wordt.
func TestZonderStartpositieZijnDeArgumentenByteVoorByteGelijk(t *testing.T) {
	kop := []string{"-nostdin", "-hide_banner", "-loglevel", "error", "-fflags", "+genpts",
		"-format_whitelist", "asf,ass,avi,flv,matroska,mov,mpeg,mpegts,mpegvideo,ogg,srt",
		"-i", "/media/Film (2020)/Film.mkv", "-map", "0:v:0", "-map", "0:a:0?", "-sn", "-dn"}
	staart := []string{"-f", "hls", "-hls_time", "4", "-hls_playlist_type", "event", "-hls_segment_type", "fmp4",
		"-hls_flags", "independent_segments+temp_file", "-hls_fmp4_init_filename", "init.mp4",
		"-hls_segment_filename", "/transcode/s1/seg_%05d.m4s", "/transcode/s1/index.m3u8"}
	for mode, midden := range map[transcode.Mode][]string{
		transcode.ModeRemux:        {"-c", "copy"},
		transcode.ModeDirectStream: {"-c:v", "copy", "-c:a", "aac", "-ac", "2", "-b:a", "128k"},
		transcode.ModeTranscode: {"-c:v", "libx264", "-preset", "veryfast", "-crf", "23", "-pix_fmt", "yuv420p",
			"-c:a", "aac", "-ac", "2", "-b:a", "128k"},
	} {
		args, err := transcode.BuildArgs(job(mode))
		if err != nil {
			t.Fatal(err)
		}
		want := slices.Concat(kop, midden, staart)
		if !slices.Equal(args, want) {
			t.Fatalf("%s zonder startpositie:\n kreeg   %q\n verwacht %q", mode, args, want)
		}
	}
}

// -ss is een invoeroptie en hoort vóór -i. Zodra een spoor gekopieerd wordt
// begint alles op het keyframe ervoor (-noaccurate_seek); alleen een volledige
// omzetting knipt precies op de positie.
func TestStartpositieStaatVoorDeInvoerEnVolgtDeModus(t *testing.T) {
	alleenBeeld := job(transcode.ModeTranscode)
	alleenBeeld.AudioCodec = ""
	for naam, c := range map[string]struct {
		job     transcode.Job
		precies bool
	}{
		"remux":                      {job(transcode.ModeRemux), false},
		"direct_stream":              {job(transcode.ModeDirectStream), false},
		"transcode":                  {job(transcode.ModeTranscode), true},
		"transcode, geluid kopieert": {alleenBeeld, false},
	} {
		c.job.StartMs = 4_200_040
		args, err := transcode.BuildArgs(c.job)
		if err != nil {
			t.Fatal(err)
		}
		ss, input := slices.Index(args, "-ss"), slices.Index(args, "-i")
		if ss < 0 || ss > input || args[ss+1] != "4200.040" {
			t.Fatalf("%s: -ss 4200.040 hoort vóór -i: %q", naam, args)
		}
		for _, vlag := range []string{"-copyts", "-start_at_zero"} {
			if i := slices.Index(args, vlag); i < 0 || i > input {
				t.Fatalf("%s: %s ontbreekt vóór -i: %q", naam, vlag, args)
			}
		}
		if slices.Contains(args, "-noaccurate_seek") == c.precies {
			t.Fatalf("%s: -noaccurate_seek klopt niet met de modus: %q", naam, args)
		}
	}
	negatief := job(transcode.ModeRemux)
	negatief.StartMs = -1
	if _, err := transcode.BuildArgs(negatief); err == nil {
		t.Fatal("een negatieve startpositie hoort een fout te geven")
	}
}
