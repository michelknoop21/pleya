<script lang="ts">
  import OperationsPage from '#lib/operations/OperationsPage.svelte';
  import { t } from '#lib/i18n/index.js';
</script>

<svelte:head><title>{t('ops.title')} · {t('app.name')}</title></svelte:head>

<div class="page"><OperationsPage /></div>

<style>
  .page {
    padding: var(--page-top) var(--inset) var(--space-2);
    max-width: 920px;
  }
</style>
