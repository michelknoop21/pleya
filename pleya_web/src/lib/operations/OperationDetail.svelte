<!--
  Eén voorstel beoordelen (G1, contractvoorstel hoofdstuk 3 tot en met 6).

  Wat dit scherm bewaakt:
  - Goedkeuren stuurt de revisie van de preview die in beeld staat. Weigert de
    server die, dan verdwijnen de knoppen: opnieuw proberen hoort bij de agent.
  - Klasse c gaat nooit zonder passkey op pad. Zonder HTTPS of zonder passkey
    staat er geen knop, alleen de reden.
  - Goedkeuren kan pas als elke waarde helemaal in beeld staat.
  - Goedkeuren en uitvoeren zijn twee besluiten. Nu uitvoeren staat onder een
    eigen kop, lager dan waar Goedkeuren stond, en werkt pas na WAIT_MS. Een
    dubbele klik, een dubbele tik en een ingedrukte Enter raken zo nooit allebei.
  - Een eindstand heeft geen herhaalknop, ook `unknown` niet.
  - Valt de verbinding weg tijdens een handeling, dan wordt de stand opnieuw
    gelezen. Lukt dat ook niet, dan verdwijnen de knoppen tot het weer lukt.
-->
<script lang="ts">
  import { tick, type Snippet } from 'svelte';
  import { adminApi } from '../api/admin';
  import { ApiError, describeError } from '../api/errors';
  import { operationsApi, passkeysApi, type Operation, type Passkey } from '../api/operations';
  import type { User } from '../api/types';
  import Alert from '../components/Alert.svelte';
  import ConfirmDialog from '../components/ConfirmDialog.svelte';
  import PageHeader from '../components/PageHeader.svelte';
  import Panel from '../components/Panel.svelte';
  import SkeletonPage from '../components/SkeletonPage.svelte';
  import StateView from '../components/StateView.svelte';
  import StatusPill from '../components/StatusPill.svelte';
  import { t, type MessageKey } from '../i18n';
  import { session } from '../stores/session.svelte';
  import { formatDayClock } from '../util/format';
  import { watchCovered } from './covered.svelte';
  import {
    approvalBlock,
    byAgent,
    canCancel,
    canExecute,
    classText,
    fieldText,
    isOpen,
    isRedacted,
    kindText,
    namesOf,
    otherResources,
    outcomeReason,
    stateLabel,
    stateTone,
    statusText,
    viaText,
    whoText,
    type Viewer
  } from './operations';
  import SafeText from './SafeText.svelte';
  import SummaryText from './SummaryText.svelte';
  import ValueText from './ValueText.svelte';
  import { askPasskey, onSecureRoute, PasskeyError } from './webauthn';

  const POLL_MS = 5_000;
  /** Hoelang een net verschenen vervolgknop nog niets doet. */
  const WAIT_MS = 2_000;

  let { id }: { id: string } = $props();

  type Action = 'approve' | 'execute' | 'cancel';

  const supported = $derived(session.capabilities?.management_operations === true);
  const viewer = $derived<Viewer>({ id: session.me?.id ?? null, admin: session.canAdminister });

  let op = $state<Operation | null>(null);
  let failure = $state<string | null>(null);
  let gone = $state(false);
  let users = $state<User[]>([]);
  /** null: niet (kunnen) opvragen. Dan beslist de server bij het goedkeuren. */
  let passkeys = $state<Passkey[] | null>(null);
  let busy = $state<Action | null>(null);
  let problem = $state<string | null>(null);
  let stale = $state(false);
  let blind = $state(false);
  let confirming = $state(false);
  let attempt = $state(0);
  let status = $state<HTMLElement | null>(null);
  let mayRun = $state(false);
  let mayConfirm = $state(false);
  const covered = watchCovered();
  /** Telt handelingen, zodat een lezing van ervoor de uitkomst niet overschrijft. */
  let round = 0;

  const secure = onSecureRoute();
  const block = $derived(op ? approvalBlock(op, viewer) : 'state');
  const heavy = $derived(op?.class === 'c');
  const mayApprove = $derived(block === null && !stale && !blind);
  /** Alles staat voluit in beeld, dus er valt iets te beoordelen. */
  const readable = $derived(covered.count === 0);
  const approved = $derived(op?.state === 'approved');
  const usable = $derived(passkeys?.filter((key) => !key.suspect) ?? null);
  const gate = $derived(
    !mayApprove || !heavy ? null : !secure ? 'insecure' : usable?.length === 0 ? 'passkey' : null
  );
  const mayExecute = $derived(op !== null && canExecute(op, viewer) && !stale && !blind);
  const mayCancel = $derived(op !== null && canCancel(op, viewer) && !blind);
  const waiting = $derived(
    block === 'admin'
      ? t('ops.wait.admin')
      : block === 'preparer'
        ? t('ops.wait.preparer')
        : block === 'class'
          ? t('ops.class.unrecognized')
          : null
  );
  const decides = $derived(mayApprove || mayExecute || mayCancel || waiting !== null || stale);
  const loses = $derived(op?.preview.loses || null);

  async function read(signal?: AbortSignal): Promise<boolean> {
    const started = round;
    try {
      const fresh = await operationsApi(session.client).get(id, signal);
      if (signal?.aborted || started !== round) return true;
      op = fresh;
      failure = null;
      blind = false;
      return true;
    } catch (err) {
      if (signal?.aborted || started !== round) return true;
      gone = err instanceof ApiError && err.status === 404;
      failure = describeError(err);
      if (gone) op = null;
      return false;
    }
  }

  $effect(() => {
    void session.client.sessionGeneration;
    void attempt;
    if (!supported) return;
    const controller = new AbortController();
    const { signal } = controller;
    let timer: ReturnType<typeof setTimeout> | undefined;
    const loop = async (): Promise<void> => {
      if (!document.hidden && busy === null) await read(signal);
      if (signal.aborted || gone || (op && !isOpen(op))) return;
      timer = setTimeout(() => void loop(), POLL_MS);
    };
    void read(signal).then(() => {
      if (!signal.aborted && !gone && !(op && !isOpen(op))) timer = setTimeout(() => void loop(), POLL_MS);
    });
    return () => {
      controller.abort();
      clearTimeout(timer);
    };
  });

  $effect(() => {
    if (!supported || !viewer.admin) return;
    const controller = new AbortController();
    adminApi(session.client)
      .users(controller.signal)
      .then((list) => (users = list))
      .catch(() => {});
    return () => controller.abort();
  });

  const wantsPasskey = $derived(mayApprove && heavy && secure);
  $effect(() => {
    if (!wantsPasskey) return;
    const controller = new AbortController();
    passkeysApi(session.client)
      .list(controller.signal)
      .then((list) => (passkeys = list))
      .catch(() => {});
    return () => controller.abort();
  });

  function afterWait(set: (value: boolean) => void): () => void {
    const timer = setTimeout(() => set(true), WAIT_MS);
    return () => {
      clearTimeout(timer);
      set(false);
    };
  }
  $effect(() => {
    if (approved) return afterWait((value) => (mayRun = value));
  });
  $effect(() => {
    if (confirming) return afterWait((value) => (mayConfirm = value));
  });

  /** Een ingedrukte Enter klikt anders door, ook op een knop die net verscheen. */
  function ignoreHeldKey(event: KeyboardEvent): void {
    if (!event.repeat || (event.key !== 'Enter' && event.key !== ' ')) return;
    if ((event.target as Element | null)?.closest?.('button')) event.preventDefault();
  }

  function passkeyText(err: PasskeyError): string {
    return t(`ops.passkey.${err.reason}` as MessageKey);
  }

  async function act(action: Action, run: () => Promise<Operation>): Promise<void> {
    if (busy) return;
    busy = action;
    problem = null;
    round += 1;
    try {
      op = await run();
    } catch (err) {
      await explain(err);
    } finally {
      busy = null;
      confirming = false;
    }
    // De gebruikte knop bestaat vaak niet meer; de status is het antwoord.
    await tick();
    status?.focus();
  }

  async function explain(err: unknown): Promise<void> {
    if (err instanceof PasskeyError) {
      problem = passkeyText(err);
      return;
    }
    if (err instanceof ApiError && err.code === 'operation.revision_mismatch') stale = true;
    const known = err instanceof ApiError;
    const reread = await read();
    blind = !reread && !gone;
    if (blind) problem = t('ops.connection.stale');
    else if (!known) problem = t('ops.connection');
    else if (err.code === 'operation.already_finished' && op && isOpen(op)) {
      // Een ander tabblad of een andere beheerder was eerder. De verse stand zegt
      // de rest; "al afgehandeld" klopt niet zolang er nog uitgevoerd moet worden.
      problem = op.state === 'approved' ? t('ops.alreadyApproved') : null;
    } else if (!stale) problem = describeError(err);
  }

  function approve(target: Operation): void {
    const api = operationsApi(session.client);
    const revision = target.preview_revision;
    void act('approve', async () => {
      if (target.class !== 'c') return api.approve(target.id, revision);
      const options = await api.approvalOptions(target.id);
      if (options.method !== 'passkey' || !options.public_key) throw new PasskeyError('failed');
      return api.approve(target.id, revision, await askPasskey(options.public_key));
    });
  }

  function pressApprove(): void {
    if (!op || busy || !readable) return;
    if (op.class === 'a2') confirming = true;
    else approve(op);
  }

  const execute = () => op && mayRun && act('execute', () => operationsApi(session.client).execute(id));
  const cancel = () => op && act('cancel', () => operationsApi(session.client).cancel(id));

  const when = (iso: string | null | undefined) => formatDayClock(iso) ?? '';
</script>

<svelte:document onkeydowncapture={ignoreHeldKey} />

<PageHeader title={t('ops.detail.title')}>
  {#snippet actions()}
    <a class="btn btn--ghost btn--sm" href="/server/approvals">{t('ops.back')}</a>
  {/snippet}
</PageHeader>

{#snippet fact(label: string, value: Snippet)}
  <div class="facts__row">
    <dt>{label}</dt>
    <dd>{@render value()}</dd>
  </div>
{/snippet}

{#if !supported}
  <StateView title={t('ops.title')} message={t('ops.unavailable')} />
{:else if !op && failure}
  <StateView
    kind="error"
    message={failure}
    onRetry={gone ? undefined : () => (attempt += 1)}
  />
{:else if !op}
  <SkeletonPage variant="compact" />
{:else}
  {@const shown = op}
  {@const names = namesOf(op.preview.resources)}
  {@const others = otherResources(op.preview, names)}
  <div class="stack">
    <section class="head" aria-labelledby="ops-what">
      <div class="head__pill">
        <StatusPill tone={stateTone(shown.state)} label={stateLabel(shown.state)} />
      </div>
      <h2 class="head__title" id="ops-what" lang="nl">
        <SummaryText preview={shown.preview} />
      </h2>
      <div class="head__status" role="status" tabindex="-1" bind:this={status}>
        <p>{statusText(shown.state)}</p>
        {#if outcomeReason(shown)}
          <p>{t('ops.reason', { reason: outcomeReason(shown) ?? '' })}</p>
        {/if}
        {#if shown.outcome?.job_id}
          <p>
            {t('ops.job')} <span class="mono"><SafeText value={shown.outcome.job_id} limit={60} /></span>
            {#if viewer.admin}<a class="link" href="/admin/activity">{t('ops.job.open')}</a>{/if}
          </p>
        {/if}
      </div>
    </section>

    {#if problem}<Alert tone="err">{problem}</Alert>{/if}
    {#if failure && !problem}<Alert tone="warn">{failure}</Alert>{/if}
    {#if blind}
      <button type="button" class="btn btn--quiet btn--sm self" onclick={() => (attempt += 1)}>
        {t('ops.refresh')}
      </button>
    {/if}

    {#if byAgent(shown)}
      <Alert tone="info" live={false} title={t('ops.agent.title')}>
        {isRedacted(shown) ? '' : t('ops.agent.body')}
      </Alert>
    {/if}

    {#if isRedacted(shown)}
      <Alert tone="warn" live={false} title={t('ops.redacted.title')}>{t('ops.redacted.body')}</Alert>
    {:else}
      {#if loses}
        <Alert tone="err" live={false} title={t('ops.loses')}>
          <span lang="nl"><SafeText value={loses} limit={400} /></span>
        </Alert>
      {/if}

      {#if shown.preview.changes && shown.preview.changes.length > 0}
        <Panel level={2} flush>
          {#snippet title()}<span id="ops-changes">{t('ops.changes.title')}</span>{/snippet}
          <!-- Eigen rollen: gestapeld op smal is het voor de browser geen tabel meer. -->
          <!-- svelte-ignore a11y_no_redundant_roles -->
          <table class="changes" role="table" aria-labelledby="ops-changes">
            <thead role="rowgroup">
              <tr role="row">
                {#each ['ops.changes.field', 'ops.changes.from', 'ops.changes.to'] as const as key (key)}
                  <th role="columnheader" scope="col">{t(key)}</th>
                {/each}
              </tr>
            </thead>
            <tbody role="rowgroup">
              {#each shown.preview.changes as change, index (index)}
                <tr role="row">
                  <th role="rowheader" scope="row">
                    {#if fieldText(change.field)}<span class="field">{fieldText(change.field)}</span>{/if}
                    <span class="mono" class:field__tech={fieldText(change.field) !== null}
                      ><SafeText value={change.field} limit={80} /></span
                    >
                  </th>
                  <td role="cell">
                    <span class="side" aria-hidden="true">{t('ops.changes.from')}</span>
                    <div>
                      {#if 'from' in change}<ValueText value={change.from} field={change.field} {names} />{:else}<em class="dim"
                          >{t('ops.changes.unknown')}</em
                        >{/if}
                    </div>
                  </td>
                  <td role="cell">
                    <span class="side" aria-hidden="true">{t('ops.changes.to')}</span>
                    <div><ValueText value={change.to} field={change.field} {names} /></div>
                  </td>
                </tr>
              {/each}
            </tbody>
          </table>
        </Panel>
      {/if}

      {#if others.length > 0}
        <Panel level={2} flush>
          {#snippet title()}{t('ops.resources.title')}{/snippet}
          <ul class="res">
            {#each others as resource, index (index)}
              <li>
                <span class="res__kind">{kindText(resource.kind)}</span>
                <span class="res__name">
                  {#if resource.label === resource.kind}<em class="dim">{t('ops.value.noName')}</em>{:else}<span
                      ><SafeText value={resource.label} /></span
                    >{/if}
                  <span class="res__id"><SafeText value={resource.id} limit={60} /></span>
                </span>
              </li>
            {/each}
          </ul>
        </Panel>
      {/if}
    {/if}

    <Panel level={2}>
      {#snippet title()}{t('ops.facts.title')}{/snippet}
      <dl class="facts">
        {#snippet preparer()}{t('ops.by', {
            who: whoText(shown.actor.user_id, viewer, users),
            via: viaText(shown.actor.via)
          })}{/snippet}
        {#snippet kind()}{classText(shown.class)}{/snippet}
        {#snippet created()}{when(shown.created_at)}{/snippet}
        {#snippet expires()}{when(shown.expires_at)}{/snippet}
        {@render fact(t('ops.facts.by'), preparer)}
        {@render fact(t('ops.facts.class'), kind)}
        {#if !isRedacted(shown)}
          {#snippet undo()}{t(shown.preview.reversible ? 'ops.value.true' : 'ops.value.false')}{/snippet}
          {@render fact(t('ops.facts.undo'), undo)}
        {/if}
        {@render fact(t('ops.facts.created'), created)}
        {#if isOpen(shown)}{@render fact(t('ops.facts.expires'), expires)}{/if}
        {#if shown.approval}
          {@const approval = shown.approval}
          {#snippet approved()}{t(
              approval.method === 'passkey' ? 'ops.approval.passkey' : 'ops.approval.button',
              { who: whoText(approval.approved_by, viewer, users), when: when(approval.approved_at) }
            )}{/snippet}
          {@render fact(t('ops.facts.approved'), approved)}
        {/if}
      </dl>
      {#if !isRedacted(shown)}
        <details class="tech">
          <summary>{t('ops.tech')}</summary>
          <dl class="facts">
            {#snippet action()}<span class="mono"><SafeText value={shown.capability} limit={80} /></span>{/snippet}
            {#snippet hash()}<span class="mono"><SafeText value={shown.params_hash} limit={80} /></span>{/snippet}
            {#snippet revision()}<span class="mono"><SafeText value={shown.preview_revision} limit={80} /></span>{/snippet}
            {@render fact(t('ops.tech.action'), action)}
            {@render fact(t('ops.tech.hash'), hash)}
            {@render fact(t('ops.tech.revision'), revision)}
          </dl>
        </details>
      {/if}
    </Panel>

    {#if decides}
      <Panel level={2}>
        {#snippet title()}{t(mayExecute ? 'ops.execute.title' : 'ops.decide.title')}{/snippet}
        <div class="decide">
          {#if stale}
            <Alert tone="warn">{t('ops.stale')}</Alert>
          {:else if gate === 'insecure'}
            <Alert tone="warn" live={false} title={t('ops.insecure.title')}>{t('ops.insecure.body')}</Alert>
          {:else if gate === 'passkey'}
            <Alert tone="warn" live={false} title={t('ops.nopasskey.title')}>
              {t('ops.nopasskey.body')}
              {#snippet actions()}
                <a class="btn btn--secondary btn--sm" href="/server/passkeys">{t('ops.nopasskey.open')}</a>
              {/snippet}
            </Alert>
          {:else if waiting}
            <p class="hint">{waiting}</p>
          {:else if mayApprove}
            <p class="hint" id="ops-approve-hint">{t('ops.approve.hint')}</p>
            {#if !readable}<p class="hint hint--stop" id="ops-covered">{t('ops.covered')}</p>{/if}
          {:else if mayExecute}
            <p class="hint">{t('ops.execute.hint')}</p>
            <p class="hint hint--wait" id="ops-execute-wait" role="status">
              {t(mayRun ? 'ops.execute.ready' : 'ops.execute.wait')}
            </p>
          {/if}
          {#if mayApprove || mayExecute || mayCancel}
            <div class="buttons" class:buttons--execute={mayExecute}>
              {#if mayApprove && gate === null}
                <button
                  type="button"
                  class="btn"
                  aria-disabled={busy !== null || !readable}
                  aria-busy={busy === 'approve' ? 'true' : undefined}
                  aria-describedby={readable ? 'ops-approve-hint' : 'ops-covered'}
                  onclick={pressApprove}>{t(heavy ? 'ops.approve.passkey' : 'ops.approve')}</button
                >
              {/if}
              {#if mayCancel}
                <button
                  type="button"
                  class="btn btn--quiet"
                  aria-disabled={busy !== null}
                  aria-busy={busy === 'cancel' ? 'true' : undefined}
                  onclick={() => void cancel()}>{t('ops.cancel')}</button
                >
              {/if}
              {#if mayExecute}
                <button
                  type="button"
                  class="btn"
                  aria-disabled={busy !== null || !mayRun}
                  aria-busy={busy === 'execute' ? 'true' : undefined}
                  aria-describedby="ops-execute-wait"
                  onclick={() => void execute()}>{t('ops.execute')}</button
                >
              {/if}
            </div>
          {/if}
        </div>
      </Panel>
    {/if}
  </div>

  <ConfirmDialog
    bind:open={confirming}
    title={t('ops.a2.title')}
    message={t('ops.a2.body')}
    confirmLabel={t('ops.approve')}
    cancelLabel={t('ops.a2.back')}
    busy={busy !== null}
    disabled={!mayApprove || !readable || !mayConfirm}
    onconfirm={() => approve(shown)}
  >
    <p class="confirm" lang="nl"><SummaryText preview={shown.preview} /></p>
    <p class="confirm confirm--loses">
      <b>{t('ops.loses')}</b>
      {#if loses}<span lang="nl"><SafeText value={loses} limit={400} /></span>{:else}{t('ops.a2.fallback')}{/if}
    </p>
    <p class="confirm confirm--wait" role="status">
      {t(!readable ? 'ops.covered' : mayConfirm ? 'ops.a2.ready' : 'ops.a2.wait')}
    </p>
  </ConfirmDialog>
{/if}

<style>
  .stack {
    display: grid;
    grid-template-columns: minmax(0, 1fr);
    gap: 16px;
  }

  .self {
    justify-self: start;
  }

  .head {
    display: grid;
    gap: 10px;
  }

  .head__pill {
    display: flex;
  }

  .head__title {
    margin: 0;
    font-size: 20px;
    font-weight: 700;
    line-height: 1.35;
    color: var(--ink);
  }

  .head__status {
    font-size: 15px;
    line-height: 1.5;
    color: var(--ink-2);
  }

  .head__status:focus {
    outline: none;
  }

  .head__status:focus-visible {
    outline: var(--ring) solid var(--ink);
    outline-offset: 4px;
    border-radius: 4px;
  }

  .head__status p {
    margin: 0;
  }

  .link {
    color: var(--ink);
    text-decoration: underline;
    text-underline-offset: 3px;
  }

  .dim {
    color: var(--ink-3);
  }

  .changes {
    width: 100%;
    margin-top: 12px;
    border-collapse: collapse;
    table-layout: fixed;
    font-size: 14px;
    line-height: 1.45;
  }

  .changes th,
  .changes td {
    padding: 12px 20px 12px 0;
    border-top: 1px solid var(--hairline);
    text-align: left;
    vertical-align: top;
    font-weight: 400;
    color: var(--ink);
  }

  .changes th:first-child {
    width: 196px;
    padding-left: 20px;
  }

  .changes thead th {
    font-size: 13px;
    color: var(--ink-3);
  }

  .side {
    display: none;
  }

  .res {
    margin: 12px 0 0;
    padding: 0;
    list-style: none;
  }

  .res li {
    display: grid;
    grid-template-columns: 160px minmax(0, 1fr);
    gap: 2px 16px;
    padding: 12px 20px;
    border-top: 1px solid var(--hairline);
    font-size: 14px;
    color: var(--ink);
  }

  .res__kind {
    color: var(--ink-3);
  }

  .res__name {
    display: grid;
    gap: 2px;
    min-width: 0;
  }

  .res__id {
    font-family: var(--font-mono);
    font-size: 12px;
    color: var(--ink-3);
  }

  .facts {
    display: grid;
    gap: 10px;
    margin: 0;
  }

  .facts__row {
    display: grid;
    grid-template-columns: 160px minmax(0, 1fr);
    gap: 2px 16px;
    font-size: 14px;
    line-height: 1.45;
  }

  .facts__row dt {
    color: var(--ink-3);
  }

  .facts__row dd {
    margin: 0;
    color: var(--ink);
    overflow-wrap: anywhere;
  }

  .tech {
    margin-top: 14px;
    padding-top: 12px;
    border-top: 1px solid var(--hairline);
    font-size: 14px;
  }

  .tech summary {
    min-height: 24px;
    color: var(--ink-2);
    cursor: pointer;
  }

  .tech .facts {
    margin-top: 12px;
  }

  .decide {
    display: grid;
    gap: 14px;
  }

  .hint {
    margin: 0;
    font-size: 14px;
    line-height: 1.5;
    color: var(--ink-2);
  }

  .hint--stop {
    color: var(--warn-ink);
  }

  /* De regel houdt zijn plek, zodat Nu uitvoeren niet verspringt. */
  .hint--wait {
    color: var(--ink);
  }

  .buttons {
    display: flex;
    flex-wrap: wrap;
    gap: 10px;
  }

  .buttons--execute {
    justify-content: space-between;
  }

  .buttons .btn[aria-disabled='true'] {
    opacity: 0.5;
    cursor: default;
  }

  .confirm {
    margin: 0;
  }

  .confirm--loses {
    margin-top: 10px;
    color: var(--ink);
  }

  .confirm--wait {
    margin-top: 14px;
    font-size: 13px;
  }

  .field {
    display: block;
  }

  .field__tech {
    display: block;
    font-size: 12px;
    font-weight: 400;
    color: var(--ink-3);
  }

  @media (max-width: 899px) {
    .changes,
    .changes tbody,
    .changes tr,
    .changes tbody th {
      display: block;
    }

    /* De kolomkoppen blijven voor een schermlezer; de labels per waarde nemen het zichtbare werk over. */
    .changes thead {
      position: absolute;
      width: 1px;
      height: 1px;
      overflow: hidden;
      clip-path: inset(50%);
    }

    .changes tbody tr {
      padding: 12px 20px;
      border-top: 1px solid var(--hairline);
    }

    .changes tbody th:first-child,
    .changes tbody td {
      width: auto;
      padding: 0;
      border: 0;
    }

    .changes tbody th {
      font-weight: 600;
    }

    .changes tbody td {
      display: grid;
      grid-template-columns: 48px minmax(0, 1fr);
      margin-top: 6px;
    }

    .side {
      display: block;
      color: var(--ink-3);
    }

    .res li,
    .facts__row {
      grid-template-columns: minmax(0, 1fr);
    }

    .buttons .btn {
      width: 100%;
    }
  }
</style>
