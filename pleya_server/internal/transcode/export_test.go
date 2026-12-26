package transcode

// GuardDisk draait één ronde van de schijfbewaking, zoals de janitor dat elke
// seconde doet. Zo hoeft een test niet op de klok te wachten.
func (m *Manager) GuardDisk() { m.guardDisk() }

// HoldGuard zet de ronden van de janitor stil, zodat alleen de test ze draait
// en de volgorde van metingen vastligt.
func (m *Manager) HoldGuard() { m.guardHeld.Store(true) }

// OnSubtitleMiss draait f één keer, na de eerstvolgende misser in de ondertitelcache
// en vóór die aanvraag de wachtrij in gaat.
func (m *Manager) OnSubtitleMiss(f func()) {
	m.afterSubtitleMiss = func() {
		m.afterSubtitleMiss = nil
		f()
	}
}

// SubtitleWorkerIdle zegt of er geen spoor loopt of wacht.
func (m *Manager) SubtitleWorkerIdle() bool {
	m.mu.Lock()
	defer m.mu.Unlock()
	return m.subtitles.running == nil && len(m.subtitles.jobs) == 0
}
