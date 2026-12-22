/**
 * Telt welke waarden op het akkoordscherm nog niet helemaal in beeld staan. De
 * detailpagina zet de teller klaar, `SafeText` en `ValueText` melden zich zolang
 * ze iets afkappen, en goedkeuren kan pas bij nul.
 */
import { getContext, setContext, untrack } from 'svelte';

const KEY = Symbol('covered');

export class CoveredWatch {
  count = $state(0);

  /** Meldt één afgekapte waarde; de teruggegeven functie haalt de melding weg. */
  cover(): () => void {
    untrack(() => (this.count += 1));
    return () => untrack(() => (this.count -= 1));
  }
}

export function watchCovered(): CoveredWatch {
  return setContext(KEY, new CoveredWatch());
}

export const coveredWatch = (): CoveredWatch | undefined => getContext(KEY);
