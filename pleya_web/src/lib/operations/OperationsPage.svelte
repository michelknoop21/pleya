<!--
  De lijst met voorstellen: wat nog openstaat bovenaan, daaronder wat klaar is.
  De server geeft een lid zijn eigen operations en een beheerder ze allemaal.
-->
<script lang="ts">
  import { adminApi } from '../api/admin';
  import { describeError } from '../api/errors';
  import { operationsApi, type Operation } from '../api/operations';
  import type { User } from '../api/types';
  import Alert from '../components/Alert.svelte';
  import PageHeader from '../components/PageHeader.svelte';
  import Panel from '../components/Panel.svelte';
  import SkeletonPage from '../components/SkeletonPage.svelte';
  import StateView from '../components/StateView.svelte';
  import StatusPill from '../components/StatusPill.svelte';
  import { t } from '../i18n';
  import { session } from '../stores/session.svelte';
  import { formatDayClock } from '../util/format';
  import { isOpen, isRedacted, stateLabel, stateTone, viaText, whoText, type Viewer } from './operations';
  import SafeText from './SafeText.svelte';

  const POLL_MS = 15_000;

  const supported = $derived(session.capabilities?.management_operations === true);
  const viewer = $derived<Viewer>({ id: session.me?.id ?? null, admin: session.canAdminister });

  let items = $state<Operation[]>([]);
  let cursor = $state<string | null>(null);
  let users = $state<User[]>([]);
  let loading = $state(true);
  let failure = $state<string | null>(null);
  let more = $state(false);
  let attempt = $state(0);

  const open = $derived(items.filter(isOpen));
  const recent = $derived(items.filter((op) => !isOpen(op)));

  /** De nieuwste gegevens winnen; wat al was opgehaald en niet terugkomt blijft staan. */
  function merge(fresh: Operation[], known: Operation[]): Operation[] {
    const ids = new Set(fresh.map((op) => op.id));
    return [...fresh, ...known.filter((op) => !ids.has(op.id))];
  }

  $effect(() => {
    const generation = session.client.sessionGeneration;
    void attempt;
    if (!supported) return;
    const controller = new AbortController();
    const { signal } = controller;
    let timer: ReturnType<typeof setTimeout> | undefined;
    let first = true;
    const tick = async (): Promise<void> => {
      if (first || !document.hidden) {
        try {
          const page = await operationsApi(session.client).list(undefined, signal);
          if (signal.aborted || generation !== session.client.sessionGeneration) return;
          // Een nieuwe sessie of nieuwe poging begint schoon.
          items = first ? page.items : merge(page.items, items);
          if (first) cursor = page.next_cursor;
          first = false;
          failure = null;
        } catch (err) {
          if (signal.aborted) return;
          failure = describeError(err);
        }
        loading = false;
      }
      timer = setTimeout(() => void tick(), POLL_MS);
    };
    void tick();
    return () => {
      controller.abort();
      clearTimeout(timer);
    };
  });

  // Namen zijn een aanvulling: alleen een beheerder mag ze opvragen, en zonder
  // blijft er een kort accountnummer staan.
  $effect(() => {
    if (!supported || !viewer.admin) return;
    const controller = new AbortController();
    adminApi(session.client)
      .users(controller.signal)
      .then((list) => (users = list))
      .catch(() => {});
    return () => controller.abort();
  });

  async function loadMore(): Promise<void> {
    if (!cursor || more) return;
    more = true;
    try {
      const page = await operationsApi(session.client).list(cursor);
      items = merge(items, page.items);
      cursor = page.next_cursor;
      failure = null;
    } catch (err) {
      failure = describeError(err);
    } finally {
      more = false;
    }
  }
</script>

<PageHeader title={t('ops.title')}>
  {#snippet actions()}
    {#if supported}
      <a class="btn btn--quiet btn--sm" href="/server/passkeys">{t('passkeys.entry')}</a>
    {/if}
    <a class="btn btn--ghost btn--sm" href="/server">{t('server.title')}</a>
  {/snippet}
</PageHeader>

{#snippet rows(list: Operation[])}
  <ul class="list">
    {#each list as op (op.id)}
      <li>
        <a class="row" href="/server/approvals/{encodeURIComponent(op.id)}">
          <span class="row__main">
            <span class="row__title" lang="nl">
              <SafeText value={op.preview.summary} expandable={false} />
            </span>
            <span class="row__sub">
              {t('ops.by', { who: whoText(op.actor.user_id, viewer, users), via: viaText(op.actor.via) })}
              · {formatDayClock(op.created_at) ?? ''}{#if isRedacted(op)}
                {' '}· {t('ops.redacted.badge')}{/if}
            </span>
          </span>
          <StatusPill size="sm" tone={stateTone(op.state)} label={stateLabel(op.state)} />
        </a>
      </li>
    {/each}
  </ul>
{/snippet}

{#if !supported}
  <StateView title={t('ops.title')} message={t('ops.unavailable')} />
{:else if loading}
  <SkeletonPage variant="compact" />
{:else if failure && items.length === 0}
  <StateView kind="error" message={failure} onRetry={() => (attempt += 1)} />
{:else}
  <div class="stack">
    {#if failure}<Alert tone="err">{failure}</Alert>{/if}
    {#if items.length === 0}
      <StateView title={t('ops.empty.title')} message={t('ops.empty.body')} />
    {:else}
      <Panel level={2} flush>
        {#snippet title()}{t('ops.open.title')}{/snippet}
        {#if open.length > 0}{@render rows(open)}{:else}<p class="none">{t('ops.open.empty')}</p>{/if}
      </Panel>
      <Panel level={2} flush>
        {#snippet title()}{t('ops.recent.title')}{/snippet}
        {#if recent.length > 0}{@render rows(recent)}{:else}<p class="none">{t('ops.recent.empty')}</p>{/if}
      </Panel>
      {#if cursor}
        <button
          type="button"
          class="btn btn--quiet more"
          aria-disabled={more}
          onclick={() => void loadMore()}>{t('ops.more')}</button
        >
      {/if}
    {/if}
  </div>
{/if}

<style>
  .stack {
    display: grid;
    gap: 16px;
  }

  .list {
    margin: 12px 0 0;
    padding: 0;
    list-style: none;
  }

  .row {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 8px 16px;
    padding: 14px 20px;
    border-top: 1px solid var(--hairline);
    color: var(--ink);
  }

  .row:focus-visible {
    outline-offset: -3px;
  }

  @media (hover: hover) {
    .row:hover {
      background: var(--row-hover);
    }
  }

  .row__main {
    display: grid;
    gap: 3px;
    min-width: 0;
  }

  .row__title {
    font-size: 15px;
    font-weight: 600;
    line-height: 1.4;
  }

  .row__sub {
    font-size: 13px;
    color: var(--ink-3);
    overflow-wrap: anywhere;
  }

  .none {
    margin: 12px 0 0;
    padding: 14px 20px;
    border-top: 1px solid var(--hairline);
    font-size: 14px;
    color: var(--ink-3);
  }

  .more {
    justify-self: start;
  }

  @media (max-width: 899px) {
    .row {
      flex-direction: column;
      align-items: flex-start;
    }
  }
</style>
