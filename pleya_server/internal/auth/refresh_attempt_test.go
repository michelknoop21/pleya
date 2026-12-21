package auth_test

import (
	"bytes"
	"fmt"
	"testing"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/auth"
	"github.com/edde746/plezy/pleya_server/internal/id"
)

// Het pogingskenmerk (DEC-204, refresh-pogingskenmerk). Een toestel dat in slaap viel
// terwijl het antwoord op zijn verversing onderweg was, komt uren later terug met het
// oude token. Met hetzelfde kenmerk is dat dezelfde poging; zonder is het wat het altijd
// was. Alles hieronder speelt buiten het respijt, tenzij de test anders zegt.

const (
	attemptOfTheDevice = "Zm9vYmFyYmF6cXV4MDEyMzQ1Njc4OQ"
	attemptOfSomeone   = "YW5kZXJlLXBvZ2luZy0wMTIzNDU2Nzg5"
)

// offerAttempt biedt token aan met een pogingskenmerk; een lege tekst is geen kenmerk.
func (r *rotation) offerAttempt(token, attempt string) (auth.RefreshResult, string) {
	r.t.Helper()
	issued := r.fresh()
	var opts auth.RefreshRotation
	if attempt != "" {
		opts.AttemptHash = auth.HashRefreshAttempt(attempt)
	}
	res, err := r.store.RotateRefreshTokenWith(r.ctx, auth.HashOpaque(token), auth.HashOpaque(issued),
		r.now.Add(30*24*time.Hour), r.now, rotationGrace, opts)
	if err != nil {
		r.t.Fatal(err)
	}
	return res, issued
}

// presentAttempt is offerAttempt met een verwachte uitkomst.
func (r *rotation) presentAttempt(token, attempt string, want auth.RefreshOutcome) string {
	r.t.Helper()
	res, issued := r.offerAttempt(token, attempt)
	if res.Outcome != want {
		r.t.Fatalf("%s met kenmerk %q gaf uitkomst %d, verwacht %d", token, attempt, res.Outcome, want)
	}
	return issued
}

// replayByAttempt eist een herhaling die op het kenmerk bediend is, niet op het respijt.
func (r *rotation) replayByAttempt(token, attempt string) string {
	r.t.Helper()
	res, issued := r.offerAttempt(token, attempt)
	if res.Outcome != auth.RefreshReplayed || res.ReplayVia != auth.RefreshReplayAttempt {
		r.t.Fatalf("%s met kenmerk gaf uitkomst %d langs weg %d, verwacht een herhaling op het kenmerk", token, res.Outcome, res.ReplayVia)
	}
	if res.SessionID != r.session || res.UserID != r.user {
		r.t.Fatalf("herhaling gaf sessie %s en gebruiker %s terug", res.SessionID, res.UserID)
	}
	return issued
}

// exists zegt of er een rij voor dit token is.
func (r *rotation) exists(token string) bool {
	r.t.Helper()
	var n int
	if err := r.pool.QueryRow(r.ctx, `SELECT count(*) FROM auth_refresh_tokens WHERE token_hash = $1`, auth.HashOpaque(token)).Scan(&n); err != nil {
		r.t.Fatal(err)
	}
	return n == 1
}

// attemptHashOf leest wat er bij een token bewaard is.
func (r *rotation) attemptHashOf(token string) []byte {
	r.t.Helper()
	var hash []byte
	if err := r.pool.QueryRow(r.ctx, `SELECT rotation_attempt_hash FROM auth_refresh_tokens WHERE token_hash = $1`, auth.HashOpaque(token)).Scan(&hash); err != nil {
		r.t.Fatal(err)
	}
	return hash
}

// Eis 1. Het antwoord ging verloren en het toestel komt terug met hetzelfde kenmerk:
// drie minuten later, en drie dagen later. Bediend, de sessie leeft, en het nieuwe
// token roteert daarna gewoon.
func TestALostAnswerWithTheSameAttemptIsServedLongAfterTheGrace(t *testing.T) {
	for _, gap := range []time.Duration{3 * time.Minute, 3 * 24 * time.Hour} {
		t.Run(gap.String(), func(t *testing.T) {
			r, first := newRotation(t)
			r.presentAttempt(first, attemptOfTheDevice, auth.RefreshOK) // dit antwoord komt nooit aan

			r.wait(gap)
			second := r.replayByAttempt(first, attemptOfTheDevice)
			r.sessionMustLive()

			r.wait(15 * time.Minute)
			third := r.presentAttempt(second, attemptOfSomeone, auth.RefreshOK)
			r.wait(15 * time.Minute)
			r.present(third, auth.RefreshOK)
			r.sessionMustLive()
		})
	}
}

// Eis 2. Zonder kenmerk en met een ander kenmerk verandert er niets: hergebruik, en de
// sessie gaat eruit, precies als vóór het veld.
func TestWithoutTheAttemptOrWithAnotherOneNothingChanges(t *testing.T) {
	for _, gap := range []time.Duration{3 * time.Minute, 3 * 24 * time.Hour} {
		for name, attempt := range map[string]string{"zonder kenmerk": "", "ander kenmerk": attemptOfSomeone} {
			t.Run(fmt.Sprintf("%s na %s", name, gap), func(t *testing.T) {
				r, first := newRotation(t)
				successor := r.presentAttempt(first, attemptOfTheDevice, auth.RefreshOK)

				r.wait(gap)
				res, issued := r.offerAttempt(first, attempt)
				if res.Outcome != auth.RefreshReused || res.SessionID != r.session || res.ReplayVia != auth.RefreshReplayNone {
					t.Fatalf("uitkomst %d, sessie %s, weg %d; verwacht hergebruik van deze sessie", res.Outcome, res.SessionID, res.ReplayVia)
				}
				r.sessionMustBeRevoked()
				if r.exists(issued) {
					t.Fatal("er is een token uitgegeven bij hergebruik")
				}
				r.present(successor, auth.RefreshReused)
			})
		}
	}
}

// Een rotatie zonder kenmerk is later ook met een kenmerk niet te herhalen: er staat
// niets om mee te vergelijken.
func TestARotationWithoutAnAttemptCannotBeReplayedWithOne(t *testing.T) {
	r, first := newRotation(t)
	r.present(first, auth.RefreshOK)
	if hash := r.attemptHashOf(first); hash != nil {
		t.Fatalf("een rotatie zonder kenmerk bewaarde %x", hash)
	}

	r.wait(3 * time.Minute)
	r.presentAttempt(first, attemptOfTheDevice, auth.RefreshReused)
	r.sessionMustBeRevoked()
}

// Eis 3. Het antwoord kwam wél aan en de client roteerde door. Dan is het oude token
// met het juiste kenmerk gewoon hergebruik: wie het aanbiedt is niet de client die het
// antwoord kreeg.
func TestTheAttemptAfterTheSuccessorWasPresentedIsReuse(t *testing.T) {
	r, first := newRotation(t)
	second := r.presentAttempt(first, attemptOfTheDevice, auth.RefreshOK)
	r.wait(15 * time.Minute)
	third := r.presentAttempt(second, attemptOfSomeone, auth.RefreshOK)

	r.wait(3 * time.Minute)
	res, issued := r.offerAttempt(first, attemptOfTheDevice)
	if res.Outcome != auth.RefreshReused {
		t.Fatalf("uitkomst %d, verwacht hergebruik", res.Outcome)
	}
	r.sessionMustBeRevoked()
	if r.exists(issued) {
		t.Fatal("er is een token uitgegeven bij hergebruik")
	}
	r.present(third, auth.RefreshReused)
}

// Eis 4. Een ingetrokken sessie krijgt geen nieuw token, ook niet met het juiste
// kenmerk. Twee vormen: de echte intrekking (afmelden, DELETE /sessions/{id}), die ook
// de tokens intrekt, en een sessie die ingetrokken is terwijl haar tokens open bleven.
// Die tweede vorm maakt de store nergens, en juist daarom staat hij hier: de controle
// op de sessie mag niet leunen op het toeval dat de opvolger ook dicht is.
func TestTheAttemptNeverRevivesARevokedSession(t *testing.T) {
	revocations := map[string]func(r *rotation){
		"RevokeSession": func(r *rotation) {
			if err := r.store.RevokeSession(r.ctx, r.session, r.now); err != nil {
				r.t.Fatal(err)
			}
		},
		"alleen de sessierij": func(r *rotation) {
			if _, err := r.pool.Exec(r.ctx, `UPDATE sessions SET revoked_at = $1 WHERE id = $2`, r.now, r.session); err != nil {
				r.t.Fatal(err)
			}
		},
	}
	for name, revoke := range revocations {
		t.Run(name, func(t *testing.T) {
			r, first := newRotation(t)
			successor := r.presentAttempt(first, attemptOfTheDevice, auth.RefreshOK)
			r.wait(time.Minute)
			revoke(r)

			r.wait(3 * time.Minute)
			res, issued := r.offerAttempt(first, attemptOfTheDevice)
			if res.Outcome == auth.RefreshReplayed || res.Outcome == auth.RefreshOK {
				t.Fatalf("een ingetrokken sessie kreeg uitkomst %d", res.Outcome)
			}
			if res.UserID != id.Nil {
				t.Fatalf("een ingetrokken sessie gaf gebruiker %s terug; daarmee mint de aanroeper een accesstoken", res.UserID)
			}
			if r.exists(issued) {
				t.Fatal("een ingetrokken sessie kreeg een nieuw refreshtoken")
			}
			r.sessionMustBeRevoked()
			if out, _ := r.offer(successor); out == auth.RefreshOK || out == auth.RefreshReplayed {
				t.Fatalf("de opvolger van een ingetrokken sessie roteerde nog: %d", out)
			}
		})
	}
}

// Eis 5. Het kenmerk koopt geen looptijd: is het oude token zelf verlopen, dan is er
// niets meer te herhalen, ook al zou de verse rotatie weer dertig dagen geven.
func TestTheAttemptAfterTheTokensOwnExpiryIsNotServed(t *testing.T) {
	// Het eerste token verloopt dertig dagen na het begin. De rotatie valt op dag 29,
	// zodat de opvolger nog weken geldig is en alleen het oude token het verschil maakt.
	lost := func(t *testing.T) (*rotation, string) {
		r, first := newRotation(t)
		r.wait(29 * 24 * time.Hour)
		r.presentAttempt(first, attemptOfTheDevice, auth.RefreshOK)
		return r, first
	}

	t.Run("een uur voor het verlopen nog wel", func(t *testing.T) {
		r, first := lost(t)
		r.wait(23 * time.Hour)
		r.replayByAttempt(first, attemptOfTheDevice)
		r.sessionMustLive()
	})
	t.Run("een uur erna niet meer", func(t *testing.T) {
		r, first := lost(t)
		r.wait(25 * time.Hour)
		res, issued := r.offerAttempt(first, attemptOfTheDevice)
		if res.Outcome == auth.RefreshReplayed || res.Outcome == auth.RefreshOK {
			t.Fatalf("een verlopen token met kenmerk kreeg uitkomst %d", res.Outcome)
		}
		if r.exists(issued) {
			t.Fatal("een verlopen token kreeg een opvolger")
		}
	})
}

// Eis 6, eerste helft. De dief heeft alleen het oude token, uit een log of een dump van
// de aanvraag zonder het kenmerk. Na twee minuten is hij wat hij altijd was.
func TestAThiefWithOnlyTheOldTokenGainsNothing(t *testing.T) {
	r, stolen := newRotation(t)
	victim := r.presentAttempt(stolen, attemptOfTheDevice, auth.RefreshOK)

	r.wait(rotationGrace + time.Second)
	r.present(stolen, auth.RefreshReused)
	r.sessionMustBeRevoked()
	r.present(victim, auth.RefreshReused)
}

// Eis 6, tweede helft. De dief heeft het oude token én het kenmerk, en het slachtoffer
// houdt de opvolger die het wel ontving maar nog niet gebruikte. Wie er ook begint en
// hoe lang het ook duurt: de tweede beurt is de laatste, dezelfde grens als
// TestTwoHoldersTakingTurnsEndInRevocation.
func TestAThiefWithTheAttemptAndAVictimWithTheSuccessorEndInTheSecondTurn(t *testing.T) {
	for _, gap := range []time.Duration{3 * time.Minute, time.Hour, 3 * 24 * time.Hour} {
		for _, starter := range []string{"dief", "slachtoffer"} {
			for _, thiefKeepsTheOldToken := range []bool{false, true} {
				name := fmt.Sprintf("%s, %s begint, dief blijft bij het oude token %v", gap, starter, thiefKeepsTheOldToken)
				t.Run(name, func(t *testing.T) {
					r, stolen := newRotation(t)
					victim := r.presentAttempt(stolen, attemptOfTheDevice, auth.RefreshOK)
					thief := ""

					for turn := range 12 {
						r.wait(gap)
						var res auth.RefreshResult
						var issued string
						thiefsTurn := (turn%2 == 0) == (starter == "dief")
						switch {
						case !thiefsTurn:
							res, issued = r.offerAttempt(victim, attemptOfSomeone)
							victim = issued
						case thief == "" || thiefKeepsTheOldToken:
							res, issued = r.offerAttempt(stolen, attemptOfTheDevice)
							thief = issued
						default:
							res, issued = r.offerAttempt(thief, "")
							thief = issued
						}
						if res.Outcome == auth.RefreshReused {
							r.sessionMustBeRevoked()
							if turn != 1 {
								t.Fatalf("pas in beurt %d ingetrokken", turn)
							}
							return
						}
						if res.Outcome != auth.RefreshReplayed && res.Outcome != auth.RefreshOK {
							t.Fatalf("beurt %d gaf uitkomst %d", turn, res.Outcome)
						}
					}
					t.Fatal("twaalf beurten zonder intrekking")
				})
			}
		}
	}
}

// Dief en slachtoffer houden allebei het oude token met het kenmerk: het slachtoffer
// omdat zijn antwoord verloren ging, de dief omdat hij de aanvraag zag. Voor de server
// zijn die twee aanbiedingen niet te onderscheiden, dus elk krijgt een token. Het einde
// is de eerste keer dat een van de twee iets aanbiedt dat de ander liet wijken, en
// uiterlijk de tweede aanbieding van het slachtoffer.
func TestTwoHoldersOfTheOldTokenAndTheAttemptEndAtTheVictimsSecondOffer(t *testing.T) {
	for _, gap := range []time.Duration{3 * time.Minute, 3 * 24 * time.Hour} {
		for _, thiefBegins := range []bool{false, true} {
			for _, thiefKeepsTheOldToken := range []bool{false, true} {
				name := fmt.Sprintf("%s, dief begint %v, dief blijft bij het oude token %v", gap, thiefBegins, thiefKeepsTheOldToken)
				t.Run(name, func(t *testing.T) {
					r, old := newRotation(t)
					r.presentAttempt(old, attemptOfTheDevice, auth.RefreshOK) // dit antwoord zag niemand

					victim, thief, victimOffers := "", "", 0
					for turn := range 12 {
						r.wait(gap)
						var res auth.RefreshResult
						var issued string
						thiefsTurn := (turn%2 == 0) == thiefBegins
						switch {
						case thiefsTurn && (thief == "" || thiefKeepsTheOldToken):
							res, issued = r.offerAttempt(old, attemptOfTheDevice)
							thief = issued
						case thiefsTurn:
							res, issued = r.offerAttempt(thief, "")
							thief = issued
						case victim == "":
							victimOffers++
							res, issued = r.offerAttempt(old, attemptOfTheDevice)
							victim = issued
						default:
							victimOffers++
							res, issued = r.offerAttempt(victim, attemptOfSomeone)
							victim = issued
						}
						if res.Outcome == auth.RefreshReused {
							r.sessionMustBeRevoked()
							if victimOffers > 2 {
								t.Fatalf("pas bij aanbieding %d van het slachtoffer ingetrokken", victimOffers)
							}
							return
						}
						if res.Outcome != auth.RefreshReplayed && res.Outcome != auth.RefreshOK {
							t.Fatalf("beurt %d gaf uitkomst %d", turn, res.Outcome)
						}
					}
					t.Fatal("twaalf beurten zonder intrekking")
				})
			}
		}
	}
}

// Wie het oude token met het kenmerk blijft aanbieden, legt daarmee geen voorraad aan.
// Binnen het respijt krijgt elke geweken opvolger één eigen herhaling (DEC-191); op dit
// pad niet. Elk token dat zo wijkt is gewoon dood: geen markering, geen wijzer, en wie
// het aanbiedt sluit de sessie.
func TestRepeatingTheAttemptLeavesNoReserves(t *testing.T) {
	r, old := newRotation(t)
	unseen := r.presentAttempt(old, attemptOfTheDevice, auth.RefreshOK)
	r.wait(3 * time.Minute)

	reserves := []string{unseen}
	for range 5 {
		reserves = append(reserves, r.replayByAttempt(old, attemptOfTheDevice))
		r.wait(time.Minute)
	}
	head := reserves[len(reserves)-1]
	for _, reserve := range reserves[:len(reserves)-1] {
		var superseded *time.Time
		var replacedBy []byte
		var revoked *time.Time
		if err := r.pool.QueryRow(r.ctx, `SELECT superseded_at, replaced_by, revoked_at FROM auth_refresh_tokens WHERE token_hash = $1`,
			auth.HashOpaque(reserve)).Scan(&superseded, &replacedBy, &revoked); err != nil {
			t.Fatal(err)
		}
		if superseded != nil || replacedBy != nil || revoked == nil {
			t.Fatalf("%s is een reserve: superseded_at %v, replaced_by %x, revoked_at %v", reserve, superseded, replacedBy, revoked)
		}
	}
	r.sessionMustLive()

	r.present(reserves[2], auth.RefreshReused)
	r.sessionMustBeRevoked()
	r.present(head, auth.RefreshReused)
}

// Eis 7. Ook het antwoord op de herhaling gaat verloren. Dezelfde poging kan nog eens,
// want de hash blijft op het oude token staan; daarna gebruikt de client het laatste
// token gewoon. Zodra hij dat deed is de poging voorbij.
func TestTwoReplaysInARowWithTheSameAttempt(t *testing.T) {
	r, first := newRotation(t)
	r.presentAttempt(first, attemptOfTheDevice, auth.RefreshOK)

	r.wait(time.Hour)
	r.replayByAttempt(first, attemptOfTheDevice)
	r.wait(6 * time.Hour)
	last := r.replayByAttempt(first, attemptOfTheDevice)
	r.sessionMustLive()

	r.wait(15 * time.Minute)
	next := r.presentAttempt(last, attemptOfSomeone, auth.RefreshOK)
	r.sessionMustLive()

	r.wait(3 * time.Minute)
	r.presentAttempt(first, attemptOfTheDevice, auth.RefreshReused)
	r.sessionMustBeRevoked()
	r.present(next, auth.RefreshReused)
}

// Wat er bewaard wordt: de hash, op het token dat roteerde, en nergens anders. Niet het
// kenmerk zelf, niet de hash die een token met dezelfde tekst zou hebben, en niets op
// de opvolger of op een token dat een herhaling uitgaf.
func TestTheAttemptHashLivesOnTheRotatedTokenOnly(t *testing.T) {
	r, first := newRotation(t)
	second := r.presentAttempt(first, attemptOfTheDevice, auth.RefreshOK)

	stored := r.attemptHashOf(first)
	if !bytes.Equal(stored, auth.HashRefreshAttempt(attemptOfTheDevice)) {
		t.Fatalf("bewaard: %x", stored)
	}
	if bytes.Equal(stored, []byte(attemptOfTheDevice)) || bytes.Equal(stored, auth.HashOpaque(attemptOfTheDevice)) {
		t.Fatal("het kenmerk staat leesbaar of als tokenhash in de database")
	}
	if hash := r.attemptHashOf(second); hash != nil {
		t.Fatalf("de opvolger draagt %x", hash)
	}

	r.wait(3 * time.Minute)
	third := r.replayByAttempt(first, attemptOfTheDevice)
	for _, token := range []string{second, third} {
		if hash := r.attemptHashOf(token); hash != nil {
			t.Fatalf("%s draagt %x na een herhaling", token, hash)
		}
	}
	if !bytes.Equal(r.attemptHashOf(first), stored) {
		t.Fatal("de hash op het oude token is veranderd door de herhaling")
	}
}

// Binnen het respijt gaat het respijt voor, met of zonder kenmerk: daar verandert niets,
// ook niet de ene herhaling die een geweken opvolger houdt (DEC-191).
func TestInsideTheGraceTheAttemptChangesNothing(t *testing.T) {
	r, first := newRotation(t)
	second := r.presentAttempt(first, attemptOfTheDevice, auth.RefreshOK)

	r.wait(30 * time.Second)
	res, _ := r.offerAttempt(first, attemptOfTheDevice)
	if res.Outcome != auth.RefreshReplayed || res.ReplayVia != auth.RefreshReplayGrace {
		t.Fatalf("uitkomst %d langs weg %d, verwacht een herhaling binnen het respijt", res.Outcome, res.ReplayVia)
	}

	r.wait(15 * time.Minute)
	r.present(second, auth.RefreshReplayed) // het late antwoord van DEC-191
	r.sessionMustLive()
}

// De poging is voorbij zodra de client een uitgegeven opvolger aanbiedt, ook wanneer
// dat het late antwoord van DEC-191 was. Die herhaling wijst het oude token door naar
// de nieuwe kop; bleef het kenmerk daarbij staan, dan haalde oud token plus kenmerk
// daarna nog een paar op en sloot het de kop van de eigenaar af.
func TestTheAttemptEndsWhenTheLateAnswerIsPresented(t *testing.T) {
	r, first := newRotation(t)
	second := r.presentAttempt(first, attemptOfTheDevice, auth.RefreshOK)

	r.wait(30 * time.Second)
	if res, _ := r.offerAttempt(first, attemptOfTheDevice); res.Outcome != auth.RefreshReplayed {
		t.Fatalf("uitkomst %d, verwacht een herhaling binnen het respijt", res.Outcome)
	}

	r.wait(15 * time.Minute)
	r.present(second, auth.RefreshReplayed) // de client hield het late eerste antwoord
	if r.attemptHashOf(first) != nil {
		t.Fatal("het kenmerk staat nog bij het oude token nadat een opvolger is aangeboden")
	}

	r.wait(time.Hour)
	r.presentAttempt(first, attemptOfTheDevice, auth.RefreshReused)
}

// Twee keer een antwoord kwijt, de tweede keer binnen het respijt: de opvolger is
// nooit aangeboden, dus dezelfde poging kan daarna nog steeds.
func TestALossInsideTheGraceKeepsTheAttemptOpen(t *testing.T) {
	r, first := newRotation(t)
	r.presentAttempt(first, attemptOfTheDevice, auth.RefreshOK)

	r.wait(30 * time.Second)
	if res, _ := r.offerAttempt(first, attemptOfTheDevice); res.Outcome != auth.RefreshReplayed {
		t.Fatalf("uitkomst %d, verwacht een herhaling binnen het respijt", res.Outcome)
	}

	r.wait(5 * time.Hour)
	r.replayByAttempt(first, attemptOfTheDevice)
	r.sessionMustLive()
}

// De grens op wat een account schrijft geldt ook op dit pad: een geweigerde herhaling
// verandert niets en lukt later alsnog.
func TestTheAttemptReplayAsksTheWriteGate(t *testing.T) {
	r, first := newRotation(t)
	r.presentAttempt(first, attemptOfTheDevice, auth.RefreshOK)
	r.wait(3 * time.Minute)

	var asked []auth.RefreshWrite
	issued := r.fresh()
	res, err := r.store.RotateRefreshTokenWith(r.ctx, auth.HashOpaque(first), auth.HashOpaque(issued),
		r.now.Add(30*24*time.Hour), r.now, rotationGrace, auth.RefreshRotation{
			AttemptHash: auth.HashRefreshAttempt(attemptOfTheDevice),
			AllowWrite: func(user id.ID, write auth.RefreshWrite) bool {
				if user != r.user {
					t.Errorf("de grens kreeg gebruiker %s", user)
				}
				asked = append(asked, write)
				return false
			},
		})
	if err != nil {
		t.Fatal(err)
	}
	if res.Outcome != auth.RefreshWriteLimited || len(asked) != 1 || asked[0] != auth.RefreshWriteReplay {
		t.Fatalf("uitkomst %d, gevraagd %v", res.Outcome, asked)
	}
	if r.exists(issued) {
		t.Fatal("een geweigerde herhaling schreef een token")
	}
	r.sessionMustLive()

	r.wait(time.Hour)
	r.replayByAttempt(first, attemptOfTheDevice)
}
