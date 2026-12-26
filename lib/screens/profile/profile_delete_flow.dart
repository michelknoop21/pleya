import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../automation/automation_ids.dart';
import '../../assistant/assistant_kids_ages_store.dart';
import '../../assistant/assistant_kids_profile_store.dart';
import '../../widgets/big_p/assistant/big_p_example_history.dart';
import '../../connection/connection_registry.dart';
import '../../database/app_database.dart';
import '../../i18n/strings.g.dart';
import '../../profiles/active_profile_provider.dart';
import '../../profiles/profile.dart';
import '../../profiles/profile_connection_cleanup.dart';
import '../../profiles/profile_connection_registry.dart';
import '../../profiles/profile_management_gate.dart';
import '../../profiles/profile_registry.dart';
import '../../providers/download_provider.dart';
import '../../providers/multi_server_provider.dart';
import '../../services/discover_snapshot.dart';
import '../../services/memory/exclude_seen_store.dart';
import '../../services/memory/memory_enabled_store.dart';
import '../../services/search_recency_store.dart';
import '../../services/storage_service.dart';
import '../../navigation/tv/tv_live_tv_capability.dart';
import '../../services/unified_catalog/preferred_server_store.dart';
import '../../services/unified_catalog/unified_catalog_query_store.dart';
import '../../services/unified_catalog/source_preference_store.dart';
import '../../utils/app_logger.dart';
import '../../utils/dialogs.dart';
import '../../utils/snackbar_helper.dart';
import 'profile_switch_screen.dart';

/// Deletes [profile] after a confirmation. [pass] is the proof that its PIN, if
/// any, was given ([requestProfileManagePass]).
///
/// Deleting the active profile opens the profile chooser in its launch form on
/// the root navigator: nobody is active then, and which profile comes next,
/// with its PIN, is a choice and not a default.
Future<bool> confirmAndDeleteProfile(
  BuildContext context, {
  required Profile profile,
  required ProfileManagePass pass,
  required String title,
  required String message,
  String? confirmText,
}) async {
  if (pass.profileId != profile.id) return false;
  final confirmed = await showDeleteConfirmation(
    context,
    title: title,
    message: message,
    confirmText: confirmText,
    confirmAutomationId: AutomationIds.profileDeleteConfirm,
  );
  if (!confirmed || !context.mounted) return false;
  // The question can have been left open: ask again if it was.
  if (await currentProfileManagePass(context, profile, pass) == null || !context.mounted) return false;

  final navigator = Navigator.of(context, rootNavigator: true);
  try {
    final wasActive = await deleteProfile(context, profile);
    if (wasActive) ProfileSwitchScreen.returnToGate(navigator);
    return true;
  } catch (error, stackTrace) {
    appLogger.w('Failed to delete profile ${profile.id}', error: error, stackTrace: stackTrace);
    if (context.mounted) {
      showErrorSnackBar(context, t.errors.failedToDeleteProfile(displayName: profile.displayName));
    }
    return false;
  }
}

/// Returns whether [profile] was the active one. No other profile takes its
/// place: the caller has to let the user choose.
@visibleForTesting
Future<bool> deleteProfile(BuildContext context, Profile profile) async {
  final pcRegistry = context.read<ProfileConnectionRegistry>();
  final connRegistry = context.read<ConnectionRegistry>();
  final profileRegistry = context.read<ProfileRegistry>();
  final downloadProvider = context.read<DownloadProvider>();
  final database = context.read<AppDatabase>();
  final active = context.read<ActiveProfileProvider>();
  final storage = context.read<StorageService>();
  final serverManager = context.read<MultiServerProvider>().serverManager;
  final wasActive = active.activeId == profile.id;

  await downloadProvider.deleteDownloadsForProfile(profile.id);
  await database.deleteRecommendationDataForProfile(profile.id);
  await database.deleteAssistantMemoryForProfile(profile.id);
  await clearProfileScopedStores(storage, profile.id);
  await removeAllProfileConnectionsAndCleanup(
    profileId: profile.id,
    profileConnections: pcRegistry,
    connections: connRegistry,
    storage: storage,
    serverManager: serverManager,
  );
  await profileRegistry.remove(profile.id);

  if (wasActive) await active.clearActiveProfile();
  return wasActive;
}

/// Wipes every per-profile store of [profileId]. Runs before the profile row
/// goes, while its scope is still derivable; `userScopeForProfileId` rather
/// than `activeUserScope()` because the profile being deleted need not be the
/// active one.
@visibleForTesting
Future<void> clearProfileScopedStores(StorageService storage, String profileId) async {
  final scope = storage.userScopeForProfileId(profileId);
  // Hoofdstuk 14.8: deleting a profile wipes its remembered source choices.
  // Before the profile row goes, while its scope is still derivable.
  await SourcePreferenceStore.clearForProfileScope(scope);
  // Same rule for the profile's default server: which machine someone watches
  // from goes with the profile, it does not linger for the next one.
  await PreferredServerStore.clearForProfileScope(scope);
  // And how they had Films and Series set up (hoofdstuk 22): a genre or a
  // library selection describes what someone browses, so it leaves with them
  // rather than greeting the next profile on this device.
  await UnifiedCatalogQueryStore.clearForProfileScope(scope);
  // And what this profile's servers turned out to offer ([DEC-069]): a
  // remembered Live TV capability describes someone else's tuner, and a scope
  // that gets reused would otherwise hand the next profile a navigation item
  // for a source it has never seen.
  await TvLiveTvCapabilityStore.clearForProfileScope(scope);
  // What this profile searched for and opened (Z8): per profile since the
  // search-and-filters plan, so it leaves with the profile.
  await SearchRecencyStore.clearForProfileScope(scope);
  // And the children's ages Big P picks for: local to this profile.
  await KidsAgesStore.clearForProfileScope(scope);
  await KidsProfileStore.clearForProfileScope(scope);
  await BigPExampleHistory.clearForProfileScope(scope);
  // And whether Big P's memory was on for this profile. The remembered facts
  // live in the database and go in [deleteProfile].
  await MemoryEnabledStore.clearForProfileScope(scope);
  // And Big P's standing "nothing I watched or started" (BP-11d).
  await ExcludeSeenStore.clearForProfileScope(scope);
  // And the Home it last saw.
  await DiscoverSnapshotStore.deleteForProfile(profileId);
}
