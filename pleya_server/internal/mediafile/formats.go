package mediafile

import (
	"path"
	"slices"
	"strings"
)

// ffmpeg herkent een bestand aan zijn inhoud en niet aan zijn naam. Sommige
// formaten zijn geen container maar een lijst met verwijzingen naar andere
// bestanden, en die opent ffmpeg dan zelf. De descriptor uit Input houdt dat niet
// tegen. Daarom krijgt elke aanroep met een bestand van de share alleen de
// demuxers mee van de formaten die de scanner opneemt.
//
// Geen van deze demuxers opent uit zichzelf een tweede bestand. Voor MOV en MP4
// (externe tracks) staat dat standaard uit in ffmpeg, en Matroska negeert
// gekoppelde segmenten; TestContainersDoNotOpenAnotherFile bewaakt dat.
//
// De sleutels horen gelijk te zijn aan de extensies in nameparse. Een extensie
// draagt meer dan één demuxer als er in de praktijk verschillende inhoud onder
// zit. De namen zijn die van ffmpeg (ffmpeg -demuxers).
var (
	VideoDemuxers = map[string][]string{
		".mkv": {"matroska"}, ".webm": {"matroska"},
		".mp4": {"mov"}, ".m4v": {"mov"}, ".mov": {"mov"},
		// Een avi kan een heel srt- of ass-bestand als ondertitelspoor dragen (GAB2);
		// ffmpeg leest dat met de demuxer ervan.
		".avi": {"avi", "srt", "ass"}, ".divx": {"avi", "srt", "ass"},
		".wmv": {"asf"},
		".mpg": {"mpeg", "mpegvideo", "mpegts"}, ".mpeg": {"mpeg", "mpegvideo", "mpegts"}, ".vob": {"mpeg"},
		".ts": {"mpegts"}, ".m2ts": {"mpegts"},
		".flv": {"flv"},
		".ogv": {"ogg"},
	}
	// Losse ondertitels. De demuxer ass leest ook SSA.
	SubtitleDemuxers = map[string][]string{
		".srt": {"srt"}, ".ass": {"ass"}, ".ssa": {"ass"}, ".vtt": {"webvtt"},
	}
	// Een jpg zonder JFIF- of EXIF-kop leest ffmpeg als mjpeg, een bewegende png
	// als apng.
	ImageDemuxers = map[string][]string{
		".jpg": {"jpeg_pipe", "mjpeg"}, ".jpeg": {"jpeg_pipe", "mjpeg"},
		".png": {"png_pipe", "apng"}, ".webp": {"webp_pipe"},
	}
)

// FormatArgs begrenst wat ffmpeg of ffprobe in dit bestand mag herkennen. De
// opties horen vóór de invoer waar ze voor gelden. De soort volgt uit de
// extensie; binnen een soort mag alles, want een avi die eigenlijk Matroska is
// komt voor en speelt gewoon.
func FormatArgs(name string) []string {
	ext := strings.ToLower(path.Ext(name))
	allowed := VideoDemuxers
	for _, kind := range []map[string][]string{SubtitleDemuxers, ImageDemuxers} {
		if kind[ext] != nil {
			allowed = kind
		}
	}
	var names []string
	for _, demuxers := range allowed {
		names = append(names, demuxers...)
	}
	slices.Sort(names)
	return []string{"-format_whitelist", strings.Join(slices.Compact(names), ",")}
}
