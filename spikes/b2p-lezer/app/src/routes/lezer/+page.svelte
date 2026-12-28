<script lang="ts">
  import { onMount } from 'svelte';
  import { EpubNavigator, type EpubNavigatorListeners } from '@readium/navigator';
  import { HttpFetcher, Locator, Manifest, Publication } from '@readium/shared';

  let container: HTMLDivElement;
  let status = $state('laden');
  let plek = $state('');

  onMount(() => {
    const vraag = new URLSearchParams(location.search);
    // Zelfde oorsprong tenzij ?bron= een andere server noemt (de CORS-proef).
    const selfHref = (vraag.get('bron') ?? location.origin) + '/pleya/v1/ebooks/files/f1/publication/manifest.json';
    const metToken = vraag.get('token') !== '0';
    const gebeurtenissen: unknown[] = [];
    const fouten: string[] = [];
    // De bearer komt uit het geheugen van de pagina, zoals de API-client van Pleya Web hem zet.
    const haal: typeof fetch = (input, init) => {
      const kop = new Headers(init?.headers);
      if (metToken) kop.set('Authorization', 'Bearer proef-token-123');
      return fetch(input, { ...init, headers: kop });
    };
    let nav: EpubNavigator | undefined;

    (async () => {
      try {
        const antwoord = await haal(selfHref);
        if (!antwoord.ok) throw new Error(`manifest ${antwoord.status}`);
        const manifest = Manifest.deserialize(await antwoord.json());
        if (!manifest) throw new Error('manifest niet te lezen');
        manifest.setSelfLink(selfHref);
        const publication = new Publication({ manifest, fetcher: new HttpFetcher(haal, selfHref) });
        const listeners: EpubNavigatorListeners = {
          frameLoaded: () => { gebeurtenissen.push({ soort: 'frameLoaded' }); },
          positionChanged: (l: Locator) => { plek = JSON.stringify(l.serialize()); gebeurtenissen.push({ soort: 'positionChanged', locator: l.serialize() }); },
          viewportChanged: () => {},
          timelineItemChanged: () => {},
          tap: () => false,
          click: () => false,
          zoom: () => {},
          miscPointer: () => {},
          scroll: () => {},
          customEvent: () => {},
          handleLocator: () => false,
          textSelected: () => {},
          contentProtection: () => {},
          contextMenu: () => {},
          peripheral: () => {}
        };
        const begin = vraag.get('begin');
        const posities = vraag.get('posities') === 'geen' ? [] : await publication.positionsFromManifest();
        nav = new EpubNavigator(container, publication, listeners, posities,
          begin ? Locator.deserialize(JSON.parse(begin)) : undefined,
          { preferences: {}, defaults: {}, upgradeInsecureRequests: 'never' });
        await nav.load();
        status = 'geladen';
      } catch (e) {
        fouten.push(String(e));
        status = 'fout: ' + String(e);
      }
    })();

    const stap = (hoe: 'goForward' | 'goBackward') => new Promise<boolean>((klaar) => nav![hoe](false, klaar));
    (window as unknown as Record<string, unknown>).__b2p = {
      gebeurtenissen, fouten,
      status: () => status,
      nu: () => nav?.currentLocator?.serialize(),
      vooruit: () => stap('goForward'),
      terug: () => stap('goBackward'),
      ga: (json: unknown) => new Promise<boolean>((klaar) => nav!.go(Locator.deserialize(json)!, false, klaar)),
      aantalPosities: () => (nav as unknown as { positions?: unknown[] })?.positions?.length
    };
    return () => { void nav?.destroy(); };
  });
</script>

<p id="status">{status}</p>
<p id="plek">{plek}</p>
<div id="lezer" bind:this={container}></div>

<style>
  #lezer { position: relative; width: 800px; height: 600px; border: 1px solid #888; }
  /* De navigator maakt de iframes zelf; de gastpagina geeft ze hun maat. */
  #lezer :global(.readium-navigator-iframe) { width: 100%; height: 100%; border: 0; }
</style>
