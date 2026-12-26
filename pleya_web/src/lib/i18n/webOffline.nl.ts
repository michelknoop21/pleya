/** De Nederlandse helft van `webOffline.ts`. Je-vorm, kort. */
import type { webOffline } from './webOffline';

export const webOfflineNl = {
  'offline.title': 'Geen verbinding met de server',
  'offline.body': 'Pleya kan de server nu niet bereiken. Controleer je verbinding en probeer het opnieuw.'
} satisfies Record<keyof typeof webOffline, string>;
