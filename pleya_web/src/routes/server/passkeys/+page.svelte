<script lang="ts">
  import PasskeysPage from '#lib/operations/PasskeysPage.svelte';
  import { t } from '#lib/i18n/index.js';
</script>

<svelte:head><title>{t('passkeys.title')} · {t('app.name')}</title></svelte:head>

<div class="page"><PasskeysPage /></div>

<style>
  .page {
    padding: var(--page-top) var(--inset) var(--space-2);
    max-width: 920px;
  }
</style>
