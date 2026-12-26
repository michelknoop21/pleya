/**
 * De pagina die de service worker toont als een navigatie het netwerk niet
 * haalt (DEC-XXX, installeerbare web-app). Een eigen bestand, zodat de worker
 * alleen deze paar teksten meeneemt en niet de hele catalogus.
 */
export const webOffline = {
  'offline.title': 'No connection to the server',
  'offline.body': 'Pleya cannot reach the server right now. Check your connection and try again.'
} as const;
