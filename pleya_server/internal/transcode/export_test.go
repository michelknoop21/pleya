package transcode

// GuardDisk draait één ronde van de schijfbewaking, zoals de janitor dat elke
// seconde doet. Zo hoeft een test niet op de klok te wachten.
func (m *Manager) GuardDisk() { m.guardDisk() }

// HoldGuard zet de ronden van de janitor stil, zodat alleen de test ze draait
// en de volgorde van metingen vastligt.
func (m *Manager) HoldGuard() { m.guardHeld.Store(true) }
