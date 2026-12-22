<script lang="ts">
  import { page } from '$app/state';
  import OperationDetail from '#lib/operations/OperationDetail.svelte';
  import { t } from '#lib/i18n/index.js';

  const id = $derived(page.params['id'] ?? '');
</script>

<!-- De titel noemt het voorstel niet: die tekst komt van een agent. -->
<svelte:head><title>{t('ops.detail.title')} · {t('app.name')}</title></svelte:head>

<div class="page">
  {#key id}<OperationDetail {id} />{/key}
</div>

<style>
  .page {
    padding: var(--page-top) var(--inset) var(--space-2);
    max-width: 920px;
  }
</style>
