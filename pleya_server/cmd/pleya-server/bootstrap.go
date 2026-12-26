package main

import (
	"context"
	"fmt"
	"log/slog"
	"os"
	"path/filepath"
	"slices"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/edde746/plezy/pleya_server/internal/auth"
	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/config"
	"github.com/edde746/plezy/pleya_server/internal/mediafile"
	"github.com/edde746/plezy/pleya_server/internal/metadata"
	"github.com/edde746/plezy/pleya_server/internal/mounts"
	"github.com/edde746/plezy/pleya_server/internal/scanner"
	"github.com/edde746/plezy/pleya_server/internal/transcode"
)

// ensureSetupCode drukt een verse setupcode af zolang er geen eigenaar is.
//
// Er is geen standaardwachtwoord en geen ingebouwd account. De code is
// kortlevend en eenmalig: hij vervalt bij de eerste geslaagde inwisseling en
// daarnaast vanzelf, en persistent staat hij er alleen als hash in.
func ensureSetupCode(ctx context.Context, store *auth.Store, ttl time.Duration, log *slog.Logger) error {
	required, err := store.SetupRequired(ctx)
	if err != nil {
		return err
	}
	if !required {
		return nil
	}

	code, hash, err := auth.NewSetupCode()
	if err != nil {
		return err
	}
	expires := time.Now().UTC().Add(ttl)
	if err := store.PutSetupCode(ctx, hash, expires); err != nil {
		return err
	}

	// Naar stderr en niet door de JSON-logger, zodat hij leesbaar op de console
	// staat en niet in een logaggregator belandt die iedereen mag lezen.
	fmt.Fprintf(os.Stderr,
		"\n  Pleya Server is nog niet ingericht.\n"+
			"  Setupcode: %s\n"+
			"  Geldig tot %s. Wissel hem in met POST /pleya/v1/auth/setup.\n\n",
		code, expires.Format(time.RFC3339))

	log.Info("setupcode afgedrukt", slog.Time("expires_at", expires))
	return nil
}

// skippedRootMsg is de logregel voor een root die de .env-regel noemt maar die
// gelijk is aan (S2.7) of binnen of boven (S2.8) een root van een
// db-bibliotheek ligt. Het opstarten gaat gewoon door.
const skippedRootMsg = "root valt samen met of overlapt een root van een bibliotheek in de database; de .env-regel claimt hem niet"

// syncLibraries brengt de configuratie en de database bij elkaar, en meet
// meteen het bestandssysteem onder elke root.
func syncLibraries(ctx context.Context, store *catalog.Store, cfg *config.Config, log *slog.Logger) ([]catalog.Library, error) {
	if len(cfg.Libraries) == 0 {
		// Een lege omgeving is de gewone stand zodra de bibliotheken in de
		// database worden beheerd: de sync raakt dan niets aan. Alleen zonder
		// enige bibliotheek is het een waarschuwing waard.
		existing, err := store.Libraries(ctx)
		if err != nil {
			return nil, fmt.Errorf("bibliotheken lezen: %w", err)
		}
		if len(existing) == 0 {
			log.Warn("geen bibliotheken geconfigureerd; PLEYA_SERVER_LIBRARIES is leeg en de database heeft er geen")
		} else {
			log.Info("PLEYA_SERVER_LIBRARIES is leeg; de bibliotheken staan in de database",
				slog.Int("libraries", len(existing)))
		}
		return nil, nil
	}

	specs := make([]catalog.LibrarySpec, 0, len(cfg.Libraries))
	for _, spec := range cfg.Libraries {
		out := catalog.LibrarySpec{Slug: spec.Slug, Title: spec.Title, Kind: spec.Kind}

		for _, root := range spec.Roots {
			info := mounts.Inspect(root)
			trusted := mounts.InodeTrustDefault(info.FSType)
			source := "fstype_default"

			switch cfg.InodeTrust[root] {
			case config.InodeTrustAlways:
				trusted, source = true, "config_override"
			case config.InodeTrustNever:
				trusted, source = false, "config_override"
			}

			out.Roots = append(out.Roots, catalog.RootSpec{
				Path:         root,
				FSType:       info.FSType,
				InodeTrusted: trusted,
				TrustSource:  source,
			})

			log.Info("bibliotheekroot",
				slog.String("library", spec.Slug),
				slog.String("root", root),
				slog.String("fstype", info.FSType),
				slog.Bool("exists", info.Exists),
				slog.Bool("readable", info.Readable),
				slog.Bool("mounted_read_only", info.ReadOnly),
				slog.Bool("inode_trusted", trusted),
				slog.String("inode_trust_source", source))
		}
		specs = append(specs, out)
	}

	libs, err := store.SyncLibraries(ctx, specs)
	if err != nil {
		return nil, err
	}
	for _, l := range libs {
		for _, root := range l.SkippedRoots {
			log.Info(skippedRootMsg,
				slog.String("slug", l.Slug),
				slog.String("root", root))
		}
		if l.Managed == catalog.ManagedDB {
			log.Info("bibliotheek overgenomen in de database; de .env-regel wordt genegeerd",
				slog.String("slug", l.Slug),
				slog.String("id", l.ID.String()))
			continue
		}
		log.Info("bibliotheek gereed",
			slog.String("slug", l.Slug),
			slog.String("id", l.ID.String()),
			slog.String("kind", l.Kind))
	}
	return libs, nil
}

// De drie lezers van de mediashare (catalogus, scanner en .nfo) krijgen hun
// grens hier en nergens anders: openStores, scannerOptions en mediaSidecar.
// TestEveryMediaReaderGetsTheMounts bewaakt dat geen van de drie hem kwijtraakt.

// openStores bundelt de twee opslaglagen rond dezelfde pool.
func openStores(pool *pgxpool.Pool, cfg *config.Config) (*catalog.Store, *auth.Store) {
	return catalog.NewStore(pool).WithMounts(cfg.MediaDirs), auth.NewStore(pool)
}

// scannerOptions zijn de opties van de scanner die main start.
func scannerOptions(cfg *config.Config, store *catalog.Store, prober scanner.Prober, log *slog.Logger) scanner.Options {
	return scanner.Options{
		Store:       store,
		Prober:      prober,
		Mounts:      cfg.MediaDirs,
		Logger:      log,
		Concurrency: cfg.JobWorkers,
	}
}

// mediaSidecar leest de .nfo-bestanden naast de media.
func mediaSidecar(cfg *config.Config) metadata.FSSidecar {
	return metadata.FSSidecar{Mounts: cfg.MediaDirs}
}

// warnRootsOutsideMounts meldt bij het opstarten elke bibliotheekroot die de
// server niet zal openen: een root buiten de mediamappen, of een root die zelf
// de mediamap is en een koppeling blijkt. Zonder deze regel ziet de beheerder
// alleen een bibliotheek waar niets meer uit speelt. Een root die er nu niet is
// (een share die niet gemount is) hoort hier niet bij.
func warnRootsOutsideMounts(ctx context.Context, store *catalog.Store, cfg *config.Config, log *slog.Logger) int {
	locations, err := store.AllStorageLocations(ctx)
	if err != nil {
		log.Warn("bibliotheekroots niet te controleren tegen de mediamappen", slog.String("error", err.Error()))
		return 0
	}
	refused := 0
	for _, loc := range locations {
		r, err := mediafile.Source{Mounts: cfg.MediaDirs, Root: loc.RootPath}.OpenRoot()
		if err == nil {
			r.Close()
			continue
		}
		if !mediafile.Refused(err) {
			continue
		}
		refused++
		// Twee gevallen met elk hun eigen oplossing: de root staat zelf als
		// mediamap opgegeven en is een koppeling, of hij valt onder geen enkele
		// mediamap.
		msg := "bibliotheekroot ligt niet binnen een mediamap; de server opent er niets uit. " +
			"Zet de map of de map erboven in PLEYA_SERVER_MEDIA_DIRS, of wijs de bibliotheek een root binnen een mediamap toe"
		if slices.ContainsFunc(cfg.MediaDirs, func(dir string) bool { return filepath.Clean(dir) == filepath.Clean(loc.RootPath) }) {
			msg = "bibliotheekroot is zelf een mediamap en is een koppeling; de server opent er niets uit. " +
				"Geef het echte pad op als root, of zet de map erboven in PLEYA_SERVER_MEDIA_DIRS"
		}
		log.Warn(msg,
			slog.String("library", loc.LibraryTitle),
			slog.String("root", loc.RootPath),
			slog.Any("media_dirs", cfg.MediaDirs))
	}
	return refused
}

// transcodeOptions zijn de grenzen van de omzetter uit de configuratie: het
// aantal sessies, het quotum voor nieuwe sessies en de bewaking van de schijf.
// Apart van main, zodat een test ziet dat de schijfbewaking aan staat.
func transcodeOptions(cfg *config.Config) transcode.Options {
	return transcode.Options{
		FFmpegPath: cfg.FFmpegPath, FFprobePath: cfg.FFprobePath, Dir: cfg.TranscodeDir,
		Max: cfg.TranscodeMaxSessions, QuotaBytes: cfg.TranscodeQuotaBytes, FreeSpace: transcode.DiskFree,
	}
}

// rootRefused zegt of de server uit deze root niets opent (zie mediafile).
func rootRefused(cfg *config.Config, root string) bool {
	r, err := mediafile.Source{Mounts: cfg.MediaDirs, Root: root}.OpenRoot()
	if err == nil {
		r.Close()
		return false
	}
	return mediafile.Refused(err)
}
