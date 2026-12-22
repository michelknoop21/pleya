<!--
  Passkeys van het eigen account (G1, contractvoorstel hoofdstuk 6). Toevoegen
  vraagt het wachtwoord, HTTPS, en zodra er al een passkey is ook een
  bevestiging met een bestaande. Verwijderen vraagt alleen het wachtwoord en kan
  ook zonder HTTPS; strenger maakt dit scherm het niet.
-->
<script lang="ts">
  import { tick } from 'svelte';
  import { ApiError, describeError } from '../api/errors';
  import {
    passkeysApi,
    type Passkey,
    type PasskeyRegistrationOptions,
    type WebAuthnAssertion
  } from '../api/operations';
  import Alert from '../components/Alert.svelte';
  import ConfirmDialog from '../components/ConfirmDialog.svelte';
  import Field from '../components/Field.svelte';
  import PageHeader from '../components/PageHeader.svelte';
  import Panel from '../components/Panel.svelte';
  import SkeletonPage from '../components/SkeletonPage.svelte';
  import StateView from '../components/StateView.svelte';
  import StatusPill from '../components/StatusPill.svelte';
  import { t, type MessageKey } from '../i18n';
  import { session } from '../stores/session.svelte';
  import { formatDate } from '../util/format';
  import SafeText from './SafeText.svelte';
  import { plainText } from './visibleText';
  import { askPasskey, makePasskey, onSecureRoute, PasskeyError, passkeysSupported } from './webauthn';

  const supported = $derived(session.capabilities?.management_operations === true);
  const secure = onSecureRoute();
  const able = passkeysSupported();

  let items = $state<Passkey[] | null>(null);
  let failure = $state<string | null>(null);
  let attempt = $state(0);
  let notice = $state<string | null>(null);

  let name = $state('');
  let password = $state('');
  let nameError = $state<string | undefined>();
  let passwordError = $state<string | undefined>();
  let problem = $state<string | null>(null);
  let busy = $state(false);
  /** De tweede stap: bevestigd met een bestaande passkey, de nieuwe nog te maken. */
  let step = $state.raw<{ options: PasskeyRegistrationOptions; confirmation: WebAuthnAssertion } | null>(null);
  let createButton = $state<HTMLButtonElement | null>(null);
  let noticeBox = $state<HTMLElement | null>(null);

  let target = $state<Passkey | null>(null);
  let removing = $state(false);
  let removeOpen = $state(false);
  let removePassword = $state('');
  let removeError = $state<string | undefined>();

  $effect(() => {
    void session.client.sessionGeneration;
    void attempt;
    if (!supported) return;
    const controller = new AbortController();
    passkeysApi(session.client)
      .list(controller.signal)
      .then((list) => {
        items = list;
        failure = null;
      })
      .catch((err: unknown) => {
        if (!controller.signal.aborted) failure = describeError(err);
      });
    return () => controller.abort();
  });

  const wrongPassword = (err: unknown) =>
    err instanceof ApiError && err.code === 'auth.invalid_credentials';

  function explain(err: unknown): void {
    // De server accepteert één poging per aanvraag, dus elke fout begint opnieuw.
    step = null;
    if (err instanceof PasskeyError) problem = t(`ops.passkey.${err.reason}` as MessageKey);
    else if (wrongPassword(err)) passwordError = t('passkeys.passwordWrong');
    else if (err instanceof ApiError && err.code === 'operation.passkey_required') {
      problem = t('passkeys.rejected');
    } else problem = describeError(err);
  }

  async function announce(text: string): Promise<void> {
    notice = text;
    await tick();
    noticeBox?.focus();
  }

  async function finish(options: PasskeyRegistrationOptions, confirmation?: WebAuthnAssertion): Promise<void> {
    const credential = await makePasskey(options.creation);
    const made = await passkeysApi(session.client).finish(name.trim(), credential, confirmation);
    step = null;
    name = '';
    attempt += 1;
    await announce(t('passkeys.added', { name: plainText(made.name) }));
  }

  async function start(event: SubmitEvent): Promise<void> {
    event.preventDefault();
    if (busy || step) return;
    nameError = name.trim() === '' ? t('passkeys.required') : undefined;
    passwordError = password === '' ? t('passkeys.required') : undefined;
    if (nameError || passwordError) return;
    busy = true;
    problem = null;
    notice = null;
    const secret = password;
    try {
      const options = await passkeysApi(session.client).start(secret);
      password = '';
      if (options.confirmation) {
        // Een tweede passkeyvraag hangt in Safari aan een eigen klik.
        step = { options, confirmation: await askPasskey(options.confirmation) };
        await tick();
        createButton?.focus();
      } else await finish(options);
    } catch (err) {
      explain(err);
    } finally {
      busy = false;
    }
  }

  async function create(): Promise<void> {
    if (busy || !step) return;
    busy = true;
    problem = null;
    try {
      await finish(step.options, step.confirmation);
    } catch (err) {
      explain(err);
    } finally {
      busy = false;
    }
  }

  function ask(passkey: Passkey): void {
    target = passkey;
    removePassword = '';
    removeError = undefined;
    removeOpen = true;
  }

  async function remove(): Promise<void> {
    if (!target || removing) return;
    if (removePassword === '') {
      removeError = t('passkeys.required');
      return;
    }
    const passkey = target;
    removing = true;
    removeError = undefined;
    try {
      await passkeysApi(session.client).remove(passkey.id, removePassword);
      items = items?.filter((item) => item.id !== passkey.id) ?? null;
      removeOpen = false;
      await announce(t('passkeys.removed', { name: plainText(passkey.name) }));
    } catch (err) {
      if (err instanceof ApiError && err.status === 404) {
        removeOpen = false;
        attempt += 1;
        await announce(t('passkeys.gone'));
      } else removeError = wrongPassword(err) ? t('passkeys.passwordWrong') : describeError(err);
    } finally {
      removing = false;
      removePassword = '';
    }
  }
</script>

<PageHeader title={t('passkeys.title')}>
  {#snippet actions()}
    <a class="btn btn--ghost btn--sm" href="/server/approvals">{t('ops.back')}</a>
  {/snippet}
</PageHeader>

{#if !supported}
  <StateView title={t('passkeys.title')} message={t('ops.unavailable')} />
{:else if !items && failure}
  <StateView kind="error" message={failure} onRetry={() => (attempt += 1)} />
{:else if !items}
  <SkeletonPage variant="compact" />
{:else}
  <div class="stack">
    <p class="intro">{t('passkeys.intro')}</p>

    <div class="notice" role="status" tabindex="-1" bind:this={noticeBox}>
      {#if notice}<Alert tone="info" live={false}>{notice}</Alert>{/if}
    </div>
    {#if failure}<Alert tone="err">{failure}</Alert>{/if}

    <Panel level={2} flush>
      {#snippet title()}{t('passkeys.list')}{/snippet}
      {#if items.length === 0}
        <p class="none">{t('passkeys.empty')}</p>
      {:else}
        <ul class="list">
          {#each items as passkey (passkey.id)}
            <li>
              <div class="key">
                <span class="key__name">
                  <SafeText value={passkey.name} limit={100} />
                  {#if passkey.suspect}<StatusPill size="sm" tone="err" label={t('passkeys.suspect')} />{/if}
                </span>
                <span class="key__sub">
                  {t('passkeys.created', { when: formatDate(passkey.created_at) ?? '' })} ·
                  {passkey.last_used_at
                    ? t('passkeys.used', { when: formatDate(passkey.last_used_at) ?? '' })
                    : t('passkeys.unused')}
                </span>
                {#if passkey.suspect}<span class="key__warn">{t('passkeys.suspectBody')}</span>{/if}
              </div>
              <button
                type="button"
                class="btn btn--danger btn--sm"
                aria-label={t('passkeys.removeNamed', { name: plainText(passkey.name) })}
                onclick={() => ask(passkey)}>{t('passkeys.remove')}</button
              >
            </li>
          {/each}
        </ul>
      {/if}
    </Panel>

    <Panel level={2}>
      {#snippet title()}{t('passkeys.add')}{/snippet}
      {#if !secure}
        <Alert tone="warn" live={false} title={t('passkeys.insecure.title')}>{t('passkeys.insecure.body')}</Alert>
      {:else if !able}
        <Alert tone="warn" live={false}>{t('ops.passkey.unsupported')}</Alert>
      {:else}
        <div class="form">
          {#if problem}<Alert tone="err">{problem}</Alert>{/if}
          {#if step}
            <p class="intro" id="passkey-step">{t('passkeys.step2')}</p>
            <button
              type="button"
              class="btn self"
              aria-disabled={busy}
              aria-describedby="passkey-step"
              bind:this={createButton}
              onclick={() => void create()}>{t('passkeys.create')}</button
            >
          {:else}
            <form class="form" onsubmit={(event) => void start(event)} novalidate>
              <Field
                label={t('passkeys.name')}
                hint={t('passkeys.nameHint')}
                error={nameError}
                maxlength={100}
                autocomplete="off"
                bind:value={name}
              />
              <Field
                label={t('passkeys.password')}
                hint={t('passkeys.passwordHint')}
                error={passwordError}
                type="password"
                autocomplete="current-password"
                bind:value={password}
              />
              {#if items.length > 0}<p class="intro">{t('passkeys.confirmFirst')}</p>{/if}
              <button type="submit" class="btn self" aria-disabled={busy} aria-busy={busy ? 'true' : undefined}>
                {t('passkeys.submit')}
              </button>
            </form>
          {/if}
        </div>
      {/if}
    </Panel>
  </div>

  <ConfirmDialog
    bind:open={removeOpen}
    title={t('passkeys.remove.title', { name: plainText(target?.name ?? '', 60) })}
    message={t('passkeys.remove.body')}
    confirmLabel={t('passkeys.remove')}
    busy={removing}
    onconfirm={() => void remove()}
    oncancel={() => (removePassword = '')}
  >
    <Field
      label={t('passkeys.password')}
      error={removeError}
      type="password"
      autocomplete="current-password"
      bind:value={removePassword}
    />
  </ConfirmDialog>
{/if}

<style>
  .stack,
  .form {
    display: grid;
    grid-template-columns: minmax(0, 1fr);
    gap: 16px;
  }

  .notice:empty {
    display: none;
  }

  .notice:focus {
    outline: none;
  }

  .self {
    justify-self: start;
  }

  .btn[aria-disabled='true'] {
    opacity: 0.5;
    cursor: default;
  }

  .intro {
    margin: 0;
    font-size: 14px;
    line-height: 1.5;
    color: var(--ink-2);
  }

  .none {
    margin: 12px 0 0;
    padding: 14px 20px;
    border-top: 1px solid var(--hairline);
    font-size: 14px;
    color: var(--ink-3);
  }

  .list {
    margin: 12px 0 0;
    padding: 0;
    list-style: none;
  }

  .list li {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 10px 16px;
    padding: 14px 20px;
    border-top: 1px solid var(--hairline);
  }

  .key {
    display: grid;
    gap: 3px;
    min-width: 0;
  }

  .key__name {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    gap: 4px 10px;
    font-size: 15px;
    font-weight: 600;
    color: var(--ink);
  }

  .key__sub,
  .key__warn {
    font-size: 13px;
    line-height: 1.45;
    color: var(--ink-3);
  }

  .key__warn {
    color: var(--danger-ink);
  }
</style>
