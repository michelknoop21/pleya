package mediafile_test

import (
	"bytes"
	"context"
	"encoding/binary"
	"maps"
	"os"
	"os/exec"
	"path/filepath"
	"slices"
	"strings"
	"syscall"
	"testing"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/ffprobe"
	"github.com/edde746/plezy/pleya_server/internal/mediafile"
	"github.com/edde746/plezy/pleya_server/internal/nameparse"
	"github.com/edde746/plezy/pleya_server/internal/testsupport"
)

// Een extensie die de scanner opneemt en hier geen formaat heeft, zou voor elke
// gebruiker onspeelbaar zijn.
func TestEveryScannedExtensionHasAFormat(t *testing.T) {
	for _, tc := range []struct {
		what     string
		scanned  map[string]bool
		demuxers map[string][]string
	}{
		{"video", nameparse.VideoExtensions, mediafile.VideoDemuxers},
		{"ondertitel", nameparse.SubtitleExtensions, mediafile.SubtitleDemuxers},
		{"afbeelding", nameparse.ImageExtensions, mediafile.ImageDemuxers},
	} {
		scanned, known := slices.Sorted(maps.Keys(tc.scanned)), slices.Sorted(maps.Keys(tc.demuxers))
		if !slices.Equal(scanned, known) {
			t.Errorf("%s: nameparse kent %v en mediafile/formats.go %v. Vul formats.go aan en geef het formaat een voorbeeld in TestSupportedFormatsAreAccepted.", tc.what, scanned, known)
		}
	}
}

// programStarts is elke plek in de server die een ander programma start, met
// het aantal starts in dat bestand dat een bestand van de mediashare meekrijgt.
// De overige starts in die bestanden lezen geen media: een versievraag, de proef
// op hardwareversnelling, de meting van de eigen sessiemap en de back-up.
var programStarts = map[string]struct{ starts, withMedia int }{
	"../artwork/cache_io_other.go": {1, 1},
	"../artwork/cache_io_unix.go":  {1, 1},
	"../backup/pg.go":              {2, 0}, // pg_dump en psql
	"../ffprobe/ffprobe.go":        {2, 1}, // plus -version
	"../loudness/measure.go":       {1, 1},
	"../loudness/metadata.go":      {1, 1},
	"../testsupport/media.go":      {2, 0}, // maakt testmedia
	"../transcode/hwaccel.go":      {2, 0}, // -hwaccels en een proef op een testbeeld
	"../transcode/manager.go":      {2, 1}, // plus de starttijd uit de eigen sessiemap
	"../transcode/subtitles.go":    {2, 2},
}

// Elke start van een ander programma is bekend, en elke start die een geopend
// mediabestand doorgeeft, geeft ook de formaatbegrenzing mee.
//
// De test leest de broncode en telt: hij bewijst dat er geen start bij is
// gekomen zonder dat iemand hier heeft vastgelegd of die media leest, en dat
// mediafile.Input en mediafile.FormatArgs per pakket in gelijke aantallen
// voorkomen. Dat een bepaalde aanroep de juiste begrenzing voor zijn bestand
// kiest, bewijzen de tests op echte bestanden hieronder en de argumenttests van
// de pakketten zelf.
func TestEveryProgramStartIsKnownAndEveryMediaInputIsLimited(t *testing.T) {
	inputs, limits := map[string]int{}, map[string]int{}
	files, err := filepath.Glob("../*/*.go")
	if err != nil {
		t.Fatal(err)
	}
	cmd, err := filepath.Glob("../../cmd/*/*.go")
	if err != nil {
		t.Fatal(err)
	}
	seen := map[string]bool{}
	for _, name := range append(files, cmd...) {
		if strings.HasSuffix(name, "_test.go") {
			continue
		}
		raw, err := os.ReadFile(name)
		if err != nil {
			t.Fatal(err)
		}
		src := string(raw)
		starts := strings.Count(src, "exec.Command(") + strings.Count(src, "exec.CommandContext(")
		withMedia := strings.Count(src, "mediafile.Input(")
		if strings.Contains(src, "exec.Cmd{") {
			t.Errorf("%s bouwt een exec.Cmd met de hand; dat telt deze test niet", name)
		}
		if want, known := programStarts[name]; starts > 0 || withMedia > 0 || known {
			seen[name] = true
			if !known || want.starts != starts || want.withMedia != withMedia {
				t.Errorf("%s: %d programmastarts waarvan %d met een mediabestand, vastgelegd is %+v. "+
					"Leest de nieuwe start media, geef het bestand dan door met mediafile.Input en mediafile.FormatArgs; werk daarna programStarts bij.",
					name, starts, withMedia, want)
			}
		}
		inputs[filepath.Dir(name)] += withMedia
		limits[filepath.Dir(name)] += strings.Count(src, "mediafile.FormatArgs(")
	}
	for name := range programStarts {
		if !seen[name] {
			t.Errorf("%s staat in programStarts maar bestaat niet meer", name)
		}
	}
	if inputs["../transcode"] == 0 {
		t.Fatal("geen enkele aanroep gevonden; deze test kijkt op de verkeerde plek")
	}
	for dir, n := range inputs {
		if limits[dir] != n {
			t.Errorf("%s: %d keer mediafile.Input en %d keer mediafile.FormatArgs", dir, n, limits[dir])
		}
	}
}

func ffmpeg(t *testing.T, args ...string) {
	t.Helper()
	if out, err := exec.Command("ffmpeg", append([]string{"-v", "error", "-y"}, args...)...).CombinedOutput(); err != nil {
		t.Fatalf("ffmpeg %v: %v\n%s", args, err, out)
	}
}

// through draait een programma op name zoals de server dat doet: over de
// descriptor en met de begrenzing die bij de naam hoort.
func through(t *testing.T, tool, name string, before, after []string) ([]byte, error) {
	t.Helper()
	f, err := mediafile.Local(name).Open()
	if err != nil {
		t.Fatal(err)
	}
	defer f.Close()
	ctx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
	defer cancel()
	args := append([]string{"-v", "error"}, before...)
	if tool == "ffmpeg" {
		args = append(args, "-i")
	}
	cmd := exec.CommandContext(ctx, tool, append(append(args, mediafile.FirstInput()), after...)...)
	mediafile.Input(cmd, f)
	return cmd.CombinedOutput()
}

func demuxerOf(t *testing.T, name string) string {
	t.Helper()
	out, err := through(t, "ffprobe", name, append(mediafile.FormatArgs(name), "-show_entries", "format=format_name", "-of", "default=nk=1:nw=1"), nil)
	if err != nil {
		t.Fatalf("%s geweigerd: %v %s", filepath.Base(name), err, out)
	}
	return strings.TrimSpace(string(out))
}

// Voor elke extensie en elk formaat dat eronder mag zitten opent een echt bestand,
// en een film laat zich halverwege openen.
func TestSupportedFormatsAreAccepted(t *testing.T) {
	testsupport.HasFFmpeg(t)
	dir := t.TempDir()
	h264 := []string{"-c:v", "libx264", "-pix_fmt", "yuv420p", "-c:a", "aac"}
	mpeg2 := []string{"-c:v", "mpeg2video", "-c:a", "mp2"}
	video := map[string][]string{ // demuxer: hoe een voorbeeld ontstaat
		"matroska":  append(slices.Clone(h264), "-f", "matroska"),
		"mov":       append(slices.Clone(h264), "-f", "mp4"),
		"avi":       {"-c:v", "mpeg4", "-c:a", "mp3", "-f", "avi"},
		"asf":       {"-c:v", "wmv2", "-c:a", "wmav2", "-f", "asf"},
		"mpeg":      append(slices.Clone(mpeg2), "-f", "vob"),
		"mpegvideo": {"-c:v", "mpeg2video", "-an", "-f", "mpeg2video"},
		"mpegts":    append(slices.Clone(h264), "-f", "mpegts"),
		"flv":       append(slices.Clone(h264), "-f", "flv"),
		"ogg":       {"-c:v", "libtheora", "-c:a", "libvorbis", "-f", "ogg"},
	}
	special := map[string][]string{
		".webm": {"-c:v", "libvpx", "-c:a", "libopus", "-f", "webm"},
		".mov":  append(slices.Clone(h264), "-f", "mov"),
		".m2ts": append(slices.Clone(h264), "-f", "mpegts", "-mpegts_m2ts_mode", "1"),
	}
	// Wat er gewoonlijk onder de naam zit, los van formats.go opgeschreven: anders
	// maakt een verkeerd formaat daar ook hier het verkeerde voorbeeld.
	usual := map[string]string{
		".mkv": "matroska", ".webm": "matroska", ".mp4": "mov", ".m4v": "mov", ".mov": "mov",
		".avi": "avi", ".divx": "avi", ".wmv": "asf", ".mpg": "mpeg", ".mpeg": "mpeg", ".vob": "mpeg",
		".ts": "mpegts", ".m2ts": "mpegts", ".flv": "flv", ".ogv": "ogg",
		".jpg": "jpeg_pipe", ".jpeg": "jpeg_pipe", ".png": "png_pipe", ".webp": "webp_pipe",
	}
	for _, kind := range []map[string][]string{mediafile.VideoDemuxers, mediafile.ImageDemuxers} {
		for ext, demuxers := range kind {
			if !slices.Contains(demuxers, usual[ext]) {
				t.Errorf("%s: %v mist het gewone formaat %q", ext, demuxers, usual[ext])
			}
		}
	}
	prober := ffprobe.New("ffprobe", 20*time.Second)
	for ext, demuxers := range mediafile.VideoDemuxers {
		for _, demuxer := range demuxers {
			if mediafile.SubtitleDemuxers["."+demuxer] != nil {
				continue // het ingesloten bestand van TestAviKeepsItsEmbeddedSubtitleFile
			}
			how := video[demuxer]
			if special[ext] != nil {
				how = special[ext]
			}
			if how == nil {
				t.Errorf("%s (%s) heeft geen voorbeeld in deze test", ext, demuxer)
				continue
			}
			name := filepath.Join(dir, demuxer+ext)
			ffmpeg(t, append(append([]string{"-f", "lavfi", "-i", "testsrc=size=320x180:rate=25:duration=4",
				"-f", "lavfi", "-i", "sine=sample_rate=44100:duration=4", "-g", "25"}, how...), name)...)
			if got := demuxerOf(t, name); !slices.Contains(strings.Split(got, ","), demuxer) {
				t.Errorf("%s: gelezen als %q, verwacht %s", ext, got, demuxer)
			}
			res, err := prober.Probe(context.Background(), mediafile.Local(name))
			if err != nil || len(res.Streams) == 0 {
				t.Errorf("%s (%s): analyse %+v, %v", ext, demuxer, res, err)
			}
			frame, err := through(t, "ffmpeg", name, append(mediafile.FormatArgs(name), "-ss", "2"),
				[]string{"-map", "0:v:0", "-frames:v", "1", "-pix_fmt", "gray", "-f", "rawvideo", "pipe:1"})
			if err != nil || len(frame) < 320*180 {
				t.Errorf("%s (%s): zoeken gaf %d bytes, %v", ext, demuxer, len(frame), err)
			}
		}
	}

	srt := filepath.Join(dir, "bron.srt")
	testsupport.WriteFile(t, srt, "1\n00:00:01,000 --> 00:00:02,000\nhallo\n")
	for ext, demuxers := range mediafile.SubtitleDemuxers {
		name := filepath.Join(dir, "los"+ext)
		ffmpeg(t, "-i", srt, "-f", map[string]string{".srt": "srt", ".ass": "ass", ".ssa": "ass", ".vtt": "webvtt"}[ext], name)
		if got := demuxerOf(t, name); got != demuxers[0] {
			t.Errorf("%s: gelezen als %q, verwacht %s", ext, got, demuxers[0])
		}
		if out, err := through(t, "ffmpeg", name, mediafile.FormatArgs(name), []string{"-f", "srt", "pipe:1"}); err != nil || !strings.Contains(string(out), "hallo") {
			t.Errorf("%s: %q, %v", ext, out, err)
		}
	}

	image := map[string][]string{
		"jpeg_pipe": {"-c:v", "mjpeg", "-f", "image2"}, "mjpeg": {"-c:v", "mjpeg", "-f", "mjpeg"},
		"png_pipe": {"-c:v", "png", "-f", "image2"}, "apng": {"-c:v", "apng", "-f", "apng"},
		"webp_pipe": {"-c:v", "libwebp", "-f", "webp"},
	}
	for ext, demuxers := range mediafile.ImageDemuxers {
		for _, demuxer := range demuxers {
			how := image[demuxer]
			if how == nil {
				t.Errorf("%s (%s) heeft geen voorbeeld in deze test", ext, demuxer)
				continue
			}
			name := filepath.Join(dir, demuxer+ext)
			ffmpeg(t, append(append([]string{"-f", "lavfi", "-i", "testsrc=size=320x180", "-frames:v", "1"}, how...), name)...)
			if out, err := through(t, "ffmpeg", name, mediafile.FormatArgs(name), []string{"-frames:v", "1", "-f", "null", "-"}); err != nil {
				t.Errorf("%s (%s): %v %s", ext, demuxer, err, out)
			}
		}
	}
}

// Een avi draagt zijn tekstondertitel als compleet bestand (GAB2), dat ffmpeg met
// een eigen demuxer leest. Die hoort dus ook toegestaan te zijn.
func TestAviKeepsItsEmbeddedSubtitleFile(t *testing.T) {
	testsupport.HasFFmpeg(t)
	dir := t.TempDir()
	plain := filepath.Join(dir, "kaal.avi")
	ffmpeg(t, "-f", "lavfi", "-i", "testsrc=size=64x64:duration=2", "-c:v", "mpeg4", plain)
	raw, err := os.ReadFile(plain)
	if err != nil {
		t.Fatal(err)
	}
	for codec, text := range map[string]string{
		"subrip": "1\n00:00:01,000 --> 00:00:02,000\nhallo\n",
		"ass":    "[Script Info]\nScriptType: v4.00+\n\n[Events]\nFormat: Layer, Start, End, Style, Text\nDialogue: 0,0:00:01.00,0:00:02.00,Default,hallo\n",
	} {
		name := filepath.Join(dir, codec+".avi")
		if err := os.WriteFile(name, withGAB2(raw, text), 0o600); err != nil {
			t.Fatal(err)
		}
		res, err := ffprobe.New("ffprobe", 20*time.Second).Probe(context.Background(), mediafile.Local(name))
		if err != nil {
			t.Fatal(err)
		}
		if !slices.ContainsFunc(res.Streams, func(s ffprobe.Stream) bool { return s.Kind == "subtitle" && s.Codec == codec }) {
			t.Errorf("%s: sporen %+v", codec, res.Streams)
		}
	}
}

func riff(kind string, body []byte) []byte {
	out := binary.LittleEndian.AppendUint32([]byte(kind), uint32(len(body)))
	return append(append(out, body...), make([]byte, len(body)%2)...)
}

// withGAB2 geeft een avi met één spoor een tweede: een ondertitelbestand in GAB2.
func withGAB2(raw []byte, text string) []byte {
	le := binary.LittleEndian
	gab2 := le.AppendUint16([]byte("GAB2\x00"), 2)
	gab2 = append(le.AppendUint32(gab2, 4), "x\x00\x00\x00"...)
	gab2 = append(le.AppendUint32(le.AppendUint16(gab2, 4), uint32(len(text))), text...)
	header := append([]byte("txts"), make([]byte, 16)...)
	for _, v := range []uint32{1, 25, 0, 1, 0, 0, 0, 0, 0} { // schaal, tempo, begin, lengte
		header = le.AppendUint32(header, v)
	}
	each := func(b []byte, visit func(kind string, body []byte)) {
		for len(b) >= 8 {
			size := int(le.Uint32(b[4:]))
			visit(string(b[:4]), b[8:8+size])
			b = b[min(len(b), 8+size+size%2):]
		}
	}
	var out []byte
	each(raw[12:], func(kind string, body []byte) {
		switch {
		case kind == "LIST" && string(body[:4]) == "hdrl":
			list := []byte("hdrl")
			each(body[4:], func(kind string, body []byte) {
				body = slices.Clone(body)
				if kind == "avih" {
					le.PutUint32(body[24:], 2) // aantal sporen
				}
				if kind == "avih" || kind == "LIST" && string(body[:4]) == "strl" {
					list = append(list, riff(kind, body)...)
				}
			})
			strl := append([]byte("strl"), riff("strh", header)...)
			out = append(out, riff("LIST", append(list, riff("LIST", append(strl, riff("strf", nil)...))...))...)
		case kind == "LIST" && string(body[:4]) == "movi":
			out = append(out, riff("LIST", append(append([]byte("movi"), riff("01tx", gab2)...), body[4:]...))...)
		}
	})
	return riff("RIFF", append([]byte("AVI "), out...))
}

// Een lijst met verwijzingen is geen film, ondertitel of afbeelding, hoe hij ook
// heet.
func TestReferenceListsAreRefused(t *testing.T) {
	testsupport.HasFFmpeg(t)
	dir := t.TempDir()
	other := filepath.Join(dir, "ander.mp4")
	testsupport.MakeVideo(t, other, 1, "-movflags", "frag_keyframe+empty_moov+default_base_moof")
	dash := `<?xml version="1.0"?>
<MPD xmlns="urn:mpeg:dash:schema:mpd:2011" profiles="urn:mpeg:dash:profile:isoff-on-demand:2011" type="static" mediaPresentationDuration="PT1S" minBufferTime="PT1S"><Period><AdaptationSet mimeType="video/mp4"><Representation id="1" bandwidth="1000" codecs="avc1.42c00d" width="320" height="180"><BaseURL>` + other + `</BaseURL></Representation></AdaptationSet></Period></MPD>
`
	lists := map[string]string{
		"hls":        "#EXTM3U\n#EXT-X-TARGETDURATION:1\n#EXTINF:1,\n" + other + "\n#EXT-X-ENDLIST\n",
		"hls-master": "#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=1000\n" + other + "\n",
		"dash":       dash,
		"concat":     "ffconcat version 1.0\nfile ander.mp4\n",
		"sdp":        "v=0\no=- 0 0 IN IP4 127.0.0.1\ns=x\nc=IN IP4 127.0.0.1\nt=0 0\nm=video 5004 RTP/AVP 96\na=rtpmap:96 H264/90000\n",
		"vobsub":     "# VobSub index file, v7 (do not modify this line!)\nsize: 720x576\nid: nl, index: 0\ntimestamp: 00:00:01:000, filepos: 000000000\n",
		"imf":        `<CompositionPlaylist xmlns="http://www.smpte-ra.org/schemas/2067-3/2016"><Id>urn:uuid:8713c020-2489-45f5-a9f7-87be539e20b5</Id></CompositionPlaylist>`,
	}
	for kind, content := range lists {
		for _, ext := range []string{".mkv", ".srt", ".jpg"} {
			name := filepath.Join(dir, kind+ext)
			testsupport.WriteFile(t, name, content)
			if out, err := through(t, "ffprobe", name, append(mediafile.FormatArgs(name), "-show_format"), nil); err == nil {
				t.Errorf("%s als %s geaccepteerd: %s", kind, ext, out)
			}
			if out, err := through(t, "ffmpeg", name, mediafile.FormatArgs(name), []string{"-f", "null", "-"}); err == nil {
				t.Errorf("%s als %s omgezet: %s", kind, ext, out)
			}
		}
	}
	for _, kind := range slices.Sorted(maps.Keys(lists)) {
		res, err := ffprobe.New("ffprobe", 20*time.Second).Probe(context.Background(), mediafile.Local(filepath.Join(dir, kind+".mkv")))
		if err == nil {
			t.Errorf("%s: de analyse gaf %+v", kind, res)
		}
	}
	// Het voorbeeld is echt: zonder begrenzing leest ffmpeg het.
	if out, err := through(t, "ffprobe", filepath.Join(dir, "dash.mkv"), nil, nil); err != nil {
		t.Fatalf("het DASH-voorbeeld klopt niet: %v %s", err, out)
	}
}

// Een toegestane container kan een ander bestand noemen: MOV met een externe
// track, Matroska met een volgend segment. Geen van beide mag worden geopend.
// Het genoemde bestand is een fifo met een luisteraar: wie hem opent, wordt gezien.
func TestContainersDoNotOpenAnotherFile(t *testing.T) {
	testsupport.HasFFmpeg(t)
	dir := t.TempDir()
	other := filepath.Join(dir, "ander.mov")
	if err := syscall.Mkfifo(other, 0o600); err != nil {
		t.Skip(err)
	}
	// opened zegt of run de fifo opende: een schrijver zonder te wachten lukt
	// alleen als er op dat moment een lezer is.
	opened := func(run func()) bool {
		done, seen := make(chan struct{}), make(chan bool)
		go func() {
			found := false
			for {
				if f, err := os.OpenFile(other, os.O_WRONLY|syscall.O_NONBLOCK, 0); err == nil {
					f.Close()
					found = true
				}
				select {
				case <-done:
					seen <- found
					return
				case <-time.After(time.Millisecond):
				}
			}
		}()
		run()
		close(done)
		return <-seen
	}

	movie := filepath.Join(dir, "extern.mov")
	testsupport.MakeVideo(t, movie, 1)
	raw, err := os.ReadFile(movie)
	if err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(movie, withExternalTracks(t, raw, other), 0o600); err != nil {
		t.Fatal(err)
	}
	segment := filepath.Join(dir, "segment.mkv")
	title := strings.Repeat("x", len(other)+1)
	testsupport.MakeVideo(t, segment, 1, "-metadata", "title="+title)
	if raw, err = os.ReadFile(segment); err != nil {
		t.Fatal(err)
	}
	// Title (7BA9) wordt NextFilename (3E83BB): één byte langere sleutel, één
	// teken kortere waarde.
	from := append([]byte{0x7b, 0xa9, 0x80 | byte(len(title))}, title...)
	to := append([]byte{0x3e, 0x83, 0xbb, 0x80 | byte(len(other))}, other...)
	if len(title) > 126 || bytes.Count(raw, from) != 1 {
		t.Fatalf("titel van %d tekens niet gevonden", len(title))
	}
	if err := os.WriteFile(segment, bytes.Replace(raw, from, to, 1), 0o600); err != nil {
		t.Fatal(err)
	}

	if _, err := ffprobe.New("ffprobe", 5*time.Second).Probe(context.Background(), mediafile.Local(segment)); err != nil {
		t.Fatalf("het Matroska-voorbeeld is stuk: %v", err)
	}
	for _, name := range []string{movie, segment} {
		if opened(func() {
			_, _ = ffprobe.New("ffprobe", 5*time.Second).Probe(context.Background(), mediafile.Local(name))
			_, _ = through(t, "ffmpeg", name, mediafile.FormatArgs(name), []string{"-c", "copy", "-f", "null", "-"})
		}) {
			t.Errorf("%s: het andere bestand werd geopend", filepath.Base(name))
		}
	}
	// Het voorbeeld is echt: met de optie aan volgt ffmpeg het wel.
	if !opened(func() {
		_, _ = through(t, "ffprobe", movie, []string{"-enable_drefs", "1", "-use_absolute_path", "1"}, nil)
	}) {
		t.Fatal("het MOV-voorbeeld verwijst nergens heen")
	}
}

// withExternalTracks laat elke track van een MOV naar target wijzen, met een
// alias-record in plaats van "dit bestand". De moov staat achteraan, dus de
// plaats van de beelddata verschuift niet.
func withExternalTracks(t *testing.T, raw []byte, target string) []byte {
	t.Helper()
	alias := make([]byte, 4+150) // versie, vlaggen en de vaste kop van het record
	path := append([]byte(target), make([]byte, len(target)%2)...)
	alias = binary.BigEndian.AppendUint16(alias, 2) // absoluut pad
	alias = binary.BigEndian.AppendUint16(alias, uint16(len(path)))
	alias = append(alias, path...)
	alias = append(alias, 0xff, 0xff, 0, 0)
	entry := binary.BigEndian.AppendUint32(nil, uint32(8+len(alias)))
	entry = append(append(entry, "alis"...), alias...)

	replaced := 0
	var rewrite func(box []byte) []byte
	rewrite = func(boxes []byte) (out []byte) {
		for len(boxes) >= 8 {
			size := int(binary.BigEndian.Uint32(boxes))
			if size < 8 || size > len(boxes) {
				t.Fatalf("onverwachte box %q van %d", boxes[4:8], size)
			}
			kind, body := string(boxes[4:8]), boxes[8:size]
			switch kind {
			case "moov", "trak", "mdia", "minf", "dinf":
				body = rewrite(body)
			case "dref":
				body = append(slices.Clone(body[:8]), entry...)
				replaced++
			}
			out = binary.BigEndian.AppendUint32(out, uint32(8+len(body)))
			out = append(append(out, kind...), body...)
			boxes = boxes[size:]
		}
		return out
	}
	out := rewrite(raw)
	if replaced == 0 || !bytes.Contains(out, []byte("alis")) || bytes.Index(raw, []byte("moov")) < bytes.Index(raw, []byte("mdat")) {
		t.Fatalf("%d tracks aangepast", replaced)
	}
	return out
}
