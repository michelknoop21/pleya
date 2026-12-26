<script lang="ts">
  import { page } from '$app/state';
  import LibraryCatalog from '#lib/components/LibraryCatalog.svelte';
</script>

<LibraryCatalog libraryId={page.params['id'] ?? ''} />
