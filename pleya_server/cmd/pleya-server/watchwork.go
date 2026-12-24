package main

import (
	"context"
	"log/slog"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/fswatch"
	"github.com/edde746/plezy/pleya_server/internal/jobs"
)

// watchLibraries start een scan zodra er in een bibliotheekmap een mediabestand
// bij is gekomen, zodat een nieuwe titel (en de pushmelding die na de scan
// volgt) niet op de geplande ronde hoeft te wachten.
//
// Het is alleen een aanleiding voor dezelfde ronde als schedule inplant: zelfde
// job, zelfde dedupe key, dus nooit een tweede scan naast een lopende of
// wachtende. De ronde krijgt trigger "schedule", want scan_runs kent alleen
// startup, schedule en manual en een vierde waarde zou een migratie en een
// contractwijziging zijn. Een bibliotheek waarvan de periodieke ronde uit staat
// (interval 0) wordt ook niet bewaakt: automatisch scannen is daar uitgezet.
func watchLibraries(ctx context.Context, runner *jobs.Runner, store *catalog.Store, mounts []string, fallback time.Duration, log *slog.Logger) {
	fswatch.Run(ctx, watchOptions(runner, store, mounts, fallback, log))
}

func watchOptions(runner *jobs.Runner, store *catalog.Store, mounts []string, fallback time.Duration, log *slog.Logger) fswatch.Options {
	// Roots en Trigger lopen in dezelfde goroutine van fswatch.Run; libs heeft
	// daarom geen slot nodig.
	libs := map[string]catalog.Library{}
	return fswatch.Options{
		Mounts: mounts,
		Log:    log,
		Roots: func(ctx context.Context) ([]fswatch.Root, error) {
			all, err := store.Libraries(ctx)
			if err != nil {
				return nil, err
			}
			seen := make(map[string]catalog.Library, len(all))
			var roots []fswatch.Root
			for _, lib := range all {
				if effectiveScanInterval(lib, fallback) <= 0 {
					continue
				}
				locations, err := store.StorageLocations(ctx, lib.ID)
				if err != nil {
					return nil, err
				}
				key := lib.ID.String()
				seen[key] = lib
				for _, loc := range locations {
					roots = append(roots, fswatch.Root{Library: key, Path: loc.RootPath})
				}
			}
			libs = seen
			return roots, nil
		},
		Trigger: func(ctx context.Context, key string) bool {
			lib, ok := libs[key]
			if !ok {
				// De bibliotheek is weg of haar ronde staat uit: niets te doen.
				return true
			}
			queued, err := enqueueScan(ctx, runner, lib, "schedule")
			if err != nil {
				log.Error("scan inplannen mislukt",
					slog.String("library", lib.Slug), slog.String("error", err.Error()))
				return false
			}
			if queued {
				log.Info("scan ingepland",
					slog.String("library", lib.Slug), slog.String("trigger", "schedule"),
					slog.String("reason", "nieuw bestand"))
			}
			return queued
		},
	}
}
