// Package transcode voert een afspeelplan uit dat meer is dan direct play
// (PS-8, architectuur hoofdstuk 11): remux, alleen het geluid omzetten, of
// beeld en geluid omzetten, als HLS met fMP4-segmenten.
//
// De ffmpeg-argumenten zijn een vaste lijst. Het enige dat erin komt van wat
// een aanvraag kan beïnvloeden is een waarde uit een toegestane verzameling
// (codec, kanalen); een pad of vrije tekst van de client komt er nooit in.
package transcode

import (
	"fmt"
	"strconv"
	"strings"

	"github.com/edde746/plezy/pleya_server/internal/mediafile"
)

// Mode is hoe zwaar de omzetting is.
type Mode string

const (
	ModeRemux        Mode = "remux"
	ModeDirectStream Mode = "direct_stream"
	ModeTranscode    Mode = "transcode"
)

// HWAccel is de hardwareversnelling waarmee ffmpeg het beeld codeert.
type HWAccel string

const (
	HWNone  HWAccel = ""
	HWVAAPI HWAccel = "vaapi"
)

// Job is één omzetting. Alles hierin komt van de server zelf: het pad uit de
// catalogus, de modus uit de planner.
type Job struct {
	SubtitlePath        string
	SubtitleBitmap      bool
	SubtitleStreamIndex int
	MaxVideoBitrateKbps int
	MaxHeight           int
	AudioStreamIndex    *int
	// Input is het bronbestand.
	Input mediafile.Source
	// InputPath is wat ffmpeg als bron krijgt. De manager vult hier de naam van
	// de geopende descriptor in; een aanroeper laat hem leeg.
	InputPath string
	// OutDir is de map van deze sessie onder de transcodemap.
	OutDir string

	Mode Mode
	// AudioCodec is aac of eac3; AudioChannels 1 tot en met 8. Bij een transcode
	// betekent een lege AudioCodec dat het geluid gekopieerd wordt.
	AudioCodec    string
	AudioChannels int
	// HDR zegt dat de bron HDR is en het beeld naar SDR moet.
	HDR bool
	// HEVCSource zegt dat een gekopieerd beeld HEVC is en een hvc1-tag nodig heeft.
	HEVCSource bool

	HW         HWAccel
	RenderNode string // bijvoorbeeld /dev/dri/renderD128

	SegmentSeconds int

	// StartMs is de positie in de film waar de omzetting begint, in
	// milliseconden. Nul is het begin en geeft exact de argumenten van vóór dit
	// veld. Zodra een spoor gekopieerd wordt, begint de stream op het keyframe
	// ervoor; een volledige omzetting begint hooguit één frame erna.
	StartMs int64
}

// PlaylistName en InitName zijn de vaste bestandsnamen in een sessiemap.
const (
	PlaylistName   = "index.m3u8"
	InitName       = "init.mp4"
	SegmentPattern = "seg_%05d.m4s"
)

var allowedAudioCodecs = map[string]string{"aac": "aac", "eac3": "eac3"}

// BuildArgs maakt de argumentenlijst voor ffmpeg. Een ongeldige job geeft een
// fout in plaats van een lijst met iets onverwachts erin.
func BuildArgs(j Job) ([]string, error) {
	if j.InputPath == "" || j.OutDir == "" {
		return nil, fmt.Errorf("pad ontbreekt")
	}
	if j.MaxVideoBitrateKbps < 0 || j.MaxVideoBitrateKbps > 100000 || j.MaxHeight < 0 || j.MaxHeight > 4320 ||
		((j.MaxVideoBitrateKbps == 0) != (j.MaxHeight == 0)) || (j.MaxHeight > 0 && j.Mode != ModeTranscode) {
		return nil, fmt.Errorf("ongeldige kwaliteitslimieten")
	}
	audioMap := "0:a:0?"
	if j.AudioStreamIndex != nil {
		if *j.AudioStreamIndex < 0 {
			return nil, fmt.Errorf("ongeldig audiospoor")
		}
		audioMap = "0:" + strconv.Itoa(*j.AudioStreamIndex)
	}
	if j.StartMs < 0 {
		return nil, fmt.Errorf("ongeldige startpositie")
	}
	if (j.SubtitleBitmap || j.SubtitlePath != "") && j.Mode != ModeTranscode || j.SubtitleBitmap && (j.SubtitlePath != "" || j.SubtitleStreamIndex < 0) {
		return nil, fmt.Errorf("ongeldig ondertitelplan")
	}
	seg := j.SegmentSeconds
	if seg <= 0 {
		seg = 4
	}
	a := []string{"-nostdin", "-hide_banner", "-loglevel", "error"}

	hw := j.Mode == ModeTranscode && j.HW == HWVAAPI && !j.HDR
	if hw {
		if j.RenderNode == "" {
			return nil, fmt.Errorf("render node ontbreekt")
		}
		// Alleen het coderen gaat naar de GPU. Het decoderen blijft software: de
		// hardwaredecoder van een Celeron kent niet elk profiel (10 bit, sommige
		// HEVC-niveaus), en een bron die daar op stukloopt is precies de bron die
		// omgezet moet worden.
		a = append(a, "-init_hw_device", "vaapi=va:"+j.RenderNode, "-filter_hw_device", "va")
	}
	// +genpts: een AVI (of een andere container zonder presentatietijden, zoals
	// een H.264- of DivX-bron met B-frames) levert pakketten zonder PTS. Bij
	// kopiëren heeft de HLS-muxer daar geen tijd uit en schrijft hij een
	// afspeellijst met TARGETDURATION:0 en één segment van 0 s, die geen
	// speler afspeelt. ffmpeg leidt de tijden dan af uit de volgorde.
	a = append(a, "-fflags", "+genpts")
	if j.StartMs > 0 {
		// -ss vóór -i zoekt in de container en decodeert niet wat ervoor ligt.
		// -copyts met -start_at_zero houdt de tijden van de film in de segmenten:
		// daaraan meet de manager waar de stream werkelijk begint, en het filter
		// voor ingebrande ondertitels kiest zijn regels op die tijd.
		a = append(a, "-ss", fmt.Sprintf("%d.%03d", j.StartMs/1000, j.StartMs%1000))
		if j.Mode != ModeTranscode || j.AudioCodec == "" {
			// Een gekopieerd spoor begint op het keyframe vóór de positie. Zonder
			// deze vlag knipt ffmpeg het omgezette spoor wel precies af en begint
			// het beeld een stuk eerder dan het geluid.
			a = append(a, "-noaccurate_seek")
		}
		a = append(a, "-copyts", "-start_at_zero")
	}
	a = append(a, mediafile.FormatArgs(j.Input.Rel)...)
	a = append(a, "-i", j.InputPath)
	videoMap := "0:v:0"
	if j.SubtitleBitmap {
		videoMap = "[subbed]"
	}
	a = append(a, "-map", videoMap, "-map", audioMap, "-sn", "-dn")

	switch j.Mode {
	case ModeRemux:
		a = append(a, "-c", "copy")
		a = appendHEVCTag(a, j)
	case ModeDirectStream:
		a = append(a, "-c:v", "copy")
		a = appendHEVCTag(a, j)
		var err error
		if a, err = appendAudio(a, j); err != nil {
			return nil, err
		}
	case ModeTranscode:
		var filters []string
		if j.HDR {
			filters = append(filters, hdrToSDRFilter)
		}
		if j.SubtitlePath != "" && !j.SubtitleBitmap {
			// Manager links the validated cache file under this fixed name; no path enters the filter grammar.
			filters = append(filters, "subtitles=subtitle")
		}
		if j.SubtitleBitmap {
			prefix := "[0:v:0]"
			if len(filters) > 0 {
				prefix += strings.Join(filters, ",") + "[base];[base]"
			}
			// The source itself, not an extracted copy: ffmpeg shifts a second input to start at zero, which
			// would move every cue forward by the time of the first one. Bitmap tracks are always embedded.
			filters = []string{prefix + "[0:" + strconv.Itoa(j.SubtitleStreamIndex) + "]overlay=eof_action=pass:repeatlast=0"}
		}
		if j.MaxHeight > 0 {
			filters = append(filters, fmt.Sprintf("scale=-2:'trunc(min(ih,%d)/2)*2'", j.MaxHeight))
		}
		if hw {
			filters = append(filters, "format=nv12", "hwupload")
		}
		if len(filters) > 0 {
			if j.SubtitleBitmap {
				a = append(a, "-filter_complex", strings.Join(filters, ",")+"[subbed]")
			} else {
				a = append(a, "-vf", strings.Join(filters, ","))
			}
		}
		if hw {
			a = append(a, "-c:v", "h264_vaapi")
			if j.MaxVideoBitrateKbps == 0 {
				a = append(a, "-qp", "23")
			}
		} else {
			a = append(a, "-c:v", "libx264", "-preset", "veryfast", "-crf", "23", "-pix_fmt", "yuv420p")
		}

		if j.MaxVideoBitrateKbps > 0 {
			rate := strconv.Itoa(j.MaxVideoBitrateKbps) + "k"
			a = append(a, "-b:v", rate, "-maxrate", rate, "-bufsize", strconv.Itoa(2*j.MaxVideoBitrateKbps)+"k")
		}
		if j.AudioCodec == "" {
			// Het geluid past al; alleen het beeld wordt omgezet.
			a = append(a, "-c:a", "copy")
		} else {
			var err error
			if a, err = appendAudio(a, j); err != nil {
				return nil, err
			}
		}
	default:
		return nil, fmt.Errorf("onbekende modus %q", j.Mode)
	}

	a = append(a,
		"-f", "hls",
		"-hls_time", strconv.Itoa(seg),
		"-hls_playlist_type", "event",
		"-hls_segment_type", "fmp4",
		"-hls_flags", "independent_segments+temp_file",
		"-hls_fmp4_init_filename", InitName,
		"-hls_segment_filename", j.OutDir+"/"+SegmentPattern,
		j.OutDir+"/"+PlaylistName,
	)
	return a, nil
}

// hdrToSDRFilter zet HDR10 naar SDR met een tone-mapping in software.
const hdrToSDRFilter = "zscale=t=linear:npl=100,format=gbrpf32le,zscale=p=bt709,tonemap=hable:desat=0,zscale=t=bt709:m=bt709:r=tv,format=yuv420p"

func appendHEVCTag(a []string, j Job) []string {
	if j.HEVCSource {
		return append(a, "-tag:v", "hvc1")
	}
	return a
}

func appendAudio(a []string, j Job) ([]string, error) {
	codec, ok := allowedAudioCodecs[j.AudioCodec]
	if !ok {
		return nil, fmt.Errorf("audiocodec %q is niet toegestaan", j.AudioCodec)
	}
	ch := j.AudioChannels
	if ch < 1 || ch > 8 {
		return nil, fmt.Errorf("kanalen %d buiten bereik", ch)
	}
	a = append(a, "-c:a", codec, "-ac", strconv.Itoa(ch))
	if codec == "aac" {
		a = append(a, "-b:a", strconv.Itoa(64*ch)+"k")
	} else {
		a = append(a, "-b:a", strconv.Itoa(96*ch)+"k")
	}
	return a, nil
}
