# Pleya release notes

What changed in each Pleya build, written for the people using it. Newest first.

Pleya has shipped as a private TestFlight beta since 2 July 2026, with continuously
numbered builds. The internal engineering log lives in
`docs/CHANGELOG.md`; this file is the public one.

Every published entry carries the commit it was cut at. `scripts/gen_release_notes.sh`
reads the topmost anchor and fills the block below with everything committed since.

Only `### New`, `### Improved`, `### Fixed` and `### Notes` render on pleya.app; any other
`###` heading is dropped there without a word (`website/src/lib/server/releases.ts`).
`fastlane notes` reads this file straight, so such a heading still reaches TestFlight. That
is how "Worth checking" is meant to work, and it is the reason a note for everyone belongs
under `Notes`.

## Unreleased

<!-- BEGIN GENERATED -->
Nothing user-facing since the last published build.
<!-- END GENERATED -->

<!-- Everything below stays under Unreleased when a build is cut: it is about Pleya Server or
     about something that is not switched on in a build. -->

### New

- **Big P can use your Trakt history and watchlist.** With Trakt connected, Big P counts what
  you marked as watched there as seen and can tell you which watchlist titles are in your
  libraries. The code is in the builds from 355 on, but Trakt sign-in is not switched on in any
  build yet.
- **A Pleya Server can now be shared by a household.** The owner adds an account per person and
  decides which libraries each of them sees. A library somebody has no access to does not show
  up in their list, in their search results, or when they open a link straight to it. Watch
  position, resume and Continue Watching are per person, so two people watching the same film
  keep their own place in it.
- **Four roles, and one rung of access per library.** The owner and administrators see every
  library. A member sees the libraries they were given. A restricted account is a member with
  three differences: it cannot be given management rights, only an owner or administrator sets
  its password, and it sees no one but itself in the account list. The owner adds accounts and
  sets their libraries in Pleya Web.
- **Signing in registers the device, not just the account.** Each device gets its own session,
  which means signing out on a phone that was lost leaves the television logged in. The owner
  can see and end anyone's sessions; everyone else sees and ends their own.
### Improved

- **Ending a session takes effect while a film is playing.** A revoked session stops the stream
  it was feeding rather than letting it run to the end of the file. Measured at under half a
  second on the test rig, against a documented ceiling of two seconds.

## 2.8.1 · build 477 · 1 January 2027 · iPhone, iPad, Apple TV and Mac

<!-- commit: 546cb8211012cb7dcd78be98c60ee62e883cf7f2 -->

Available to internal TestFlight testers on iPhone, iPad, Apple TV and Mac.

### Fixed

- **Watched and unwatched changes update across Apple TV Home rows without restarting Pleya.** Mark a film or episode from a Home row or its title menu. The watched indicator and related rows update after the change succeeds. The same change is reflected in the other affected library views.
- **A pending watch change stays with the correct profile.** If you switch profiles during offline synchronisation, Pleya keeps the original change for that profile. Replaying a saved viewing no longer stops a newer stream of the same title on a Pleya Server.
- **Previous and next episode controls on Pleya Server.** Starting an episode directly or from Continue Watching now keeps the episode list in the right order. Shuffle retains its chosen order.
- **On iPhone, Recently Added follows the selected server and keeps its last known titles if a refresh fails.**
- **Downloads resume artwork on Wi-Fi, even after restarting Pleya.** Temporary connection and server errors are retried.

### Worth checking

- On Apple TV, hold Select on a film in Recently Released, mark it as watched, then mark it as unwatched. Both changes should appear on the Home screen without restarting the app.
- With two profiles, make an offline watch change, switch profiles and reconnect. Return to the original profile and verify the change syncs there. On Pleya Server, check that syncing saved viewing progress leaves a newer stream of the same title playing.
- From Continue Watching on Apple TV, start an episode from Pleya Server and choose Next, then Previous.
- On iPhone, switch servers in Libraries and check Recently Added.

## 2.8.1 · build 474 · 28 December 2026 · iPhone, iPad, Apple TV and Mac

<!-- commit: 1fb227087baaed627cd1f70a192ac8b1edf1e71d -->

Available to internal TestFlight testers on iPhone, iPad, Apple TV and Mac.

### New

- **Apple TV shows a short code next to the Plex QR code.** Four characters for `plex.tv/link`, for when scanning is
  not handy. Before anything is saved, the TV asks "Sign in as" with the name of the account. An expired code has a
  Try again button.
- **Pleya asks when a server does not answer.** If it does not know after five seconds where you left off, you can keep
  waiting or play now. Play now starts from the point this device knows, so a newer point from another device can be
  lost. The message says so. A server that answers in time starts as before, and a download starts straight away.
- **Companion Remote opens from My Pleya on iPhone.** The row sits under Watch Together. On iPad the button stays on
  Home.
- **The title menu in collections and on person pages on Apple TV.** Hold the select button on a title to open it.
- **Titles from a Pleya Server show their rating, logo and studio**, in the places where Pleya already shows them for
  Plex and Jellyfin. This needs a Pleya Server that sends them.
- **Actors and related titles for a Pleya Server.** On the page of a title, an actor opens their own page and More
  like this fills up. Apple TV also shows rows with more from the cast. This needs a Pleya Server that sends them.
- **All series can be sorted by Latest episode.** The series that most recently got something new comes first. The
  option is there when every library in the list can sort this way: Plex, Jellyfin and Emby can, a Pleya Server
  or a local folder cannot yet. On Jellyfin 10.10 a series keeps its place after a new episode.
- **The licences of the video player are in the app.** Open Source Licenses lists mpv, FFmpeg, libass and the other
  libraries built into this version. Source code in About opens the exact source of the build you are running.

### Improved

- **A short press plays a film from Continue Watching on Apple TV**, from where you stopped, on Home and in the full
  list. Hold the button and choose More info for its page. Episodes work as before.
- **Short dashes instead of fixed dots under the featured titles** on iPhone and on iPad held upright. They show when
  you swipe and are gone two seconds later.
- **Hiding a library covers more of the app.** The choice of a profile now also counts for Continue Watching, search,
  favourites, the watchlist, recommendations, Big P, "See all", person pages and related titles. It also counts when
  Pleya picks between copies of the same title, and for everything Big P looks up. With a library hidden
  on Jellyfin or Emby, the "Because you watched" rows from that server are not shown.
- **Profiles with a PIN.** Changing or deleting one, and changing its connections, asks for the PIN first. After one
  correct entry online, a Plex profile with a PIN also opens without internet. If Plex wants you to sign in again, you
  can do that from the profile picker.
- **Deleting or signing out of the active profile opens the picker.**
- **Plex owners can reload the Live TV guide.** Everyone else gets Refresh, which loads the
  channels again. Managing recordings has not changed.
- **A collection on Apple TV makes room for its titles.** The header folds away once you move into them, so names and
  years are in view.
- **New seasons and episodes move a series to the front of Recently added series** on the Series tab, with one
  card per series. On a Pleya Server this row used to stay empty. On Jellyfin 10.10 a series keeps its place,
  because that version does not pass the change on.
- **Adding a Pleya Server speaks the language of the app.** Messages on that screen are in English or Dutch; other
  languages show English. If the server already has an owner, the screen says so and signs you in with the details
  you just entered. An address typed with `HTTP://` or `HTTPS://` in capitals works.
- **Pleya keeps responding while it waits for iCloud** at startup on iPhone, iPad and Mac.

- **Audio and subtitle choices follow a series across matching servers.** Plex, Jellyfin, Emby and Pleya Server
  share choices within a profile when the series has a matching TMDB or TVDB identifier, not just a matching title.
  Local folders and Pleya Share do not share these choices. Pleya Server keeps its own existing preferences where set.
- **Language and subtitles shows one series entry; clearing it removes the choice.** If the other copy
  is changed after choosing on Pleya Server, a separate entry can remain until that server plays the series again.
- **Updated Pleya Server: stopping frees a place; the device limit is explained.** If the device limit is reached, playback
  does not start and a message explains why. This needs a Pleya Server updated to support the new behaviour.

### Fixed

- **The remote no longer gets stuck in the Apple TV player**, for example on Skip Intro next to an open chapter strip,
  or in Live TV without a buffer.
- **Moving down in a collection on Apple TV reaches the titles**, and going back returns to the title you opened, also
  on a person page.
- **The selection stays put in Continue Watching on Apple TV** when a title leaves the row or moves to another group.
- **Titles are readable in the light theme** on Home (iPhone, and iPad held upright) and on the detail page of iPad and
  Mac. The text is dark now, on a lighter part of the picture.
- **iPad and Mac genre labels no longer get cut off**, also with larger text.
- **Adding a Pleya Server works by touch and by mouse.** Continue and Sign In did nothing when tapped. The screen now
  stays busy until the server has been added.
- **Recently added series are back on Jellyfin 10.11 and Emby.** Jellyfin showed a single series, and Emby none when a
  library was hidden.
- **Libraries retry after a failed first load.** If it keeps failing you see an error with a way
  to try again, instead of an empty list.
- **Switching profiles and signing out start clean.** Home and the row on the Apple TV Home Screen fill up again with
  what the next profile loads. If signing out fails, the screen stays as it was.
- **Jellyfin 10.10 Continue Watching excludes unstarted series.** It showed the first episode of
  every series to someone who had not watched any.
- **Home and Libraries load after a slow profile switch.** When connecting took longer than fifteen seconds they
  stayed empty.
- **A watchlist title that is on Plex opens straight away.** It could show as not on your servers for up to six
  hours, with Request first. A title that was marked that way before you updated can still show Request for up to
  six hours.
- **Networks with a sign-in page no longer confuse Pleya.** A title is not marked as missing
  from your servers because of it, and a downloaded film keeps its details and stays in Downloads.
- **Adding a Pleya Server asks for the address again** when the address you typed cannot be right.
- **A waiting download continues when its server comes online later** or comes back.
- **The watchlist notices a server you add or remove.** A title that was not found on your servers is looked up again
  when a server is added or comes back, and on the others when one is removed.
- **A list of episodes that fails to load shows an error** instead of an empty list. Episodes that were already
  loaded stay.
- **Choosing two titles on a slow server opens one player**, with the last title you chose.
- **Cancelling a recording that fails says so**, instead of saying that scheduling failed.
- **Source code, Privacy and Plezy in About work on Apple TV.** They show the address with a QR code. A long licence
  text scrolls with the remote.

- **Slow downloads or offline servers no longer block the rest.** If the server itself stops answering,
  only its downloads wait. A slow individual request can still take time to finish.
- **Downloads wait per rejected account; three errors stop only that server.** Other accounts and servers keep going; three actual
  errors in a row stop only the affected server's downloads.
- **When Plex reports a title unavailable, Pleya no longer plays or downloads its cached file.** This includes
  an error page instead of an ordinary response. Offline cache behaviour is unchanged.
- **Watchlist Available keeps titles still on another server**, including after adding or
  removing a server. It updates when the new lookup finishes.
- **Jellyfin and Emby remember audio changes via the source list.**

### Worth checking

- Apple TV: press a Continue Watching film, then hold it for More info.
- Apple TV: open a collection, move down and hold a title.
- iPhone: swipe Home features in light and dark themes.
- iPhone: use Companion Remote in My Pleya to control TV or Mac.
- Switch profiles; check Home only shows the new profile.

- Choose audio and subtitles on a series with matching TMDB/TVDB IDs, then play the other server copy. Clear the
  series choice in Settings. Local folders and Pleya Share are excluded.
- Queue downloads on two servers; check a slow or offline server does not block the other.
- On an updated Pleya Server, stop and start titles; try its simultaneous-device limit.

### Notes

- Local database updated. Downgrading is untested.
- Update all devices: older builds can remove shared language choices through iCloud.
- Not yet checked on real devices. Please report issues.

## 2.8.1 · build 473 · 24 December 2026 · iPhone, iPad, Apple TV and Mac

<!-- commit: 45867a77ac989d80937e1b1bdefb0dacbc2fee19 -->

Available to internal TestFlight testers on iPhone, iPad, Apple TV and Mac.

### Improved

- **Pleya Server episodes now carry more evidence for source switching.** The app reads
  file size and duration, so the same file can be recognised across servers when episode
  identity is otherwise uncertain, including Specials. Identifiers and dates inferred from
  a series match do not overrule stronger episode evidence.
- **More accurate video information from Pleya Server.** The app reads bitrate, HDR and
  Dolby Vision details from versions and uses bitrate in source selection and buffering.
  A server that does not provide the new fields behaves as before.

### Notes

- Richer title details, logos, related titles and watched episode counts need an updated
  Pleya Server. So do the new video labels, file sizes and episode linking. The app does not
  update your server.
- On Mac, build 473 also includes all the changes from builds 471 and 472.
- On Apple TV, try a normal text subtitle and a text subtitle converted to ASS at Small,
  Medium and Large, including full screen and zoom. Intentionally styled ASS subtitles
  retain their own styling. Physical device verification is still open.

## 2.8.1 · build 472 · 23 December 2026 · iPhone, iPad and Apple TV

<!-- commit: cae7a77d562adcd6f24f6c802b776ab7beb1093a -->

Available to internal TestFlight testers on iPhone, iPad and Apple TV.

### New

- **One panel for subtitles, audio and quality in the iPhone player.** The tracks button opens a
  panel with three tabs. Subtitle size, the delays and subtitle search are in it, and the quality
  row in the playback settings opens the same panel. iPad and Apple TV keep their own panels.
- **Filters and sorting on iPhone offer what the Apple TV side panel offers** in All Movies and
  All Series. Sorting lists thirteen fields, and choosing the current one again reverses the
  direction. The filter sheet has the quick choices, a decade row and a row for each category
  your servers list.
- **Several values in one filter category of a library.** Two genres now means either of them.
  The sheet stays on the list of values while you tap, and the grid behind it reloads as you go.
- **One side panel on every catalogue page of Apple TV.** A single library opened from Libraries,
  offline Movies and Series, and "All" from one of your own Home rows now show the side panel
  over the grid, like All Movies. The rail of three rows with the older filter and sort panels
  is gone from those pages.

### Improved

- **The iPhone detail page has five actions under the main button**: Watchlist, Trailer, Watched,
  Download and More. Rate moved into More. The main button names the time left, and the source
  is a row next to audio and subtitles when a title has more than one.
- **The Apple TV detail page has four buttons.** The main button names the episode and the time
  left, with Play from Beginning, Watchlist and More next to it. Watched and Rate are in More.
  Picture, sound, subtitles and source sit on one line under the buttons.
- **The iPhone profile picker and the screen while a profile loads are redrawn.** The picker has
  the Pleya logo above "Who's watching?", square tiles, an Add tile of the same size and the PIN
  marker inside the tile. The loading screen shows the picture and name of the profile you chose.
  Both are readable in the light theme.
- **Fewer confirmation messages.** Pleya no longer confirms what you can already see where you
  tapped: marking a title on its detail page, the watchlist button, a download you resume,
  restart or delete, and the download of a single film or episode. On Apple TV this covers the
  watchlist button. Errors, offline messages and results that are not on screen still get a
  message.
- **A visit to All Movies or All Series stores nothing.** When you open the catalogue on one
  library, or from "All" on one of your own Home rows, a filter or sort you change applies to
  that visit only. Clearing takes you back to the filter you came in with.
- **Episodes of a series on more than one server are matched on more than their number.** Pleya
  first looks at the IMDb, TMDB and TVDB numbers and the air date, and only then at season and
  episode number, so watched state, resume position and playback do not land on a different
  episode when servers number a series differently. The same file on two servers also counts as
  the same episode. Where there is nothing else to go on, the number decides, as before.
- **Trakt sign-in moved to Trakt's new address**, and the watched and rating lists are read to
  the last page instead of only the first. Disconnecting removes the link on your
  device first. This only applies to a build that has Trakt sign-in switched on.

### Fixed

- **iPhone XR and iPhone 11 get the iPhone layout.** They were shown the iPad layout. On these
  phones the app now stays in portrait outside the player, and the Liquid Glass setting appears
  (off by default), as on other iPhones.
- **Apple TV keeps you signed in when the system clears the app's cache.** tvOS may empty the
  folder that holds your sign-ins, which sent you back to the QR sign-in. Pleya now keeps a copy
  in the keychain of that Apple TV and restores it. After reinstalling the app you sign in again.
- **Text subtitles that were converted on the way to the player follow the subtitle size you
  chose.** They were always drawn at one size, and smaller on a widescreen film. Subtitles with
  their own styling stay as their maker made them.
- **Watch history stays with the right person** on a device with more than one profile. A profile
  that uses another profile's Jellyfin or Emby sign-in no longer imports that history as its own,
  and a local profile no longer imports the Tautulli history of the Plex account holder.
- **Preview pictures while scrubbing work again on Jellyfin 12.** Emby lists now carry year,
  ratings and watch date, so Continue Watching sorts by when you watched, and direct play is
  reported as direct play.
- **Downloads and sync rules on Jellyfin and Emby include collections inside a collection.** An
  existing sync rule picks them up after you remove it and switch it on again.
- **A blocklisted title in Requests says "Blocklisted" and has no request button.** Pleya used to
  offer a request the server always refused. This applies to Jellyseerr and Seerr 2 or later.
- **A series with a different title on each server is one card in Continue Watching.** A card
  keeps its place when a server comes online or drops out, and the row no longer reloads on every
  progress update during playback.
- **Apple TV: More info in Continue Watching opens the title** on the right episode instead of
  playing it. When a card disappears from a Home row, focus moves to the same title or the card
  next to it, and Home no longer takes focus back from another page.
- **A series with no episodes yet no longer shows as watched.**
- **A hidden library no longer opens the whole catalogue.** Apple TV does not offer "Open in All
  Movies" for a library that is hidden, and one of your own Home rows on a library you hide
  counts as empty straight away.
- **The library quick picker on iPhone opens the library you picked.**
- **A filter that matches nothing shows nothing, not the whole library.** That went wrong on a
  Pleya Server for a decade combined with a year outside it, and for a label filter. A library
  with no match now says "Nothing matches these filters" and offers Clear filters, instead of
  saying the library is empty.
- **A sort you cleared in a library stays cleared.** "See all" on a row only offers the sorts it
  can carry out, and a local folder and Pleya Share sort titles the way the catalogue does.
- **Big P says so when a check stopped at its limit.**

### Notes

Worth checking on hardware:

- Messages: check that you get fewer confirmations when marking a title, using the watchlist and
  downloading.
- iPhone: try the filters and sorting in All Movies and All Series. They offer the same as on
  Apple TV.
- Library: select several values within one filter category.
- Apple TV: open one library from Libraries, offline Movies and Series, and "All" from one of
  your own Home rows. The side panel appears over the grid, and the bar on the left is gone.
- Apple TV: use the app as usual for a few days. You should stay signed in to your servers.
- Not yet checked on a device: staying signed in after tvOS clears the app's cache (tvOS decides
  when that happens, so it cannot be forced), and the subtitle size of converted text subtitles.

## 2.8.1 · build 471 · 21 December 2026 · iPhone, iPad and Apple TV

<!-- commit: 7739bb64b0c7b08e39022a0cfb0dfb6d89b46023 -->

Available to internal TestFlight testers on iPhone, iPad and Apple TV. (#722, #723, #724)

### Fixed

- **Apple TV subtitle size stays consistent when changing the picture fit or zoom.**
- **Pleya Fly reconnects after Apple TV wakes from sleep.** The iPhone should discover the TV again
  and show the Fly card.
- **Pleya Server sign-in handles rejected sessions and refresh attempts more clearly.** A rejected
  session offers a new sign-in, with the server and account filled in. The paired server update
  records a refresh-attempt identifier for troubleshooting.

### Notes

Worth checking on hardware:

- Apple TV: sign in to Pleya Server again once, leave the TV asleep overnight, then open Pleya.
  It should not ask for another sign-in.
- Check the chosen subtitle size at normal fit and zoomed picture size.
- After the Apple TV sleeps, open Pleya Fly on iPhone and check that the TV and Fly card appear.
- If a sign-in fails again, note the time and share the device log ID with the developer privately.

## 2.8.1 · build 468 · 8 December 2026 · iPhone, iPad, Apple TV and Mac

<!-- commit: 4c4d5b2e21397fca73af8e3ea50517c432854744 -->

Available to internal TestFlight testers on iPhone, iPad, Apple TV and Mac.

### Fixed

- **New titles show up in All Movies and All Series.** They already appeared on Home, but the
  catalogue kept the list it loaded when you first opened it. Opening the page on a list older
  than two minutes now reloads the visible part first (at most a few seconds), and a new title
  gets its place in the sort order. While the page is open the order stays put; a title that
  arrives then gets its place the next time you open the page. A server that stays offline does
  not stop this. On Apple TV the page then opens at the top instead of on the card you left.
  With the local index switched on, a freshly added title is picked up at the next sync instead
  of after an hour.
- **The iPhone detail backdrop is cropped around the face or subject**, the same way the Home
  hero already was. Before, a face off to one side could fall outside the picture.
- **The list stays where it was after a choice in the long-press menu.** Marking a title as
  watched or unwatched, or deleting it, no longer blanks the grid and jumps you back to the top
  of All Movies, All Series or a library.
- **The scroll wheel on iPhone follows a list that loads more** while you hold it at the end,
  and now turns along, without ticks, when you scroll the list normally (not with Reduce Motion
  on).
- **Apple TV episode rows start at episode 1.** The extra season card in front of it is gone;
  the season action below the row still resumes the season. The player timeline on Apple TV is
  now one continuous bar without chapter markers, so that setting no longer shows there. The
  chapter menu stays.

### Notes

Worth checking on hardware:

- iPhone: the detail page of a film with the face off-centre (Ebenezer is a good one). The face
  should be in view, not cut off at the edge.
- All Movies and All Series on any device: a film added to the server shows up after reopening
  the page.
- Long-press a card halfway down All Movies, mark it as watched, and check the list stays put.
- Apple TV: open a series; the row starts at episode 1 and the player timeline shows no chapter
  gaps.
- iPhone: hold the scroll wheel at the end of All Movies and check it follows as more titles
  load.

## 2.8.1 · build 465 · 14 November 2026 · iPhone, iPad and Apple TV

<!-- commit: 377dfee0e69fd11cdbced8263f26d086f124362a -->

Available to internal TestFlight testers on iPhone, iPad and Apple TV.

### New

- **Delete a title from All Movies and All Series.** The menu on a card now offers "Delete from
  server", one row per server you may delete on: Plex as the owner, Jellyfin and Emby as an
  administrator, and a Pleya Server whose owner switched file deletion on. A title on two
  servers keeps its other copy, and the dialog names the server (and the library, when one
  server holds the title twice). On Apple TV the catalogue menu calls this "Manage".
- **Deleting on a Pleya Server erases the files.** Only the owner or an administrator sees the
  action, and only when the server has it switched on. If some files could not be removed, the
  message says how many went and the list refreshes; a title with a file left stays.
- **Mark a whole season or series as watched or unwatched in one go on a Pleya Server.** Older
  servers get the same result one episode at a time; if that stops halfway, the episodes already
  marked show as marked.
- **Big P can refresh the metadata of a single title on a Pleya Server**, as it already could on
  Plex, Jellyfin and Emby.
- **A scan shows when the next one is due** on a Pleya Server, Jellyfin and Emby. Plex does not
  report that time.

### Improved

- **Resuming a converted title on a Pleya Server starts where you left off.** Switching
  quality or audio track halfway also continues from the same point instead of 0:00.
- **The iPhone and iPad player controls are tighter and easier to hit.** Play is larger, previous and
  next sit next to it, the bottom row is centred, and the timeline has a round handle with a
  touch area across the times. A film with no neighbours shows no previous or next.
- **The Apple TV player sits clear of the TV edge.** The transport row moved up out of the
  overscan band, all player text is at least 23 pt, the sleep timer shows its options in two
  columns so "2 hours" is visible, and the focused button uses one flat tile style.

### Notes

Worth checking on hardware:

- Apple TV: transport row clear of the bottom edge on your TV, text readable from the couch,
  one focus style along the row, sleep timer in two columns.
- iPhone, portrait and landscape: player controls, the timeline handle, and the next-episode
  card staying clear of the controls. A swipe up that starts on the times now seeks instead of
  opening the panel.
- All Movies and All Series: "Delete from server" on Plex (owner), Jellyfin and Emby
  (administrator); on Apple TV through "Manage".
- Pleya Server: delete a film, a season and the last episode of a season; mark a season as
  watched; resume a film that needs converting, and change quality halfway.

## 2.8.1 · build 463 (Apple TV) and build 464 (iPhone, iPad and Mac) · 13 November 2026 · iPhone, iPad, Apple TV and Mac

<!-- commit: 483819c7ae2afd281c2e2bc900bff17b535f2664 -->

Available to internal TestFlight testers on iPhone, iPad, Apple TV and Mac.

### New

- **Requests open on a decision list.** If you manage requests, tiles at the top count
  what is waiting for you, what is on its way and, on iPhone and iPad, which reports are
  open. Below them the requests that need your answer come first, oldest on top, with
  Approve and Decline on each row. You can tick several and approve them in one go, or
  swipe: right approves, left asks before it declines. The menu behind a row shows seasons,
  quality, who asked and whether the title is already in Pleya.
- **Reports read as a conversation.** A report shows its replies as messages, with quick
  answers that fill the reply field so you can still edit before sending.

### Improved

- **On Apple TV, Select on an episode plays it.** On a series page the press used to open
  the episode page first when Episode Action was set to Open Details. It now plays from the
  season tab and from the rows on that page. The episode page is one long press away,
  under View details. Everywhere else Episode Action works as before.

### Fixed

- **A film from Pleya Server keeps playing after a network drop.** On Apple TV build 462 a
  film kept loading forever once the connection dropped 45 minutes in, because the player
  reconnected with a sign-in that had expired after 15 minutes. The player now uses a
  stream session that stays valid for as long as the film is open, also while paused.
- **Artwork that failed to load is tried again.** A download that got stuck while the
  device slept used to hold its place for good, and a failed image stayed empty. Downloads
  now time out, and Pleya retries after 2 and 10 seconds and again when the app or a server
  comes back.
- **Cast photos for Pleya Server titles.** Pleya Server has no cast photos yet. If the same
  title is also on Plex or Jellyfin, the detail page borrows the photos from there.
- **A Pleya Server that is slow at start-up comes back.** One missed answer while the app
  started used to hide the server for the whole session. Pleya now checks again after 10,
  30 and 90 seconds.
- **The Pleya Fly card on iPhone should now show up while the Apple TV is playing.** The
  iPhone kept comparing against the servers it knew at launch and missed the Apple TV when
  a server signed in later. The card also follows the Receive Pleya Fly setting while Home
  is open.
- **The focus ring on the player's play button is rounded.** On Apple TV and Mac the
  focused button looked like a hard square because ring and button used different corners.

### Notes

- Worth checking on Apple TV: the play button ring in the player, Select on an episode,
  and View details in the long-press menu of an episode card. None of these has been seen
  on a simulator or a device yet.
- Worth checking on iPhone: the Pleya Fly card while the Apple TV plays.

## 2.8.1 · build 462 · 11 November 2026 · iPhone, iPad, Apple TV and Mac

<!-- commit: 8820ca925d46bb2faffecea791665afabf823447 -->

Available to internal TestFlight testers on iPhone, iPad, Apple TV and Mac.

### Fixed

- **Catalog posters can fall back to another source.** If the selected source has no
  poster, cannot provide its image URL or fails to load it, All Movies and All Shows try
  the other sources already identified as the same title. This works in either direction
  between Pleya Server and the other connected servers. Playback and watch progress keep
  their existing source selection.
- **Movie bonus folders stay out of the ordinary film list after a scan.** Pleya Server
  recognizes Featurettes, Extras, Trailers and Samples subfolders while retaining their
  files, item identity and watch history.

### Notes

- Pleya Server titles with an ambiguous match still need an owner or administrator
  to confirm the correct title before their sources can share artwork.

## 2.8.1 · build 461 · 10 November 2026 · iPhone, iPad, Apple TV and Mac

<!-- commit: a277fe84edea1f84c174dcdd3e060b4258ed84bf -->

Available to internal TestFlight testers on iPhone, iPad, Apple TV and Mac.

### Fixed

- **Continue Watching compares sources with and without a year in the title.** A series
  such as Brothers and Brothers (2026) can now be compared on its provider IDs before the
  app decides whether the cards belong together. Titles alone still never merge.
- **Resume and Next Episode use the same shared watch state.** A completed copy is reconciled
  with other copies before it leaves the row, so an older position cannot undo a newer finish.
  Active rewatch progress stays available.
- **Pleya Fly discovery can recover after an iPhone network socket closes.** A failed listener
  is cleared so the existing retry can find the Apple TV again after the app resumes.

### Improved

- **Folder-style years disappear from displayed titles.** The separate year and original server
  metadata stay available.
- **iPhone player controls use more of the landscape screen.** Compact transport and footer
  actions spread across the available safe width.
- **The mobile hero shows a Watched label.** Settings artwork reuses the existing iOS face crop.
- **Library management is reachable from All Movies and All Shows.** Artwork, metadata and Plex
  matching use the selected source and existing owner or administrator permissions.

### Notes

- The proposed new Apple TV player design is a separate draft, not a replacement player in
  this build. Physical validation of the Fly card, the reported fully watched
  season and the two Brothers sources remains open.

## 2.8.1 · build 460 · 10 November 2026 · iPhone, iPad and Apple TV

<!-- commit: c731d4ef1f795b6bf824fd7989423ccc78abe3b4 -->

### New

- **Movie and episode alerts can show the title and poster on iPhone and iPad.**
  This needs the updated Pleya Server, notifications enabled for that server, and iOS
  notification permission.

### Notes

- iOS preview settings control what appears on the lock screen. If the poster cannot load,
  the title remains; content that cannot be opened falls back to the general Pleya alert.
- Apple TV includes the recent offline-index changes: two titles scan at a time and the saved
  index is decoded row by row. These changes have not been measured on a physical Apple TV.
- Worth checking: receive a new-title alert with the app closed, expand it to see the poster,
  and confirm that opting out stops new alerts. Title and poster on a physical iPhone remain
  to be confirmed for this build.

## 2.8.1 · build 459 · 10 November 2026 · Apple TV

<!-- commit: a9c1a175aca43399be04b095b14c398d16c0fc4c -->

### Improved

- **An offline index scan gets in the way of scrolling less.** Build 457 scanned four titles at
  a time. On the older Apple TV, Alle films then missed 5 percent of its frames in two
  measurements during a rescan, against 2 percent on build 455. The Apple TV now scans two
  titles at a time. iPhone, iPad and Mac keep four.
- **Loading the offline index takes less memory.** At start each index file was read whole and
  turned into one large structure before the entries were made from it. It is now read in
  small blocks, one entry at a time. In a test on a Mac with made-up entries, loading an index
  the size of the one on the older Apple TV peaked at 81 to 83 MB instead of 160 MB.

### Notes

- Neither change has been measured on an Apple TV yet. Build 457 peaked at 359 MB of memory on
  the older Apple TV, 9 MB over the target of 350 MB. Whether this build stays under it is open.
- A full sync can take longer than on build 457, where it took 164 seconds: the Apple TV now
  scans two titles at a time instead of four.
- Worth checking on the older Apple TV, with the offline index already on: Instellingen >
  Bibliotheken > Nu synchroniseren, then scroll Alle films for a minute while the scan runs.

## 2.8.1 · build 458 · 10 November 2026 · Mac

<!-- commit: 3eff12fc4ad99b6b325d5c683ff8c5bc3c81faef -->

### Improved

- **The offline index scans faster**, as in build 457: four titles at a time, and a Pleya Server
  scan no longer asks again for a show or season it already received.

### Notes

- This is the first Mac build since 453. It brings everything listed for builds 455, 456 and
  457 to the Mac, apart from notifications, which are on iPhone and iPad only.
- Worth checking: nothing in this build has been checked on a Mac yet. Play something from each
  server you use and open a video file from Finder with Pleya.

## 2.8.1 · build 457 · 10 November 2026 · iPhone, iPad and Apple TV

<!-- commit: abcb4bb386c24adc9232c9f0434fe079441295d0 -->

### New

- **Notifications from your own Pleya Server on iPhone and iPad.** Under My Pleya > Notificaties
  you choose per server whether you want a notification for new films or new episodes. iOS asks
  for permission only when you switch one on. The notification says that something new arrived,
  without a title, and several new items at once arrive as one notification. Only the profile
  that is active on the device gets them; switching profile or signing out stops them for the
  profile you left.

### Improved

- **The offline index scans faster.** Every library now scans four titles at a time instead of
  one after the other, and a Pleya Server scan no longer asks the server again for a show or
  season it already received in a list.

### Notes

- Notifications need a Pleya Server that has been updated for them. Until your server has that
  update, the Notificaties switches do not appear.
- The Mac build of these changes is 458.
- Worth checking: on iPhone, switch on notifications for new films once the server is updated,
  add a film to a library, and see that one notification arrives. Then switch to another
  profile and check that no further notifications for the first profile arrive.
- Worth checking: a full offline index sync on the older Apple TV, and how long it takes.

## 2.8.1 · build 456 · 9 November 2026 · iPhone, iPad and Apple TV

<!-- commit: 031401ee51b5351e78594aeea4d4b05369f73416 -->

### New

- **Seerr reports on iPhone.** When your Seerr account may see reports, My Pleya shows a
  Meldingen row. It lists open, resolved and your own reports, opens one with its conversation,
  and lets you reply. An account that may manage reports can resolve or reopen one. A change
  Seerr does not confirm is shown as unconfirmed.

### Improved

- **New player controls.** The title and quality line sit in the bottom block next to the
  timeline, with one set of colours for the play button, timeline and buffer. On iPhone and
  iPad play and skip sit in the middle, settings and tracks in the row above them.
- **Requests on Apple TV has a new overview**, and the Series and Films pages on Apple TV get a
  smaller header. On iPhone the Requests list and title page are more compact.
- **The offline index loads with less memory.** The index file is now read and decoded in the
  background instead of first being copied into the app's main memory.

### Fixed

- **One card per title in Continue Watching.** Two servers that hold the same film could show it
  as two cards when one Plex library names it differently from the other, or when a library
  still uses the old Plex agent. A title is now one card when its IMDb, TMDB or TVDB number
  proves it is the same film or series. Titles without such a number stay apart: a matching
  name, poster or year is not proof.
- **On Apple TV the line under Continue Watching describes the card the remote is on**,
  also after Home reloads in the background, and no longer jumps back to a poster while "Alle"
  has focus.
- **A swipe on the Siri Remote no longer jumps through a playing film.** While a film plays, a
  horizontal swipe shows the controls. Swipe scrubbing still works when the film is paused.
- **The Meenemen card now shows up on the iPhone.** The Apple TV announces a player from the
  moment it opens, before it can say what plays. A phone that asked in those first seconds got
  no answer and never asked that Apple TV again, so the card on Home stayed away for the whole
  film. The phone now asks again after a short wait, and keeps asking on its own instead of
  waiting for the Apple TV's announcement to change, which it never does while a title plays.

### Notes

- Worth checking: Continue Watching on the Apple TV. If one title still shows twice, turn on
  debug logging in the settings, open Home, and upload a log. The log now says why two cards
  stayed apart, without naming the title.
- Worth checking: start a film on the Apple TV with Pleya open on Home on the iPhone. The
  "Speelt op" card should appear within about fifteen seconds once the film plays, or half a
  minute later if the Apple TV took long to start it; then tap Meenemen.
- Worth checking: swipe left and right on the remote during playback, then pause and swipe.
- Not on Mac in this build.

## 2.8.1 · build 455 · 9 November 2026 · Apple TV

<!-- commit: b29f1fd82f38f33650c06a6ffe34668fd4aa9516 -->

### Improved

- **The offline index fills much faster from Pleya Server.** A first sync asked the server about
  every episode separately: 6,698 requests and 13 minutes for one series library. It now uses
  the list it already has.
- **The offline index is smaller.** Seasons and episodes are stored without cast, versions and
  their own still. Offline, an episode list shows the season or show poster. Films and series
  keep everything.
- **Choosing which posters to refresh sorts once.** On build 452 a sync that skipped every
  library still took 40 seconds, and the poster choice re-sorted its list for every title. It
  now sorts once; the re-measurement on this build shows how much of the 40 seconds that was.

### Notes

- These are the offline index changes that build 454 left for the next build. The grid and
  poster lookup changes are in 454.
- Worth checking on the older Apple TV: Instellingen > Bibliotheken > Offline index inschakelen,
  then scroll Alle films and Alle series for a minute during the sync and a minute after it.

## 2.8.1 · build 454 · 9 November 2026 · iPhone, iPad and Apple TV

<!-- commit: b799f54400d6341e7f4f292769f21ce3c37acb02 -->

### Improved

- **Scrolling Alle films does far less work.** On the Apple TV 4K (2nd generation), build 452
  dropped 29 percent of the frames while you scrolled Alle films, against 2 percent for Alle
  series. A scroll step used to repaint every film card in the grid; now no card repaints, and
  the cost no longer grows with the number of films. How much smoother it is on the Apple TV
  itself is what this build is meant to show.
- **Posters on a card are found without disk reads.** The grid looked up a poster about 1,400
  times a second, and each lookup hashed the path twice and checked the file on disk. A lookup
  is now two reads from memory.

### Fixed

- **"Laatste synchronisatie" moves again.** It stayed on an old date when a library that is no
  longer synced was still in the index. It now follows the libraries that are synced, and the
  ones the index shows when you are offline.
- **A film's page keeps its artwork when the cached poster file is gone.** It falls back to the
  artwork that was downloaded with the title.

### Notes

- Worth checking on the older Apple TV: scroll Alle films and Alle series for a minute during a
  library sync and a minute after it, and send the log.
- Build 453 was announced for Apple TV, but that number went to the Mac build. This build carries
  the Apple TV changes it described, apart from the offline index changes, which come in the next
  build.

## 2.8.1 · build 453 · 9 November 2026 · Mac

<!-- commit: b799f54400d6341e7f4f292769f21ce3c37acb02 -->

### New

- **Pleya plays video files from Finder.** Pleya shows up under Open With for video files such
  as mkv, mp4, mov and avi and starts the file in the player. iPhone and iPad have had this
  since build 355.

### Notes

- This is the first Mac build since build 296 (24 September). It brings the Mac level with
  the iPhone and iPad builds up to 454, so everything listed for those builds applies here too.
- Worth checking: open a video file from Finder with Pleya, and play something from each server
  you use. Nothing in this build has been checked on a Mac yet.

## 2.8.1 · build 452 · 9 November 2026 · Apple TV

<!-- commit: a05d9ca99d1aeab170afec687548b1a09144de64 -->

### Improved

- **A failed log upload no longer leaves an error standing.** The notice goes away after eight
  seconds, and a later upload that works clears it straight away.

### Notes

- This build is for measuring. With debug logging on, the log now records what a library sync
  costs (requests per kind, disk writes, rebuilds of the read index) and how many frames run
  late while you scroll, with and without a sync running. The log change does not change how
  the app behaves.
- Worth checking on the older Apple TV: Instellingen > Lokale bibliotheek > Nu synchroniseren,
  then scroll Alle films and Alle series for a minute during the sync and a minute after it, and
  send the log.

## 2.8.1 · build 451 · 8 November 2026 · iPhone, iPad and Apple TV

<!-- commit: b4e898c274d3bf5c19fbde5e1f8d5f9881bdc9ac -->

### New

- **Take the film with you.** While the Apple TV plays, an iPhone on the same network shows a
  card on Home: "Speelt op" with the TV's name and a Meenemen button. One tap and the phone plays the
  same title in sync, muted, with a Geluid aan button. The Apple TV keeps playing. Pause and
  skip work on both screens. If the phone stalls or locks, the TV plays on; when the TV stops,
  the phone stops too. The Pleya Fly picker on the Apple TV has a Meenemen row next to
  Verplaatsen as a second way in. Only the TV writes watch progress.
- **Pleya Fly works with Pleya Server.** A household that only uses Pleya Server can now move
  playback between iPhone and Apple TV. The server signs a short-lived proof of who you are, so
  a restricted account cannot pose as the owner and skip the PIN.
- **Empty trash and refresh metadata on Pleya Server.** The library menu for an owner or
  administrator has Empty trash, which removes titles whose files are all gone, and Refresh
  metadata now runs the metadata round again for every film and series in the library (it used
  to start a scan). Empty trash removes nothing when a
  share looks unmounted. Running Pleya Server jobs show up in the tasks panel and can be
  stopped there.

### Notes

- Needs the Pleya Server update deployed on 8 November 2026. On an older server Empty trash and
  Pleya Fly are missing, and Refresh metadata falls back to a scan.
- Worth checking: Meenemen from the Home card and from the Apple TV picker, with the phone in
  another room; and Pleya Fly on a profile that only has Pleya Server.
- Not yet checked on hardware: Meenemen as a whole, the phone resyncing after it was locked,
  the phone stopping when the TV stops, and the PIN switch from the Apple TV picker.

## 2.8.1 · build 450 · 8 November 2026 · iPhone, iPad and Apple TV

<!-- commit: b37b3b4b3d87f5173ba0d4c30127a432738090c7 -->

### Improved

- **Tap the active tab to jump to the top.** On iPhone and iPad, tapping the tab you are
  already on in the bottom bar scrolls that page back to the top.
- **Pleya Server libraries can be scanned from the library menu.** An owner or administrator
  of a Pleya Server now gets the library menu with Scan library files and Refresh metadata.
  Jellyfin and Emby administrators get Scan library files as well.

### Fixed

- **Apple TV is less likely to run out of memory when you skip through a 4K HDR film.** Pleya
  quit when you skipped ahead right after starting a 4K HDR film, or opened the player panel.
  The system log showed Pleya hitting the 2 GB memory limit that tvOS sets per app. The video
  decoder now holds fewer frames at once, and the interface on Apple TV draws in standard
  colour, which should need less memory for its screen buffers. Video still plays in HDR.
- **Menus and sheets open on their first option.** The library menu and other sheets with a
  list opened with Close selected at the bottom; they now start on the top row. You notice
  this with the remote or a keyboard.

### Notes

- Worth checking on Apple TV: start a 4K HDR film, skip ahead straight away, and open and
  close the panel a few times. If Pleya still quits, a sysdiagnose shows how much memory it
  used.
- Worth checking on Apple TV: the menus and posters look the same as before. Posters with
  very wide colours may look a little flatter.

## 2.8.1 · build 449 · 8 November 2026 · iPhone, iPad and Apple TV

<!-- commit: 32c7516a4055d98f922131f99f5527422c64423e -->

### Improved

- **Scrolling All Movies and All Series should stall less while the library refreshes.** The
  background refresh that keeps the library up to date read every title from a Pleya Server
  one by one and asked twice for each list of seasons and episodes. In one test library a
  refresh now makes about 600 requests instead of about 3,750, which leaves the grid more
  room while you scroll.

### Fixed

- **Apple TV is less likely to quit when you open the player panel during a 4K film.** tvOS
  closed Pleya because the device ran out of memory. Pleya now keeps a smaller video buffer on Apple
  TV, and the panel no longer draws a background blur that could not be seen over the video
  anyway.

### Notes

- Worth checking on Apple TV: play a 4K film and open and close the panel with a swipe down
  a few times. If Pleya still quits, send a log; the system log shows whether it was a memory kill.
- Worth checking on Apple TV: open Pleya, go straight to All Movies and scroll down quickly.

## 2.8.1 · build 448 · 7 November 2026 · iPhone, iPad and Apple TV

<!-- commit: e91627eb239db4b0802dffbc2038beecc04e94f8 -->

### Fixed

- **Watched marks show on every copy of a title.** When a film is on both Plex and a Pleya
  Server, finishing it on one, or marking it watched or unwatched yourself, now shows straight
  away on the film's card and in its menu in the film and series lists. Before, the card could
  keep the old state for an hour or longer.
- **The iPhone home banner keeps the face in view.** The banner image is cropped around the
  largest face in the picture, or else the main subject, instead of the middle of everything
  that stands out. Images framed under the old rule are worked out again once.

### Notes

- Worth checking on Apple TV: finish a film that is on both Plex and Pleya Server, then look
  at its card under Films. Mark it unwatched from the menu and check the card follows.
- Worth checking on iPhone: banners such as The Mongoose and Primetime show the main person,
  not the background.

## 2.8.1 · build 447 · 6 November 2026 · iPhone, iPad and Apple TV

<!-- commit: 416d59f987c431445bebf4245cd2fb117f184730 -->

### New

- **Requests can combine filters.** Genre, year, streaming service and sort order now work
  together on the Requests page on iPhone, iPad and Apple TV. Coming Soon lists films and series
  that have not been released yet, and Rating only counts titles with at least 100 votes.

### Improved

- **The iPhone hero keeps the subject in frame.** The card now crops each backdrop around the
  part of the picture that matters, such as a face or the main figure, instead of always cutting
  the middle. The check runs on the phone once per image, and the first frame still shows the
  old crop.

### Fixed

- **A series appears once in Continue Watching.** When two of your servers are at different
  episodes of the same series, the row now shows a single card with the episode you watched
  last. Two cards stay only when Pleya cannot prove from the series ids that they are the same
  show; a matching title alone is not enough.
- **Films that are in your library but not released yet now appear in the hero.**
- **Subtitles keep their size and place when you zoom or crop the picture to fill the
  screen.** Styled (ASS) subtitles used to grow with the picture in those modes.
- **Episodes without their own still show the series artwork** on the iPhone, iPad and Apple TV
  rows that were still showing an empty tile, and on Pleya Web.

### Notes

- Internal iOS/tvOS TestFlight build, one build number for iPhone, iPad and Apple TV.
- Episode stills from TMDB for Pleya Server need a server update and a metadata round; until
  then, those episodes show the series artwork.
- Not yet checked on a device: the iPhone hero crop, subtitle size under zoom, the single
  Continue Watching card on Apple TV, and the Requests filters.

## 2.8.1 · build 446 · 5 November 2026 · iPhone, iPad and Apple TV

<!-- commit: bd106da29f31288c2b629009ce23f13d7379ee12 -->

### Fixed

- **A series page continues where you actually are.** When a series is on more than one of your
  servers, the page now checks the other copies too, so Resume picks the episode you were last
  watching on any of them instead of an older one on the server you happened to open.
- **An episode that you stopped in the last minute counts as watched** when Pleya decides where a
  series continues, so a position left during the credits no longer pulls you back to that
  episode.
- **Continue Watching cards on iPhone and iPad show artwork for every episode.** An episode
  without its own still now shows the series artwork instead of an empty tile.

### Notes

- Internal iOS/tvOS TestFlight build. iPhone, iPad and Apple TV carry the same build number this
  time. Not yet checked on a device: Resume across servers on a series page, and the series
  artwork on Continue Watching cards.

## 2.8.1 · build 444 (iPhone and iPad) and build 445 (Apple TV) · 5 November 2026 · iPhone, iPad and Apple TV

<!-- commit: 2c5f4b765d7cd14f7baf5e9a2d9430da7d4fecc4 -->

### Improved

- **The top bar on Apple TV switches page as soon as you land on a tab.** Moving right to Films
  shows the films straight away; Select is no longer needed. A fast sweep across several tabs
  skips the pages in between.
- **Apple TV feels lighter while you browse.** The offline library walked every series and
  season again every ten minutes and each time you came back to the app, which kept the app busy
  while you were clicking. It now checks a library at most once an hour, or sooner when the
  server reports a change. A watched state from another device can take up to an hour to show
  in the offline library.

### Fixed

- **Library sync now finishes when a server is slow.** One title that timed out used to stop the
  whole sync, and the next attempt started from the beginning again. Such a title is now skipped
  and tried again later, and the settings show that the sync was incomplete.
- **Top Shelf pictures no longer download over and over.** During playback the Top Shelf tried to
  fetch all its pictures again every half minute. A failed picture now waits five minutes before
  the next try.
- **iCloud sync can be switched on on Apple TV.** The switch asked you to sign in to iCloud even
  when the Apple TV was signed in, so settings never synced there.
- **The companion remote shows the Apple TV's own name.** It used to say "Unknown device".
- **Sound comes back within about a second after switching to AirPods on Apple TV.** Moving
  playback from the television to AirPods, or back, used to leave several seconds of silence
  (6.3 seconds in one measured switch) while the picture kept running. Pleya now restarts the
  sound at the picture's position, at the cost of a brief stutter in the image. On an Apple TV 4K
  the sound returned within 0.65 to 2.4 seconds in both directions, with and without Dolby
  passthrough. iPhone and iPad run the same change but have not been tested.
- **AirPods with Spatial Audio get the full surround track.** AirPods report two channels even
  with Spatial Audio on, and Pleya used to mix 5.1 down to stereo for them, leaving the system
  nothing to place around you. Pleya now hands over all six channels, and a server that has to
  convert the audio no longer limits it to stereo for those AirPods. Measured on Apple TV; on
  iPhone and iPad Pleya now uses the same audio path, so AirPods there should get all six
  channels too, but that has not been tested on an iPhone or iPad yet.
- **On iPhone and iPad, a video in Pleya now pauses music from other apps.** Pleya used to play
  alongside other audio; it now takes over the sound the way it already did on Apple TV.

### Notes

- Internal iOS/tvOS TestFlight build. Not yet checked on a device: holding an arrow across the
  top bar, iCloud sync between Apple TV and iPhone, the companion remote's device name, and the
  audio changes on iPhone and iPad.

## 2.8.1 · build 431 · 2 November 2026 · iPhone, iPad and Apple TV

<!-- commit: b74c630da4f0d1e6d6dc2b0cedb65b7d4b48dfab -->

### New

- **A Cinema-style Libraries screen on Apple TV.** My Pleya presents libraries by server, with the existing refresh, ordering and library actions together.

### Fixed

- **The selected film stays in place as more results arrive on Apple TV.** Late catalog updates preserve the selected card's position and focus ring.
- **Poster changes refresh more reliably.** Catalog and local-library caches recheck visible artwork and renew invalidated image references.
- **More careful matching between copies on different servers.** Source lookups and caches preserve verified identity and distinguish incomplete results. Older Pleya Servers continue to use their supported legacy capabilities.

### Notes

- This is an internal iOS/tvOS TestFlight build. Pleya Server administration updates are deployed separately.

## 2.8.1 · build 430 · 1 November 2026 · iPhone and iPad

<!-- commit: c0f5b06d -->

### New

- **A new Home hero on iPad.** In landscape it fills the screen like on Apple TV, in portrait it is a card like on iPhone.
- **Collections and playlists on Pleya Server.** Add titles to your own lists and play them from there.

### Improved

- **Synced positions are not viewings.** A position or watched mark copied to another Pleya Server no longer counts as a play or appears in watch history. Titles still show as watched.

### Fixed

- **Offline viewing on Pleya Server.** A film you finished offline now lands on the server, also when the title already had a position. A newer position from another device is kept.

### Notes

- Watch history shows the last real viewing. Marking a title unwatched no longer moves it there.

### Worth checking

- Rotate an iPad on Home, then open a title from the hero.
- Finish a film offline, go back online, and check the state on the server.
- Watch a title on one server and confirm the other server shows the position, with no new entry in watch history.
- Switch profiles while a device reconnects: nothing should appear under the other profile.

## 2.8.1 · build 429 · 1 November 2026 · Apple TV

<!-- commit: 699026e1 -->

### New

- **Collections and playlists on Pleya Server.** Add titles to your own lists and play them from there.

### Improved

- **Synced positions are not viewings.** A position or watched mark copied to another Pleya Server no longer counts as a play or appears in watch history. Titles still show as watched.

### Fixed

- **Offline viewing on Pleya Server.** A film you finished offline now lands on the server, also when the title already had a position. A newer position from another device is kept.

### Notes

- Watch history shows the last real viewing. Marking a title unwatched no longer moves it there.

### Worth checking

- Watch a title on one server and confirm the other server shows the position, with no new entry in watch history.
- Switch sources on a title and check that the position follows.
- Add a title to a playlist on Pleya Server and play the list.

## 2.8.1 · build 428 · 31 October 2026 · iPhone and iPad

<!-- commit: c78aca1d -->

### New

- **One page per title.** A film or series on two servers keeps the same artwork and description, whichever server plays it. The technical details and tracks follow the server you chose.
- **Your place travels with you.** A title continues at your last position on the other server, and progress and watched marks now go to every server with that title.
- **A missing episode just plays.** If your chosen server lacks an episode, it plays from a server that has it.

### Notes

- Progress and watched marks are written to your real servers.

### Worth checking

- Watch a title on one server, stop, and open it from the other: it continues at your position.
- Stop halfway on one server and check the position on the other.
- Let a series run on to the next episode, also where one server lacks it.

## 2.8.1 · build 427 · 31 October 2026 · Apple TV

<!-- commit: fcd80e3f -->

### New

- **One page per title.** A film or series on two servers keeps the same artwork and description, whichever server plays it. The technical details and tracks follow the server you chose.
- **Your place travels with you.** A title continues at your last position on the other server, and progress and watched marks now go to every server with that title.
- **A missing episode just plays.** If your chosen server lacks an episode, it plays from a server that has it.

### Fixed

- **Scrolling on Apple TV.** A library scan no longer holds back the remote, and uses far less memory during playback.

### Notes

- Progress and watched marks are written to your real servers.

### Worth checking

- Watch a title on one server, stop, and open it from the other: it continues at your position.
- Stop halfway on one server and check the position on the other.
- Let a series run on to the next episode, also where one server lacks it.
- Scroll the Home rows, and step Volume boost during a film.

## 2.8.1 · build 423 · 30 October 2026 · Apple TV

<!-- commit: 43aa2871 -->

### Fixed

- **The selection stays where you put it.** In All Films, All Series, the watchlist, the Home and
  landing rows and the Home customize panel, pressing left or right no longer jumps to a card you
  left earlier, also after sorting or filtering.
- **Right on the last card stays put.** It no longer jumps a row up from a short last row.

### Notes

- This test build also carries the Plex and Pleya Server card from build 421.

### Worth checking

- Move right, then up or down a few rows, then left: the selection stays in the new row.
- Do the same after changing the sort or a filter, and after coming back from a title.
- In the Home customize panel, moving a row changes the row you selected.

## 2.8.1 · build 422 · 30 October 2026 · iPhone and iPad

<!-- commit: 70a1507b -->

### New

- **A title on both Plex and Pleya Server shows up once.** When both servers carry the same TMDB
  number, Series, Films, Search, Home and Continue Watching show one card with both sources.
  You still pick which server plays it. A title without a proven match stays as two cards.

### Fixed

- **Choosing a source works on iPhone.** A card with two sources opens the source choice, and the
  source row on the detail page responds to a tap.

### Notes

- This is a test build for the two-server check. It needs a Pleya Server updated on 30 October.

### Worth checking

- Severance shows one card with Plex and Pleya Server as sources, and both play, with the right
  seasons and episodes per source.
- Tapping the source row on a detail page changes the source.
- Search, Home and Continue Watching show the title once.

## 2.8.1 · build 421 · 30 October 2026 · Apple TV

<!-- commit: 257e11a8 -->

### New

- **A title on both Plex and Pleya Server shows up once.** When both servers carry the same TMDB
  number, Series, Films, Search, Home and Continue Watching show one card with both sources.
  You still pick which server plays it. A title without a proven match stays as two cards.

### Notes

- This is a test build for the two-server check. It needs a Pleya Server updated on 30 October.

### Worth checking

- Severance shows one card with Plex and Pleya Server as sources, and both play, with the right
  seasons and episodes per source.
- With the Pleya Server switched off the card still opens on Plex, and the choice comes back when
  the server does.
- Search, Home and Continue Watching show the title once.
- These Woods are Haunted and Star Wars: The Force Awakens stay as two cards.

## 2.8.1 · build 420 · 29 October 2026 · Apple TV

<!-- commit:8558d26c -->

### Fixed

- **Plex Home account switching accepts text review-language preferences.** A correct PIN no
  longer leads to a failed-switch message because Pleya expected this preference to be a list.
- **Profile-switch error notices leave the screen.** They disappear after eight seconds, or
  immediately after a successful profile switch. Other error notices remain unchanged.

### Notes

- The main account and second Home profile were switched in both directions on the bedroom
  Apple TV with candidate build 420. The unexpected QR re-login remains a separate, unconfirmed issue.

## 2.8.1 · build 419 · 29 October 2026 · Apple TV

<!-- commit: 7bdcccaa -->

### Fixed

- **Holding Select enters only one PIN digit.** Repeated key events no longer add extra
  digits in the profile PIN keypad. Cancelling PIN entry no longer creates a switch-failure
  notice; genuine failures still report an error.
- **Home customization keeps the current preview and focus.** Adding or editing a row waits
  for the preview of its current definition. A late or failed response cannot enable saving.
  Action columns line up, nested panels preserve their parent, and a newly added row receives
  focus after loading.

### Notes

- The unexpected QR re-login and Plex Home main-account switch failure reported on the
  bedroom Apple TV have not been confirmed resolved. Physical remote and backend validation
  remain open. Existing error notices are not automatically cleared by a successful switch.

## 2.8.1 · build 417 · 28 October 2026 · Apple TV

<!-- commit: 0e4ee15f -->

### Improved

- **One glass selector in the Apple TV top bar.** The capsule follows remote focus without
  a second active-tab background or a separate focus outline. Moving across tabs keeps the
  current page open; Select opens the focused tab. Returning from the page starts on its
  active tab. Reduce Motion and Reduce Transparency have quiet, clear alternatives.

### Fixed

- **Pleya Server episodes without an episode number appear at the end** instead of being
  shown as S1E0. Browsing also recovers when a saved server cursor has expired.

### Worth checking

- With the Siri Remote, move quickly left and right across the top bar, enter content and
  return. Check Home and Series, the profile button, and the accessibility alternatives on
  your Apple TV. Physical touch-surface and overscan acceptance remain open.

## 2.8.1 · build 416 · 27 October 2026 · Apple TV

### New

- **My Pleya on Apple TV is your own space.** Big P on the left, your watchlist once on the right
  with See all, and one row of quick links underneath: Watch together, Collections, Playlists,
  Requests, Libraries and Activity, each only when it applies to you.

- **Settings has its own place in the Apple TV top bar,** right after My Pleya. Servers, Logs and
  About now live under Settings; Connections, Servers opens the same server page as before.

- **The avatar on Apple TV opens a small account menu** with Switch profile and Sign out.

### Improved

- **Settings on Apple TV uses the whole screen.** The top bar slides away while you are in the
  page and comes back when you press Up on the top row, also on About, Logs and Servers. All
  eight categories fit on screen without smaller text.

- **Walking the Apple TV top bar no longer swaps the page.** The page changes when you press
  Select. Down goes into the page on screen, and Menu first brings the ring back to that page.

- **A server that needs a new sign-in is named in Settings on Apple TV,** in the Servers row
  under Connections, and the Connections category carries the same amber dot as the top bar.

### Worth checking

- On a real Apple TV: press Up on the top row of Settings. The top bar slides back over the
  page and the avatar sits on the page title. Is that acceptable?
- On a 77-inch set: the Settings category rail now has 12 pt between categories. Does it still
  read as a list rather than one stack?
- With the Siri Remote: walk the top bar and check that the page only changes on Select, and
  that Menu with the ring on another pill brings it back to the page you are on.

<!-- commit: 229c728e040217036056991b721d3cf0455f8e89 -->

## 2.8.1 · build 415 · 26 October 2026 · iPhone and iPad

<!-- commit: 466c2e8acee79499993fd1d3a322e4503077b1ba -->

### New

- **Big P can share personal memories through your own Pleya Server account.** Open Settings,
  Big P, Memory, then Sync via Pleya Server. Choose your account and confirm which local memories
  to share. Changes and deletions travel between connected devices; offline changes are retained.
  Conflicting edits ask for your choice. Restored server memories need confirmation before use.

### Improved

- **The iPhone scroll crown stays halfway down the right edge.** Swipe up or down over
  the wheel to turn it and scroll. Lift your finger and turn again to continue from the
  current position. The letter beside the wheel has been removed.

### Fixed

- **Downloads on iPhone has a back button to My Pleya.** The Downloads tab root now returns to
  the screen that opened it, like the other My Pleya pages.

### Notes

- This upload updates iPhone and iPad. The fixed crown is an iPhone change. Check its
  scrolling speed and haptic feedback on a real iPhone; simulator checks are complete,
  physical-device acceptance remains open.

- Memory sync requires an updated Pleya Server advertising `assistant_memory`. This build includes
  the client; it does not upgrade an existing server installation. Until the server is updated,
  memory stays local. Household memories, children's profiles and conversations are excluded from
  this sync. Turning memory use off stays a local choice.
- Worth checking on iPhone: add and remove a memory, reconnect after being offline, return
  from Downloads to My Pleya, and try longer memories and increased text size. Once a separate
  Apple TV build includes this sync client, also test the same account across iPhone and Apple TV
  and check Siri Remote navigation. Physical-device acceptance is still open.
- The device-information and sharing libraries were updated on main before this build. Check
  sharing a file and opening the system share sheet on an iPhone.

## 2.8.1 · build 414 · 26 October 2026 · Apple TV

<!-- commit: 539ec1d8 -->

### Improved

- **Pleya connects playback controls to the iPhone's built-in Apple TV Remote.**
  Play and pause keep their separate meaning. Forward and backward jumps use the requested
  interval, stay within the video and are disabled when seeking is unavailable.
- **Subtitle selection shares the television player's tracks and settings.** Available tracks,
  the selected track and hidden subtitles are reported through Apple's public language-option
  APIs. Remote handlers are cleaned up when playback ends and registered once on replay.

### Notes

- Apple decides which controls appear on the iPhone. Their visibility and operation on a real
  paired iPhone and Apple TV have not yet been verified. Please check play/pause, both jump
  buttons, subtitles on/off and changing tracks from both devices, including a video without
  subtitles and a stream that cannot seek. Physical Siri Remote compatibility remains open.

## 2.8.1 · build 413 · 26 October 2026 · iPhone, iPad and Apple TV

<!-- commit: 68cc2c5fd8dd2a5323448aa9d4cff2ccf8e7841c -->

### New

- **Big P can share personal memories through your own Pleya Server account.** Open Settings,
  Big P, Memory, then Sync via Pleya Server. Choose your account and confirm which local memories
  to share. Changes and deletions travel between connected devices; offline changes are retained.
  Conflicting edits ask for your choice. Restored server memories need confirmation before use.

### Fixed

- **Downloads on iPhone has a back button to My Pleya.** The Downloads tab root now returns to
  the screen that opened it, like the other My Pleya pages.

### Notes

- Memory sync requires an updated Pleya Server advertising `assistant_memory`. This build includes
  the client; it does not upgrade an existing server installation. Until the server is updated,
  memory stays local. Household memories, children's profiles and conversations are excluded from
  this sync. Turning memory use off stays a local choice.
- Worth checking on real devices: connect the same account on an iPhone and Apple TV, add and
  remove a memory, reconnect after being offline, and return from Downloads to My Pleya. Check
  Siri Remote navigation, longer memories and increased text size. Physical-device acceptance is
  still open.
- The device-information and sharing libraries were updated on main before this build. Check
  sharing a file and opening the system share sheet on an iPhone.

## 2.8.1 · build 412 · 26 October 2026 · iPhone and iPad

<!-- commit: 9cd63fa61862df5f8dfa968e02e26480bbcda13c -->

### Improved

- **The Settings header on iPhone now runs up behind the status bar.** The warm background and
  the artwork reach the top edge, behind the clock and the Dynamic Island, instead of starting
  below a plain strip in the page colour. The title, the back chevron and the Pleya mark in the
  artwork stay below the status bar.
- **The bar that appears when you scroll Settings can be see-through.** With Liquid Glass on it
  is a translucent glass bar; with Liquid Glass off, which is the default, it stays solid as
  before.

### Notes

- Worth checking on an iPhone: the top of Settings at rest and after scrolling, in light, dark
  and OLED, on a phone with a Dynamic Island and on one without a notch. The clock and battery
  should stay readable over the artwork. This was checked in the iPhone simulator and in unit
  tests, not on a device.
- Worth checking: picking a file or a folder. The file picker library was upgraded to a new
  major version in this build, so check importing or saving a backup and choosing a local
  folder.
- Other screens with a plain bar, such as the detail page bar and the remaining Settings pages,
  keep their solid bar for now.

## 2.8.1 · build 411 · 26 October 2026 · Apple TV

<!-- commit: 25bff4834e32fff9efd6b4b2e2bc816bdd103369 -->

### Improved

- **The Apple TV settings rail has new categories.** Appearance, Video Playback, Language &
  subtitles, Libraries, Home Layout, Integrations, Big P and Advanced are listed on the left, and
  the whole settings page of the selected category opens right next to the rail.
- **The Live preview sits beside more categories.** Besides Appearance it now also appears next
  to Language & subtitles and Libraries, and View preview opens your libraries.
- **App language moved to Language & subtitles.** It is the first row of that category.
- **Settings in light mode use a warm off-white.** This applies to Settings and its subpages
  only; the rest of the app keeps its light look.
- **My Pleya on Apple TV has two columns.** The left column has your watchlist rail, My content,
  and Libraries and sources; the right column has Big P and Manage (Settings, Logs, About Pleya,
  Sign out). Switching profiles and the server status are at the top. A watchlist poster keeps
  room for two lines of title, so a focused title of up to two lines is shown in full.

### Fixed

- **Posters load again after switching profiles on a Pleya Server.** Closing the old connection
  removed the new connection's artwork access, so posters and backdrops stopped loading. iPhone
  got this fix in build 409.

### Notes

- This is the Apple TV build of the same release as iPhone build 410; Apple TV skipped number
  410. The previous Apple TV build was 408.
- No setting was removed. Trackers, Seerr, Tautulli, the Pleya Share host and About Pleya are now
  one level deeper than before.
- Worth checking on a real Apple TV: the settings rail with the remote, Select on on/off rows,
  the Live preview, light mode in Settings and the My Pleya columns. This build was tested in the
  Apple TV simulator and in unit tests, not on a device.
- Watchlist titles longer than two lines are still cut off.

## 2.8.1 · build 410 · 26 October 2026 · iPhone and iPad

<!-- commit: c201f8c95ebcbdf2fcef4f7169c404a773c51026 -->

### Improved

- **Settings on iPhone are sorted into three groups.** Under the header, the main page now has
  For you, Connections and profiles, and System. Rows are compact with a line icon; the
  explanation that used to sit under a row is read out by VoiceOver as a hint. Library & Home,
  Integrations, Advanced and Backup each have their own page.
- **Appearance on iPhone shows a Live preview.** A poster from your own library with a line
  naming the current theme and library view, so you see what you picked.
- **App language moved to Language & subtitles.** It is the first row there.
- **Settings in light mode use a warm off-white.** This applies to Settings and its subpages
  only; the rest of the app keeps its light look.
- **My Pleya on iPhone is redesigned.** Your profile and server status sit at the top, your
  watchlist is a poster rail with See all, and Your content holds Libraries, Downloads and
  Requests. A Big P card follows, then the remaining rows down to Sign out. With VoiceOver you
  can open every row, the Big P card and the watchlist posters.

### Notes

- No setting was removed; only the layout and grouping of Settings and My Pleya changed.
- Worth checking on a real iPhone: the Settings groups, the Live preview, light mode in Settings,
  My Pleya, and VoiceOver on My Pleya. This build was tested in the iPhone simulator and in unit
  tests, not on a device and not with VoiceOver on a device. iPad was not tested separately.
- The same release for Apple TV is build 411.

## 2.8.1 · build 409 · 25 October 2026 · iPhone and iPad

<!-- commit: e8fbf912b8b64e5f56603f1dfca009adf60535a9 -->

### Improved

- **The glass tab bar on iPhone has a sliding selection lens.** With Liquid Glass enabled in Appearance, the lens moves to the tab you tap. You can also drag it across the bar and release to switch tabs. Cancelling the gesture keeps the current tab. Reduce Motion removes the transition animation.

### Fixed

- **Downloads can still be verified after restarting Pleya.** When a download finishes after an app restart, Pleya asks Pleya Server for its checksum again and verifies the file when the server supplies one.
- **Reconnecting to Pleya Server keeps artwork available.** Closing the replaced connection no longer clears the new connection's artwork token.

### Notes

- The lens is for iPhone; iPad keeps its existing tab bar. Liquid Glass remains optional and off by default.
- Worth checking on a real iPhone: dragging between tabs, cancelling with a system gesture, Reduce Motion, and the glass over colourful posters. Unit tests and the iOS simulator passed; touch feel and visual correspondence to the reference video have not been checked on hardware.

## 2.8.1 · build 408 · 25 October 2026 · iPhone, iPad and Apple TV

<!-- commit: 58756b116c5beb18e98ede60fc2463cc29f4d384 -->

### Improved

- **Settings on iPhone open with a large header.** It shows artwork from a title in your own library that Pleya already loaded for Discover, or a warm gradient with the Pleya mark when there is none yet. The header and the search field below it scroll away with the page; the bar with the title stays at the top.
- **Settings rows show their current value next to the title.** On iPhone and iPad the value now sits on the right of the row title instead of under it. When it is too long for that line, it moves to the line below together with the description. The cards are rounder, and with the OLED theme they stand out from the black background.
- **Settings on Apple TV are laid out as categories, rows and a preview.** The sections are listed on the left as categories, and the rows of the selected one fill the middle, each with its value on the right. App & playback adds a preview on the right: three posters from your library and a line with the current theme and density. The Appearance page uses the same layout.
- **Select switches an on/off setting on Apple TV from anywhere on its row.** Only the row you are on has a focus ring; the selected category is marked with a bar instead. Coming back to Settings reopens the category of the row you were last on.

### Fixed

- **"System" in the theme choice on iPhone no longer breaks over two lines.**

### Notes

- Worth checking on real hardware: the header artwork on an iPhone with a real library, focus and Select on settings rows on Apple TV, and the light, dark and OLED looks on both. This build was tested in the iPhone and Apple TV simulators and in unit tests, not on a device. iPad gets the new rows but not the header, and was not tested separately.
- No setting was added or removed; only the layout of the settings pages changed.

## 2.8.1 · build 407 · 24 October 2026 · iPhone

<!-- commit: ae5d4a5fd301263ad2dbd56b273e351aab6fbcaa -->

### Improved

- **More posters fit on the screen in Films and Series on iPhone.** The title count now sits next to the title instead of on its own line, and the filter summary only takes a line while a filter is active. The first row of posters starts higher.
- **The header stays readable when it comes back mid-list.** Scrolling up halfway through Films or Series brings the header back on a nearly solid background, so the posters behind it no longer show through the buttons.
- **Hold a poster for a quick menu.** In Films and Series, and on a result row in search, holding opens a small menu next to it: Play, Mark as watched or unwatched, plus Watchlist and Rate when they are available (not offline). Marking as watched applies to every server the title is on; servers that are offline catch up later.
- **Watchlist, Downloads, Libraries and Requests use the same compact title row** on iPhone. A long title always wins over the count: if both do not fit, the count is left out.

### Notes

- Worth checking on a real iPhone: scroll Films down and back up mid-list, then hold a poster. This has been tested in the iPhone simulator (dark and light mode) and in unit tests, not on a device. iPad was not tested separately.
- Apple TV has a similar menu on its posters; it did not change in this build.

## 2.8.1 · build 406 · 24 October 2026 · iPhone, iPad and Apple TV

<!-- commit: b74743eb29f4e258f42383af92722a02401ecc16 -->

### Improved

- **Films and Series on Apple TV are one long list.** The library keeps loading in the background, so you no longer wait at the bottom of each page. If a title gets extra details while the list fills up, the focus stays on it instead of jumping to its neighbour.
- **Long libraries load much faster.** Each round of loading used to redo the work for every title already on screen, so it slowed down with every page. In a test with 20,000 titles per library, loading went from nearly two minutes to about sixteen seconds.

### Fixed

- **Big P is readable in light mode on iPhone.** The greeting and the question field were dark text on a dark background.
- **A short Plex outage no longer leaves titles unmatched for the rest of the session.** A failed lookup is tried again instead of being remembered as "no details".

### Notes

- Worth checking on Apple TV with a large library on both Plex and Jellyfin: scroll Films to the bottom and see that it keeps loading without pauses and without slowing down. This has been tested in the simulator and in unit tests, not on a real Apple TV.
- Worth checking on iPhone in light mode: open Big P and read the greeting and the question field.

## 2.8.1 · build 405 · 24 October 2026 · iPhone, iPad, Apple TV and Mac

<!-- commit: 3f994e401d2a89d4805031d28a5ff613bb0b41f8 -->

### New

- **Keep your library ready to browse offline.** In Settings, turn on Library prefetch to save metadata and posters for all accessible libraries of your current profile. Wi-Fi-only fetching is on by default and can be changed. Videos are not downloaded by this setting.

### Improved

- **The library crown handles small movements in one continuous scroll.** It keeps the same direct top-to-bottom range, rotating appearance and fade. Poster prefetch now prepares the same image size used by the grid.

### Fixed

- **Apple TV can use the local library cache.** The storage check uses the API supported by tvOS.

- **Confirmed server removals clean up saved metadata and unused posters.** An offline server or incomplete scan preserves your previous library. Other profiles and video downloads stay separate.
- **Clearing the saved library asks what happens next.** Choose to leave prefetch off or refill the library. Turning prefetch off by itself keeps saved content available.

### Notes

- Let Library prefetch finish, restart Pleya with your server unavailable, then browse Films or Series, search and open a title. A title needs a reachable server or an actual video download to play.
- Try very slow crown movements on your iPhone. Scrolling and tactile feedback still need acceptance on a physical iPhone.

## 2.8.1 · build 404 · 24 October 2026 · iPhone, iPad and Mac

<!-- commit: 86502933582861dba6197f54f6298dd394c5eccc -->

### New

- **Keep your library ready to browse offline.** In Settings, turn on Library prefetch to save metadata and posters for all accessible libraries of your current profile. Wi-Fi-only fetching is on by default and can be changed. Videos are not downloaded by this setting.

### Improved

- **The library crown handles small movements in one continuous scroll.** It keeps the same direct top-to-bottom range, rotating appearance and fade. Poster prefetch now prepares the same image size used by the grid.

### Fixed

- **Confirmed server removals clean up saved metadata and unused posters.** An offline server or incomplete scan preserves your previous library. Other profiles and video downloads stay separate.
- **Clearing the saved library asks what happens next.** Choose to leave prefetch off or refill the library. Turning prefetch off by itself keeps saved content available.

### Notes

- Let Library prefetch finish, restart Pleya with your server unavailable, then browse Films or Series, search and open a title. A title needs a reachable server or an actual video download to play.
- Try very slow crown movements on your iPhone. Scrolling and tactile feedback still need acceptance on a physical iPhone.

## 2.8.1 · build 403 · 23 October 2026 · iPhone and iPad

<!-- commit: 0966a5ff -->

### Improved

- **The same rotating scroll crown now covers the whole library in one stroke.**
  Drag it to the bottom for the end, or to the top for the beginning. Its movement
  follows your position directly, without speeding up during a longer stroke.
- **The crown returns to the correct library position when you let go.**
  The metal gear, turning effect, fade and tactile ticks are preserved.
- **One phone scroll crown for library browsing.** The letter indicator uses the
  same crown as other long screens. Refine the exact title by scrolling the list.

### Notes

- **Please check:** drag the crown from the library start to its end and back in
  one stroke, then adjust your position in the list itself. This is an internal
  test build; the new behavior still needs acceptance on a physical iPhone.

## 2.8.1 · build 402 · 22 October 2026 · Apple TV

<!-- commit: bc24ba3f080bf960d8fff47664b01e50bca5bd19 -->

### Improved

- **Apple TV libraries use the screen width.** Movie and series catalogs show large posters, a fully visible focused row and a glimpse of the next row. The density setting, filters and source selection are preserved.
- **Posters have more space before their titles.** The focus ring and title have room between them, with a stable layout as you move between cards.

### Notes

- **Please check the library on your Apple TV.** Browse up and down, check the first and last columns, and return through the filter panel to the top menu. Automated and simulator checks passed; physical Siri Remote touch and viewing-distance acceptance remain open.

## 2.8.1 · build 401 · 22 October 2026 · iPhone and iPad

<!-- commit: 98c62116b5b57abebbfc85eb0829bd3d76707cca -->

### Improved

- **The iPhone scroll knob is taller.** More of its turning animation stays visible around your finger. The letter bubble remains centered beside it.

### Fixed

- **The scroll knob reaches the top and bottom in one drag.** You can grab it partway down the screen and still reach either end without taking another grip. This also applies to alphabet scrubbing in movie and series libraries.

### Notes

- **Please check the knob on your iPhone.** The standard knob reached both ends in the simulator; alphabet scrubbing passed automated tests. Finger coverage and vibration still need a check on an iPhone.

## 2.8.1 · build 400 · 22 October 2026 · iPhone and iPad

<!-- commit: b282f814a9ee2f800e8b31768de7721ebf284918 -->

### New

- **A scroll knob on the right edge of long screens.** Drag along the right edge and a ribbed
  knob turns under your finger while you scroll. You feel it tick through the phone's vibration
  motor, with a firmer tick when the letter changes. It shows on home, search, the watchlist,
  requests, settings and film and series pages, and only on content longer than two screens.
- **Alphabet scrubbing in All movies and All series.** The knob shows the letter you are on in a
  bubble next to your finger. It now also works for Jellyfin and Pleya Server libraries with at
  least 80 titles, sorted by title. Local folders have no title sort yet, so no knob there.

### Changed

- **The film and series page now looks like Plex.** The poster runs to the top of the screen, the
  page is dark in every appearance, the main button is solid white, and the actions are loose round
  buttons with the label below.

### Notes

- **Worth checking:** drag the right edge on a long list and feel the ticks. Then open a film in
  the light appearance and check that the source name stays readable.
- **Known limit:** a library with a title that starts with an accented or non-Latin letter shows
  no alphabet knob.

## 2.8.1 · build 399 · 22 October 2026 · iPhone and iPad

<!-- commit: 6ba988105a9bb3c106b07fc02a7fe1df5d9f9ae4 -->

### Fixed

- **The Resume and Play button and the replay circle are now glass in the light appearance.**
  The white behind them is see-through, like the rest of the action row, so the poster shows
  through. The tint of the glass plates is lighter as well. Dark and OLED look the same as before.

### Notes

- **Worth checking:** open a film or series in the light appearance, on a dark and on a light
  poster. Check that the text on the glass stays readable on the dark poster.

## 2.8.1 · build 398 · 21 October 2026 · Apple TV

<!-- commit: ce3e8460da01d5e9301c836ff7e2131df8124061 -->

### Fixed

- **All movies and All series fit two whole rows with room around them.** The cards are a bit
  smaller so posters, titles and years are not cut off at the top or the bottom. The Library
  density setting now changes the card size here.
- **Watchlist, collections, playlists and the person page use the same room.** The cards stay
  large enough that titles keep on one line, so you see one whole row and part of the next.

### Notes

- **Worth checking:** All series: press up and down and check that two whole rows stay on the
  screen with room above and below. Then change Library density in the settings.

## 2.8.1 · build 397 · 21 October 2026 · iPhone and iPad

<!-- commit: ce3e8460da01d5e9301c836ff7e2131df8124061 -->

### Fixed

- **The white areas on the movie page are glass.** The action buttons and their labels, the
  rating bar, the details line and the title now show the poster through a soft blur instead
  of a solid white block. This applies in the light appearance.

### Notes

- **Worth checking:** open a movie in the light appearance and look at the action buttons and
  the rating bar over a light and a dark poster: the text should stay easy to read.

## 2.8.1 · build 396 · 21 October 2026 · Apple TV

<!-- commit: 8cc6997d0edd63e4a7df77c9cdc1f4ef3b9e6306 -->

### New

- **All movies and All series show two whole rows.** The empty band at the top is gone. Each
  press up or down moves exactly one row, so posters, titles and years are never cut off.

### Fixed

- **Pleya Fly connects to the iPhone.** Two messages that arrived together could break the
  connection, so the phone was found but the transfer failed.
- **Search no longer asks the requests server twice.** Moving down from the keyboard to the
  results could repeat the request for the same text.

### Notes

- **Worth checking:** All series: press down and up through the list and check that two whole
  rows stay on screen. Then try Pleya Fly to an iPhone with Pleya open (build 395).

## 2.8.1 · build 395 · 21 October 2026 · iPhone and iPad

<!-- commit: 8cc6997d0edd63e4a7df77c9cdc1f4ef3b9e6306 -->

### Fixed

- **Pleya Fly from the Apple TV connects to your iPhone.** Two messages that arrived together
  could break the connection, and the phone then stopped listening. Now it keeps listening
  and the transfer goes through.
- **Search no longer repeats a request for the same text.** Typing and then pressing search
  could ask the requests server twice.

### Notes

- **Worth checking:** start Pleya Fly from the Apple TV (build 396) with Pleya open on this
  phone: the film should start at the same place.

## 2.8.1 · build 394 · 21 October 2026 · Apple TV

<!-- commit: 2d32234a35f9a4cc990cb2f09811b96ae6bdb23a -->

### Fixed

- **The top row in All movies and All series fits on the screen.** When you move up the list the
  first row used to sit right at the edge and could be cut off. The grid now keeps a margin
  at the top, the same size as at the bottom.
- **Pleya Fly picks the phone you chose.** When a phone dropped out of the list while you were
  choosing, the selection could jump to another phone. Each phone now keeps its own place.
- **Closing the panel during a Pleya Fly no longer breaks it.** Open the panel again and the
  running transfer shows as busy instead of starting a second one that cancels the first.

### Notes

- **Worth checking:** Pleya Fly to an iPhone or iPad with Pleya open, build 393 or newer.
  Move up in All movies and check that the whole first row is visible, with the header back.

## 2.8.1 · build 393 · 21 October 2026 · iPhone and iPad

<!-- commit: 2d32234a35f9a4cc990cb2f09811b96ae6bdb23a -->

### Fixed

- **The iPhone now answers the Apple TV's search for Pleya Fly.** Pleya replies to the search
  of the Apple TV directly, so the phone should show up in the picker while Pleya is open.
  Whether this works on your network still has to be confirmed on the devices.
- **The Movies and Series overview fits around the notch in landscape.** The back button,
  the filters and the posters no longer end up under the cutout, also while the placeholders
  load.
- **Pleya Fly keeps working after a pause.** Switching away from Pleya and back quickly could
  leave the phone deaf to the Apple TV until the next pause and resume.

### Notes

- **Worth checking:** open the Pleya Fly picker on the Apple TV (build 394) with Pleya open
  on this phone: it should list the phone. Turn the phone to landscape in Movies.

## 2.8.1 · build 392 · 21 October 2026 · iPhone and Apple TV

<!-- commit: 2ad359c8618a549e37edf2464db8a06cf24b7845 -->

### New

- **Pause on the Siri Remote opens the controls.** Pressing Play/Pause on the Apple TV remote
  pauses and shows the bar with Play selected. While paused the bar stays up instead of
  disappearing after five seconds. Menu hides it.

### Improved

- **Left and right in the bottom row skip buttons that do nothing.** In a film without chapters
  or a next episode the selection no longer stops on a button that cannot be pressed.
- **Skip intro, Skip credits and Play Next only take over from the plain video.** They no longer
  grab the selection from the info panel, a menu, the controls or a scrub preview. A Skip button
  you are on stays while it still applies, instead of vanishing after seven seconds. Play Next
  waits until the info panel is closed, and keeps the selection once it is.

### Fixed

- **Pleya Fly from the Apple TV did not find the iPhone in build 391.** The Apple TV listened
  and the phone was open, but the phone's own signal never arrived. The phone now answers the
  Apple TV's signal directly. This is not confirmed on devices yet.
- **The top row of All movies and All series stays on screen when you move up.** It sat too
  close to the top edge.

### Notes

- **Worth checking:** Pleya Fly from the Apple TV with Pleya open on the iPhone, on the same
  Wi-Fi. Pause with the Play/Pause button of the real Siri Remote (the simulator cannot show
  this): the bar should appear with Play selected and stay. In an episode with a Skip intro
  button, move to the button and leave it for ten seconds.

## 2.8.1 · build 391 · 21 October 2026 · Apple TV

<!-- commit: 07e72f4eb302fadcecbebb56a0f5b52b4b5a486d -->

### New

- **Pleya Fly from the Apple TV to your iPhone or iPad.** Open the Video tab in the player panel,
  choose Pleya Fly and pick the phone. Pleya has to be open on the phone, on the same Wi-Fi.
- **The header and the top menu slide away as you move down a list.** In All movies and All
  series they come back when you move up again.

### Fixed

- **The blurred cover art behind lists is gone.** Series, movies and the other overviews now
  show a plain background.
- **Menu closes the info panel again when Skip intro appears.** The Skip intro button could take
  the focus while the panel was open, so Menu had nothing to close.

### Notes

- **Worth checking:** Pleya Fly to a phone with Pleya open, including a profile with a PIN.
  Scroll down in All movies and watch the header and the top menu leave and return.

## 2.8.1 · build 390 · 21 October 2026 · iPhone and iPad

<!-- commit: 07e72f4eb302fadcecbebb56a0f5b52b4b5a486d -->

### New

- **Pleya listens for Pleya Fly from the Apple TV.** While Pleya is open on your iPhone or iPad,
  the Apple TV can send what it is playing to it, and it starts at the same place. No question
  is asked on the phone. A profile with a PIN asks for the PIN on the phone. This can be turned
  off in the playback settings.
- **The header of Movies and Series slides away as you scroll down** and comes back when you
  scroll up. The posters now run under the status bar and the home indicator.

### Fixed

- **The blurred cover art behind lists is gone.** Overviews show a plain background.
- **No red error after the Pleya Fly picker.** Opening a sheet after choosing a device could
  show a red error screen.

### Notes

- **Worth checking:** Pleya Fly from the Apple TV (build 391) with Pleya open on this device.
  Scroll the Movies catalog down and up and watch the header.

## 2.8.1 · build 389 · 20 October 2026 · Apple TV

<!-- commit: b585b81721c205ea790f11250a5a498b3f6049ae -->

### New

- **Pleya Server converts what the Apple TV cannot play.** The Apple TV tells the server what
  it can play, and a file it cannot play is converted on the server while you watch. The
  server ends the conversion when you stop. This needs an up-to-date Pleya Server.

### Fixed

- **The iPhone now hears that the Apple TV has started.** With Apple TV build 387 and iPhone
  build 386 the Apple TV started playing after a handoff, but never told the iPhone, which then reported that the
  Apple TV did not start. The Apple TV now confirms once the film is actually running, and the
  iPhone closes its own player at that moment.

### Notes

- **Worth checking:** a handoff from the iPhone in build 388: the Apple TV takes over, the
  iPhone shows no failure and closes its player, with as little silence as possible in
  between. Also a film on a Pleya Server that needs converting.

## 2.8.1 · build 388 · 20 October 2026 · iPhone and iPad

<!-- commit: b585b81721c205ea790f11250a5a498b3f6049ae -->

### New

- **Handoff is now called Pleya Fly, with its own icon.** The button next to AirPlay in the
  player and the sheet it opens carry the Pleya Fly name and icon: keep watching on another
  device.
- **Pleya Server converts what the iPhone cannot play.** The iPhone tells the server what it
  can play, and a file it cannot play is converted on the server while you watch. This needs
  an up-to-date Pleya Server.

### Improved

- **Smaller, see-through menus in the player.** On an iPhone in landscape the Pleya Fly, audio
  and subtitle, and settings menus are a compact panel instead of a wide box. With Liquid Glass
  on, they are translucent so the film stays visible behind them, and the player buttons fade
  out underneath. On iPad nothing changes: same size, solid.

### Fixed

- **The iPhone closes its player once the Apple TV has taken over.** It used to keep playing
  and then report that the Apple TV did not start, even though it had. Together with Apple TV
  build 389, the iPhone now waits until the film is really running on the Apple TV and then
  closes its own player.

### Notes

- **Worth checking:** Pleya Fly to an Apple TV on build 389, and the player menus with Liquid
  Glass on and off. None of this has been checked on a real iPhone yet.

## 2.8.1 · build 387 · 20 October 2026 · Apple TV

<!-- commit: 51c079a28f1bb7d794e01c30d1d133ca10be9f7a -->

### New

- **No PIN on the Apple TV when your iPhone is already in that profile.** If the profile you
  hand over from is protected and you are signed in to it on the iPhone, the iPhone vouches for
  you and the Apple TV switches without asking for the PIN. Plex checks that it is really you;
  if it cannot, the Apple TV asks for the PIN as before. This works for Plex Home profiles and
  for a Pleya profile linked to a single Plex user.
- **Filter and sort a Pleya Server library.** Libraries on a Pleya Server can be filtered by
  genre, year, age rating, audio language and resolution, narrowed to unwatched titles, and
  sorted by last played and running time. The filter lists only offer values that occur in that
  library. This needs an up-to-date Pleya Server; the genre list appears once enough titles in
  the library have genres.

### Improved

- **Handoff gives up cleanly when the Apple TV cannot start in time.** If fetching the film or
  opening the player takes too long, the Apple TV no longer starts playing after the iPhone has
  stopped waiting, so you do not end up with both playing. It reports the failure and is ready
  for the next handoff straight away.
- **"PIN not entered" only when it is true.** The iPhone shows that message only when the PIN
  prompt on the Apple TV was cancelled. Any other failure during the profile switch shows the
  general handoff failure.
- **The TMDB credit in About now also covers Pleya Server titles,** whose descriptions,
  genres, age ratings and artwork come from TMDB.

### Notes

- **Worth checking:** a handoff from a PIN-protected profile on the iPhone to an Apple TV on
  another profile, once without a PIN prompt and once with Plex unreachable (the PIN prompt
  should appear). Also a handoff to an Apple TV with a slow server. None of this has been
  checked on a real iPhone and Apple TV yet.
- **Worth checking:** the Pleya Server filter screen on Apple TV.

## 2.8.1 · build 386 · 20 October 2026 · iPhone and iPad

<!-- commit: 51c079a28f1bb7d794e01c30d1d133ca10be9f7a -->

### New

- **No PIN on the Apple TV when your iPhone is already in that profile.** If the profile you
  hand over from is protected and you are signed in to it on the iPhone, the iPhone vouches for
  you and the Apple TV switches without asking for the PIN. Plex checks that it is really you;
  if it cannot, the Apple TV asks for the PIN as before. This works for Plex Home profiles and
  for a Pleya profile linked to a single Plex user.
- **Filter and sort a Pleya Server library.** Libraries on a Pleya Server can be filtered by
  genre, year, age rating, audio language and resolution, narrowed to unwatched titles, and
  sorted by last played and running time. The filter lists only offer values that occur in that
  library. This needs an up-to-date Pleya Server; the genre list appears once enough titles in
  the library have genres.

### Improved

- **Handoff gives up cleanly when the Apple TV cannot start in time.** If fetching the film or
  opening the player takes too long, the Apple TV no longer starts playing after the iPhone has
  stopped waiting, so you do not end up with both playing. It reports the failure and is ready
  for the next handoff straight away.
- **"PIN not entered" only when it is true.** The iPhone shows that message only when the PIN
  prompt on the Apple TV was cancelled. Any other failure during the profile switch shows the
  general handoff failure.
- **The TMDB credit in About now also covers Pleya Server titles,** whose descriptions,
  genres, age ratings and artwork come from TMDB.

### Notes

- **Worth checking:** a handoff from a PIN-protected profile on the iPhone to an Apple TV on
  another profile, once without a PIN prompt and once with Plex unreachable (the PIN prompt
  should appear). Also a handoff to an Apple TV with a slow server. None of this has been
  checked on a real iPhone and Apple TV yet.
- **Worth checking:** the Pleya Server filters on iPhone and iPad.

## 2.8.1 · build 385 · 20 October 2026 · Apple TV

<!-- commit: 7f6fc695d359677a2b1dc84dad1e5820ef6d3541 -->

### New

- **Pleya Server titles now show what they are about.** Films and series from a Pleya Server carry
  a description in your language, genres, an age rating, and cast and director. Titles whose
  folder holds a Kodi-style info file, which is most of a Radarr or Sonarr library, are matched
  without guessing.
- **Hand over what you are watching from iPhone to Apple TV.** Choose the Apple TV in the handoff
  picker on the iPhone and the film or episode starts there at the same position.

### Improved

- **Posters from a Pleya Server load much faster.** The server now sends a size that fits the
  place the poster is shown, about 30 to 80 KB instead of roughly 215 KB for a full poster, and
  never a size larger than the original.
- **Top Shelf says when something is a new episode or a new season** on its context line.

### Notes

- **Worth checking:** the handoff on a real iPhone and Apple TV pair, with more than one profile
  in the household. It has not been checked on hardware.
- **Worth checking:** description, genres, age rating and cast on the title page of a Pleya
  Server title. The server sends them; this is the first build that reads them.

## 2.8.1 · build 384 · 20 October 2026 · iPhone and iPad

<!-- commit: 7f6fc695d359677a2b1dc84dad1e5820ef6d3541 -->

### New

- **Pleya Server titles now show what they are about.** Films and series from a Pleya Server carry
  a description in your language, genres, an age rating, and cast and director. Titles whose
  folder holds a Kodi-style info file, which is most of a Radarr or Sonarr library, are matched
  without guessing.
- **Hand over what you are watching from iPhone to Apple TV.** Choose the Apple TV in the handoff
  picker on the iPhone and the film or episode starts there at the same position.

### Improved

- **Posters from a Pleya Server load much faster.** The server now sends a size that fits the
  place the poster is shown, about 30 to 80 KB instead of roughly 215 KB for a full poster, and
  never a size larger than the original.

### Notes

- **Worth checking:** the handoff from the iPhone to an Apple TV on the same account. It has not
  been checked on hardware.
- **Worth checking:** description, genres, age rating and cast on the title page of a Pleya
  Server title. The server sends them; this is the first build that reads them.

## 2.8.1 · build 382 · 18 October 2026 · Apple TV

<!-- commit: e914f5b7083576cf38304b252a88593ea2b80c69 -->

### Fixed
- **Resuming a title you watched further on another device.** Pressing Play used to start from the
  place where this device had stopped itself, even when another device had since watched on. Pleya
  now asks the server for the current position first and starts there. If the server cannot be
  reached, the position this device remembers is still used.

### Improved
- **Big P is more careful with what it shows.** A server that does not answer is named in the result
  instead of being skipped silently, and one slow server no longer holds up the others. Cards show
  only the titles the answer mentions, and the same title appears once even after several searches.
- **Library Doctor and the status card read clearer.** The doctor waits for your libraries to load,
  stops when you cancel, and the status card shows a readable task name.
- **Big P keeps started titles out of "unwatched" results,** and does not offer a Home row made from
  such a search.
- **Typing the Dutch phrase "onthoud dat ..." on a children's profile gets Pleya's own refusal,** also in the polite
  form.

### Notes
- Nothing in this build has been checked on a device yet.

### Worth checking
- Watch a title on one device and stop halfway. Press Play on another device for the same title and
  check that it starts where you stopped, not at an older place.
- On the device that watched first, press Play again and check that it follows the newer place.

## 2.8.1 · build 381 · 18 October 2026 · iPhone and iPad

<!-- commit: e914f5b7083576cf38304b252a88593ea2b80c69 -->

### Fixed
- **Resuming a title you watched further on another device.** Pressing Play used to start from the
  place where this device had stopped itself, even when another device had since watched on. Pleya
  now asks the server for the current position first and starts there. If the server cannot be
  reached, the position this device remembers is still used.

### Improved
- **Big P is more careful with what it shows.** A server that does not answer is named in the result
  instead of being skipped silently, and one slow server no longer holds up the others. Cards show
  only the titles the answer mentions, and the same title appears once even after several searches.
- **Library Doctor and the status card read clearer.** The doctor waits for your libraries to load,
  stops when you cancel, and the status card shows a readable task name.
- **Big P keeps started titles out of "unwatched" results,** and does not offer a Home row made from
  such a search.
- **Typing the Dutch phrase "onthoud dat ..." on a children's profile gets Pleya's own refusal,** also in the polite
  form.

### Notes
- Nothing in this build has been checked on a device yet.

### Worth checking
- Watch a title on one device and stop halfway. Press Play on another device for the same title and
  check that it starts where you stopped, not at an older place.
- On the device that watched first, press Play again and check that it follows the newer place.

## 2.8.1 · build 380 · 17 October 2026 · Apple TV

<!-- commit: 3c691d456acfa8030be2ebd783770a012e5f9fd6 -->

### New
- **Big P can leave out titles you have already seen or started.** Say it once, for example
  "don't recommend anything I've already seen" or "toon geen films die ik al gezien heb", and
  Big P offers to remember it as a memory card. After you accept, every title Big P finds or
  suggests on your profile skips what you watched or began. The preference stays on this
  device. Pleya does the filtering itself, not the AI model. Delete the memory in the memory
  screen to switch it off.
- **Questions about your own history still work.** "Which series have I already seen?" and
  "continue watching" show your watched and started titles even with the preference on.

### Notes
- Home rows made from a filtered search are not offered, because a saved row would show seen
  titles again later. Your Trakt watchlist is not filtered.
- Writing "onthoud dat ..." in the memory screen's own field does not switch the preference
  on. Say it to Big P in the conversation instead.
- A children's profile is not affected.
- Nothing in this build has been checked on a device yet.

### Worth checking
- Say "don't recommend anything I've already seen" and accept the memory card. Then ask for
  "een tip voor vanavond" and check that no film you watched or started comes back.
- Ask "welke serie heb ik al gezien?" and check that your watched titles are listed.
- Open the memory screen, find the preference and delete it, then ask for a tip again and
  check that seen titles can return.

## 2.8.1 · build 379 · 17 October 2026 · iPhone and iPad

<!-- commit: 3c691d456acfa8030be2ebd783770a012e5f9fd6 -->

### New
- **Big P can leave out titles you have already seen or started.** Say it once, for example
  "don't recommend anything I've already seen" or "toon geen films die ik al gezien heb", and
  Big P offers to remember it as a memory card. After you accept, every title Big P finds or
  suggests on your profile skips what you watched or began. The preference stays on this
  device. Pleya does the filtering itself, not the AI model. Delete the memory in the memory
  screen to switch it off.
- **Questions about your own history still work.** "Which series have I already seen?" and
  "continue watching" show your watched and started titles even with the preference on.

### Notes
- Home rows made from a filtered search are not offered, because a saved row would show seen
  titles again later. Your Trakt watchlist is not filtered.
- Writing "onthoud dat ..." in the memory screen's own field does not switch the preference
  on. Say it to Big P in the conversation instead.
- A children's profile is not affected.
- Nothing in this build has been checked on a device yet.

### Worth checking
- Say "don't recommend anything I've already seen" and accept the memory card. Then ask for
  "een tip voor vanavond" and check that no film you watched or started comes back.
- Ask "welke serie heb ik al gezien?" and check that your watched titles are listed.
- Open the memory screen, find the preference and delete it, then ask for a tip again and
  check that seen titles can return.

## 2.8.1 · build 378 · 17 October 2026 · Apple TV

<!-- commit: c5f4e5f42405bb326624ce2e9c7dc41a02caee86 -->

### New
- **You can enter the children in your household.** Under Settings > Big P > Children at home
  you add each child once with a name and a birth month, up to eight, and change or delete them
  later. Big P then checks titles against the youngest child you mean, on your own profile. Names
  and months stay on this device; the AI model only gets the age of the youngest child. On
  Apple TV you pick the month and year with the remote. A children's profile does not show
  this screen.
- **Big P asks which children you mean.** If you ask about your children before entering them,
  Big P shows a "Which children?" card. Add them there and Big P keeps searching.

### Notes
- In builds 375 and 376 a question about your children on your own profile showed no titles,
  because there was no way to enter them yet. With the children entered it answers again.
- Nothing in this build has been checked on a device yet.

### Worth checking
- Open Settings > Big P > Children at home. Add a child with the remote, change the birth
  month, and delete the child. Check that deleting asks first.
- On your own profile, without children entered, ask "Do I have something for the kids?".
  Check that the "Which children?" card appears, and that after saving only titles up to the
  age of the youngest child come back.
- On a children's profile, check that Children at home is not in Big P's settings.

## 2.8.1 · build 377 · 17 October 2026 · iPhone and iPad

<!-- commit: c5f4e5f42405bb326624ce2e9c7dc41a02caee86 -->

### New
- **You can enter the children in your household.** Under Settings > Big P > Children at home
  you add each child once with a name and a birth month, up to eight, and change or delete them
  later. On iPhone you can also swipe a child away, after a confirmation. Big P then checks
  titles against the youngest child you mean, on your own profile. Names and months stay on this
  device; the AI model only gets the age of the youngest child. A children's profile does not
  show this screen.
- **Big P asks which children you mean.** If you ask about your children before entering them,
  Big P shows a "Which children?" card. Add them there and Big P keeps searching.

### Notes
- In builds 375 and 376 a question about your children on your own profile showed no titles,
  because there was no way to enter them yet. With the children entered it answers again.
- Nothing in this build has been checked on a device yet.

### Worth checking
- Open Settings > Big P > Children at home. Add a child, change the birth month, and delete
  the child by swiping. Check that deleting asks first.
- On your own profile, without children entered, ask "Do I have something for the kids?".
  Check that the "Which children?" card appears, and that after saving only titles up to the
  age of the youngest child come back.
- On a children's profile, check that Children at home is not in Big P's settings.

## 2.8.1 · build 376 · 17 October 2026 · Apple TV

<!-- commit: 06dba51db1fea98d3bd9b4ac2a770f1a07875f43 -->

### Improved
- **The title Big P recommends is the first card.** When Big P recommends a title out of a list
  of results, for example what was added this week, that title comes first, then any other
  title it names in the order it names them, then the rest in their own order. Two titles of
  one series keep the order Big P names them in.
- **Big P is told to give a reason only when it has one.** A reason should come from what the
  library returned (genre, rating, summary, cast), from what you saved in Big P's memory, or
  from what you said yourself. Pleya does not check this, so a reason can still slip through.
- **Questions about your children are checked against their age on your own profile.** This
  starts to work once you can enter your children, which comes in a later build. A children's
  profile keeps using its own ages. Big P's memory refuses a child's age.

### Notes
- **Until you can enter your children, a question about them on your own profile shows no
  titles.** Big P says it does not know which children you mean. This includes the start
  question "Do I have something for the kids?". The screen to enter them comes in a later
  build. A children's profile that already has ages answers as before.
- Twenty-nine libraries the app builds on were updated in one routine batch, without a change you
  should notice.
- No new behaviour in this build has been checked on a device yet.

### Worth checking
- On your own profile, ask Big P "Wat is er deze week toegevoegd en echt een aanrader voor
  mij?". Check that the title it recommends is the first card.
- Ask "Do I have something for the kids?". Check that Big P says it does not know which
  children you mean, and that a children's profile that already has ages still answers. Check
  that a reason Big P gives is something you told it or something in the library data.

## 2.8.1 · build 375 · 17 October 2026 · iPhone and iPad

<!-- commit: 06dba51db1fea98d3bd9b4ac2a770f1a07875f43 -->

### New
- **Home can be customised on iPhone and iPad.** Press and hold a row title, or use the line
  at the bottom of Home, or the tile in Settings: Move up, Move down, Hide on Home, or open
  the list. In the list you drag rows by their handle, show or hide each with the eye, and
  make, edit, hide or delete rows of your own, with three filter steps and a preview. An empty
  preview is not saved, and deleting asks first.

### Improved
- **The title Big P recommends is the first card.** When Big P recommends a title out of a list
  of results, for example what was added this week, that title comes first, then any other
  title it names in the order it names them, then the rest in their own order. Two titles of
  one series keep the order Big P names them in.
- **Big P is told to give a reason only when it has one.** A reason should come from what the
  library returned (genre, rating, summary, cast), from what you saved in Big P's memory, or
  from what you said yourself. Pleya does not check this, so a reason can still slip through.
- **Questions about your children are checked against their age on your own profile.** This
  starts to work once you can enter your children, which comes in a later build. A children's
  profile keeps using its own ages. Big P's memory refuses a child's age.

### Notes
- **Until you can enter your children, a question about them on your own profile shows no
  titles.** Big P says it does not know which children you mean. This includes the start
  question "Do I have something for the kids?". The screen to enter them comes in a later
  build. A children's profile that already has ages answers as before.
- Twenty-nine libraries the app builds on were updated in one routine batch, without a change you
  should notice.
- No new behaviour in this build has been checked on a device yet.

### Worth checking
- On your own profile, ask Big P "Wat is er deze week toegevoegd en echt een aanrader voor
  mij?". Check that the title it recommends is the first card.
- Ask "Do I have something for the kids?". Check that Big P says it does not know which
  children you mean, and that a children's profile that already has ages still answers. Check
  that a reason Big P gives is something you told it or something in the library data.
- On iPhone or iPad, press and hold a row title on Home and open Customise Home. Move a row,
  hide one and make a row of your own. Check that Home follows.

## 2.8.1 · build 374 · 16 October 2026 · Apple TV

<!-- commit: 55d66c0ab1b95c31fc62d4be59aaf1c50576a95c -->

### Improved
- **A tip from Big P is a statement, not a question.** Big P says what it recommends and why,
  and names only titles from your tips, no more than you asked for. Before, a tip could read as
  "How does it sound?".
- **In a tip, the titles Big P names are the titles on its cards.** The cards stay within the
  number you asked for. A sentence that names a title without a card is left out; if nothing
  is left, Big P says "These are the titles I could check", or "I could not check a title for
  this" when there are no cards. A film and an alternative count as two.
- **Continue Watching follows your last watch.** The title you watched last comes first, then
  at most two series with a new episode or a new season, then the rest. A new episode or
  season is labelled when it was added in the last two weeks, after your last watch. Titles
  you have left alone for more than 90 days move to the end, and to "Started earlier" in the
  full overview.

### Fixed
- **Big P no longer shows a garbled tool call as its answer.** When a model writes its request
  as text with tags instead of calling the tool, Big P hides that text, asks the model again
  once and, if it stays garbled, says so in its own words. An action that already succeeded is
  not repeated.
- **Rearranging Home rows on Apple TV keeps your own rows where you put them.** A Plex server with
  several film libraries shows one "Recently Added" row per library; those rows now move
  together as one block, a row of your own above them no longer jumps back, and the arrows
  only light up where a press does something.

### Notes
- Big P's tip and card behaviour was measured earlier against two cloud models with stand-in servers,
  not on a device or with your own library. Titles with a short common name are only
  recognised in a sentence when they are marked or have their year.
- Continue Watching reads the last watch date per series from Jellyfin, Emby and Plex; a
  Pleya Server does not provide it yet, so it shows no new-episode label.
- Nothing in this build has been checked on a device yet.

### Worth checking
- Ask Big P "geef me een tip voor vanavond", "zoek een film voor vanavond" and "geef me drie
  tips voor vanavond". Check that each answer is a statement and that it names exactly the
  titles on its cards: one, one and three.
- Ask for a film and an alternative. Check that you get two cards and both titles in the text.
- Open Home. Check that Continue Watching starts with what you watched last, and that an
  episode added in the last two weeks to a series you watched earlier is labelled.
- On Apple TV, open Home customisation and move one of your own rows past a "Recently Added"
  row. Check that it stays where you put it.

## 2.8.1 · build 373 · 16 October 2026 · iPhone and iPad

<!-- commit: 55d66c0ab1b95c31fc62d4be59aaf1c50576a95c -->

### Improved
- **A tip from Big P is a statement, not a question.** Big P says what it recommends and why,
  and names only titles from your tips, no more than you asked for. Before, a tip could read as
  "How does it sound?".
- **In a tip, the titles Big P names are the titles on its cards.** The cards stay within the
  number you asked for. A sentence that names a title without a card is left out; if nothing
  is left, Big P says "These are the titles I could check", or "I could not check a title for
  this" when there are no cards. A film and an alternative count as two.
- **Continue Watching follows your last watch.** The title you watched last comes first, then
  at most two series with a new episode or a new season, then the rest. A new episode or
  season is labelled when it was added in the last two weeks, after your last watch. Titles
  you have left alone for more than 90 days move to the end, and to "Started earlier" in the
  full overview.

### Fixed
- **Big P no longer shows a garbled tool call as its answer.** When a model writes its request
  as text with tags instead of calling the tool, Big P hides that text, asks the model again
  once and, if it stays garbled, says so in its own words. An action that already succeeded is
  not repeated.

### Notes
- Big P's tip and card behaviour was measured earlier against two cloud models with stand-in servers,
  not on a device or with your own library. Titles with a short common name are only
  recognised in a sentence when they are marked or have their year.
- Continue Watching reads the last watch date per series from Jellyfin, Emby and Plex; a
  Pleya Server does not provide it yet, so it shows no new-episode label.
- Nothing in this build has been checked on a device yet.

### Worth checking
- Ask Big P "geef me een tip voor vanavond", "zoek een film voor vanavond" and "geef me drie
  tips voor vanavond". Check that each answer is a statement and that it names exactly the
  titles on its cards: one, one and three.
- Ask for a film and an alternative. Check that you get two cards and both titles in the text.
- Open Home. Check that Continue Watching starts with what you watched last, and that an
  episode added in the last two weeks to a series you watched earlier is labelled.

## 2.8.1 · build 372 · 16 October 2026 · Apple TV

<!-- commit: 64dd8d8d99172e1063454627d05f9b76f5f8c7f5 -->

### Fixed
- **Big P keeps the kind of item you asked about.** A question about films or episodes is
  checked against that kind, also when you answer a follow-up such as "go on". A question that
  names neither checks both. Before, a kind the model guessed could narrow a check to films or
  series you did not ask about.
- **"Show me" no longer means series.** The verb "show" alone no longer counts as a request
  about series; nouns such as "shows", "series" or "episodes" still do.
- **A server that drops out during a check no longer ends the whole check.** What Big P read
  before the server went away stays in the answer, and the answer says that a server could not
  be reached and its libraries were not checked. An action Big P proposes still needs every
  server in the check to be reachable.
- **A profile without servers is no longer told a server is offline.** Big P says it has no
  checked library data instead of reporting a failed connection.
- **A long answer lists at most eight groups of titles with several copies.** The rest is
  counted, not listed.

### Notes
- Checks remain limited to the titles read within the existing diagnosis budget. Partial
  coverage is reported; this is not an exhaustive whole-library audit.
- If every server drops out during a check, Big P reports an error instead of a partial
  answer.
- Focused automated tests pass. This correction has not been checked on a physical device.

### Worth checking
- On a reachable server ask for missing episodes, then answer a follow-up such as "go on".
  Check that the second answer still reads series and not films.
- Switch one of two servers off and ask for a check. Check that the answer says a server
  cannot be reached and still shows what the other one returned. The other server needs
  libraries of the kind you ask about.

## 2.8.1 · build 371 · 16 October 2026 · iPhone and iPad

<!-- commit: 64dd8d8d99172e1063454627d05f9b76f5f8c7f5 -->

### Fixed
- **Big P keeps the kind of item you asked about.** A question about films or episodes is
  checked against that kind, also when you answer a follow-up such as "go on". A question that
  names neither checks both. Before, a kind the model guessed could narrow a check to films or
  series you did not ask about.
- **"Show me" no longer means series.** The verb "show" alone no longer counts as a request
  about series; nouns such as "shows", "series" or "episodes" still do.
- **A server that drops out during a check no longer ends the whole check.** What Big P read
  before the server went away stays in the answer, and the answer says that a server could not
  be reached and its libraries were not checked. An action Big P proposes still needs every
  server in the check to be reachable.
- **A profile without servers is no longer told a server is offline.** Big P says it has no
  checked library data instead of reporting a failed connection.
- **A long answer lists at most eight groups of titles with several copies.** The rest is
  counted, not listed.

### Notes
- Checks remain limited to the titles read within the existing diagnosis budget. Partial
  coverage is reported; this is not an exhaustive whole-library audit.
- If every server drops out during a check, Big P reports an error instead of a partial
  answer.
- Focused automated tests pass. This correction has not been checked on a physical device.

### Worth checking
- On a reachable server ask for missing episodes, then answer a follow-up such as "go on".
  Check that the second answer still reads series and not films.
- Switch one of two servers off and ask for a check. Check that the answer says a server
  cannot be reached and still shows what the other one returned. The other server needs
  libraries of the kind you ask about.

## 2.8.1 · build 370 · 15 October 2026 · Apple TV

<!-- commit: 2aaddfd9f982e4849134f9f85f035ed4177a87a7 -->

### Improved
- **Big P's tonight questions look in your libraries.** The suggested questions about what to
  watch tonight, and the follow-ups after an answer, now say "in my library". When a question
  asks for tonight from your library, Big P searches the library instead of reading your
  viewing history or the list of what is popular elsewhere. A question asking for a tip, for
  what is trending, or for your watchlist is not redirected.

### Fixed
- **Big P checks the requested kind of library item.** Asking for missing episodes now
  inspects series within its diagnosis budget. Asking for duplicate films
  inspects movies, even if the model proposes the wrong kind.
- **Failed checks explain why.** Connection failures, changed sources and unavailable
  operations get a clear reason instead of only saying that nothing changed.
- **Copy and edition groups name the title and count.** Matching catalogue entries are not
  proof that their underlying files are duplicates; this check does not delete or repair files.

### Notes
- Checks remain limited to the titles read within the existing diagnosis budget. Partial
  coverage is reported; this is not an exhaustive whole-library audit.
- An unavailable server still needs its connection restored before Big P can inspect it.
- Focused automated tests and a mobile widget screenshot were checked. Native simulator
  verification stopped before the scenario on an Xcode error also seen on unchanged source.
  This correction has not been checked on a physical device.

### Worth checking
- Open Big P and tap a tonight question. Check that the answer lists titles from your own
  libraries, and that on a child profile the titles pass the age check. This was tested
  against two cloud models with stand-in servers, not on a device.
- On a reachable server, ask for missing episodes and for duplicate films. Check that the
  first reads series and the second names any matching copy or edition groups.
- With an unavailable server, check that the answer explains the connection failure.

## 2.8.1 · build 369 · 15 October 2026 · iPhone and iPad

<!-- commit: 2aaddfd9f982e4849134f9f85f035ed4177a87a7 -->

### Improved
- **Big P's tonight questions look in your libraries.** The suggested questions about what to
  watch tonight, and the follow-ups after an answer, now say "in my library". When a question
  asks for tonight from your library, Big P searches the library instead of reading your
  viewing history or the list of what is popular elsewhere. A question asking for a tip, for
  what is trending, or for your watchlist is not redirected.

### Fixed
- **Big P checks the requested kind of library item.** Asking for missing episodes now
  inspects series within its diagnosis budget. Asking for duplicate films
  inspects movies, even if the model proposes the wrong kind.
- **Failed checks explain why.** Connection failures, changed sources and unavailable
  operations get a clear reason instead of only saying that nothing changed.
- **Copy and edition groups name the title and count.** Matching catalogue entries are not
  proof that their underlying files are duplicates; this check does not delete or repair files.

### Notes
- Checks remain limited to the titles read within the existing diagnosis budget. Partial
  coverage is reported; this is not an exhaustive whole-library audit.
- An unavailable server still needs its connection restored before Big P can inspect it.
- Focused automated tests and a mobile widget screenshot were checked. Native simulator
  verification stopped before the scenario on an Xcode error also seen on unchanged source.
  This correction has not been checked on a physical device.

### Worth checking
- Open Big P and tap a tonight question. Check that the answer lists titles from your own
  libraries, and that on a child profile the titles pass the age check. This was tested
  against two cloud models with stand-in servers, not on a device.
- On a reachable server, ask for missing episodes and for duplicate films. Check that the
  first reads series and the second names any matching copy or edition groups.
- With an unavailable server, check that the answer explains the connection failure.

## 2.8.1 · build 367 · 15 October 2026 · Apple TV

<!-- commit: 3016aa795cc3bd9f3ba5303998be02719c2cba7b -->

### Improved
- **Big P can choose a list length that fits your question.** Library and actor lists no longer
  default to twelve titles or stop at fifty. Without a requested subset, Big P can show every
  matching title already read from your servers. You can still ask for a short list.
- **Server comparisons can show the full selected list.** Missing-title cards are no longer
  cut at fifty or five hundred. Asking for a smaller number still gives a shorter list.

### Notes
- Server reads remain bounded: Big P must say when a list is incomplete. Children's profiles
  retain age checks and a maximum of twenty candidates per list.
- Automated tests cover list selection, counts, follow-up pages and child restrictions. Large
  lists send the language model a title preview while retaining the selected cards.
- This correction has not been checked on a physical Apple TV. Very large lists still need
  scrolling and performance checks on the device.

### Worth checking
- In an adult profile, ask for the Adam Sandler films in your libraries. If all 33 matches were
  read and no shorter list was requested, check that all 33 cards are available.
- Ask for three titles, then for more than fifty where your library has enough matches.
- Move to the last result and open it in both the full Big P screen and the summoned panel.

## 2.8.1 · build 366 · 15 October 2026 · iPhone and iPad

<!-- commit: 3016aa795cc3bd9f3ba5303998be02719c2cba7b -->

### Improved
- **Big P can choose a list length that fits your question.** Library and actor lists no longer
  default to twelve titles or stop at fifty. Without a requested subset, Big P can show every
  matching title already read from your servers. You can still ask for a short list.
- **Server comparisons can show the full selected list.** Missing-title cards are no longer
  cut at fifty or five hundred. Asking for a smaller number still gives a shorter list.

### Notes
- Server reads remain bounded: Big P must say when a list is incomplete. Children's profiles
  retain age checks and a maximum of twenty candidates per list.
- Automated tests cover list selection and shared result handling. Large lists send the
  language model a title preview while retaining the selected cards.
- This correction has not been checked on a physical iPhone or iPad. Very large lists still
  need scrolling and performance checks on a device.

### Worth checking
- In an adult profile, ask for all Adam Sandler films in your libraries, then ask for a short
  list of three titles. Check the card counts and open the last card in each answer.

## 2.8.1 · build 365 · 15 October 2026 · Apple TV

<!-- commit: 1664722624bd659c376e7f40d2bf146d2f8f3442 -->

### Improved
- **Ask Big P for longer library lists.** One list can now show up to 50 titles when you
  ask for more than the usual 12. Asking for more can show a later page of the matches
  already read from your servers. A children's profile can show up to 20 titles per list;
  the age checks still apply. Discovery suggestions and single-title searches keep their
  existing limits.

### Fixed
- **Submitting a TV search keeps the focus on the results.** When results were already
  visible, a typing search could still run after Done and pull the focus back to the input.
  Done now cancels that pending search before moving to the results.

### Notes
- Automated tests checked larger lists, child-profile limits and follow-up pages. TV widget
  tests walked all 50 cards and opened the last card on both Big P panels. The native TV
  scenario could not run because its input tool did not connect. Scrolling performance and
  the appearance of 50 results have not been checked on an Apple TV.

### Worth checking
- In an adult profile with enough matching titles, ask Big P for 30 library films, then ask
  for more. The next list should not repeat the preceding page.
- Move down to the last result in both the full Big P screen and the summoned panel, and
  open it. Each focused card should stay visible.
- Submit a TV search after the results appear. Focus should stay on the results.

## 2.8.1 · build 364 · 15 October 2026 · iPhone and iPad

<!-- commit: 1664722624bd659c376e7f40d2bf146d2f8f3442 -->

### Improved
- **Ask Big P for longer library lists.** One list can now show up to 50 titles when you
  ask for more than the usual 12. Asking for more can show a later page of the matches
  already read from your servers. A children's profile can show up to 20 titles per list;
  the age checks still apply. Discovery suggestions and single-title searches keep their
  existing limits.

### Notes
- Larger lists, child-profile limits and follow-up pages passed automated tests. The longer
  lists have not been checked in Big P on an iPhone or iPad.

### Worth checking
- In an adult profile with enough matching titles, ask Big P for 30 library films. Scroll
  through the results, open one, then return and ask for more. The next list should not
  repeat the preceding page.

## 2.8.1 · build 363 · 14 October 2026 · Apple TV

<!-- commit: 2923cd5cee8c5257ccdaeeb6f63dd5d1573b1f46 -->

### New
- **The library screens have a new look.** On Apple TV, Browse, Recommended, Collections and
  Playlists show the title you have selected as a blurred backdrop, and the backdrop follows
  the selection. The local menu floats over the page. A collection or playlist without its own
  cover gets one made from its first four titles; a short list is not padded by repeating
  titles.

### Fixed
- **A long answer from Big P above the title cards is no longer cut off.** One long sentence
  used to be shown as a large bold heading that stopped after two lines with three dots, often
  in the middle of a sentence. It now reads as ordinary text in a box of three lines, or four
  when the cards still fit. The whole sentence is there: the box scrolls, and a bar on its
  edge shows that there is more.
- **Reading to the end of that text no longer costs an extra press.** The first Down after the
  last scroll only moved the text by a hair and kept the focus. The last scroll now takes that
  remainder along, so the next Down leaves the text for the cards.

### Notes
- The library look has been checked on the Apple TV simulator with test artwork. It has not
  been run on an Apple TV with a real library, and collection covers from a real server have
  not been seen yet.
- Big P's long-answer text has been run on the Apple TV simulator only.

### Worth checking
- Nothing in this build has been checked on an Apple TV yet.
- Open the libraries and move through the titles. The backdrop should change with the title you
  are on, and the image should always be blurred.
- Open a collection or a playlist that has no cover of its own. It should show up to four of
  its titles as one cover.
- Ask Big P something that gives a list and starts with a long first sentence, such as "What is
  popular right now?". The sentence should read as plain text above the cards without a
  cut-off line. If the first sentence is short, nothing changes.
- Press Up from the first card: the text gets the focus and its scroll bar lights up. Down
  reads on, and when the end is reached the next Down returns to the cards.

## 2.8.1 · build 362 · 14 October 2026 · iPhone and iPad

<!-- commit: 2923cd5cee8c5257ccdaeeb6f63dd5d1573b1f46 -->

### New
- **The library screens have a new look.** On iPhone and iPad, Browse, Recommended, Collections
  and Playlists show the artwork of the title in view as a blurred backdrop, and it follows as
  you scroll. Tapping a title still opens it. On iPad the local menu floats over the page; on
  iPhone it is a row of its own at the top. A collection or playlist without its own cover gets
  one made from its first four titles; a short list is not padded by repeating titles.

### Notes
- The library look has been checked on the iPhone simulator with test artwork. It has not been
  run on a device with a real library, collection covers from a real server have not been
  seen yet, and the iPad layout has only had a limited check.
- Big P's answers are unchanged on iPhone and iPad in this build.

### Worth checking
- Nothing in this build has been checked on an iPhone or iPad yet.
- Open the libraries and scroll. The backdrop should follow the title in view, and the image
  should always be blurred.
- Open a collection or a playlist that has no cover of its own. It should show up to four of
  its titles as one cover.
- On an iPad, open the libraries in both orientations and tell us what looks off; that layout
  is the least checked.

## 2.8.1 · build 361 · 13 October 2026 · Apple TV

<!-- commit: 9f373471386b9b21b823f296c193b1112465dc1c -->

### Fixed
- **Big P is in the Apple TV build again.** Build 360 was built without Big P: the notes for
  that build described the new example questions, but the Apple TV build script left the
  assistant out unless a setting was passed, and the release did not pass it. The script now
  includes Big P by default. Everything the notes for build 360 said about Big P applies from
  this build on.
- **Top Shelf gets its Continue Watching row back.** Pleya saved the Top Shelf artwork in a
  folder tvOS does not let it write to. The logs of builds 357 and 360 showed 74 refused
  writes, and because the error came before the row was stored, the row itself was missing
  too. The artwork now goes into the cache folder of the shared container. If that folder is
  refused as well, the row is still stored, without the large artwork.

### Improved
- **The player's info panel leaves a trail in the log.** In build 360 Pleya closed during a 4K
  Dolby Vision film, right after the info panel was swiped away. The log stopped mid-animation
  and tvOS kept no crash report, so the cause is not known. Opening and closing the panel now
  writes four lines to disk straight away, each with the memory Pleya uses at that moment, and
  a memory warning from tvOS is written the same way.

### Notes
- The crash from build 360 is not fixed in this build. Nothing in the code was found that
  explains it; this build only collects what is needed to find it.
- The Top Shelf fix has not been checked on an Apple TV. That tvOS accepts the cache folder
  comes from Apple's developer forums and has not been measured on the device.
- Trakt sign-in for Big P is not switched on in this build.

### Worth checking
- Nothing in this build has been checked on an Apple TV yet.
- Open My Pleya. Big P should be the first tile under Pleya. It was missing in build 360, so
  this is the first Apple TV build where the example questions from that build's notes can be
  seen.
- Play something for a minute, go to the Home screen of the Apple TV and put Pleya in the top
  row. Top Shelf should show what you were watching. If it stays empty, send the log.
- Start a 4K Dolby Vision film, swipe down for the info panel and swipe it away again, several
  times. If Pleya closes, open it again, send the log and tell us straight away: the report
  tvOS keeps can only be read from the device shortly after it happens.

## 2.8.1 · build 359 · 12 October 2026 · iPhone and iPad

<!-- commit: 2cd3f7630f1f4d811f6eda581fb40dc79232cd1d -->

### New
- **Big P's example questions show what Big P can do for you.** The three questions under the
  greeting used to come from a short fixed list. They now follow your profile and your servers:
  you only see a question Big P can answer, so a profile without administration rights is not
  offered a library scan, and a profile without Seerr is not offered a request. They come from
  different areas (watching, discovering, your own history, the household, administration) and
  change each time you open Big P. A question you saw recently is less likely to come back
  than one you never saw.

### Improved
- Your tracker sign-ins (MyAnimeList, AniList, Simkl and Trakt) are kept in the device keychain
  instead of in the app's readable settings. An existing sign-in moves over the first time the
  app starts and keeps working. Nothing is synced through iCloud.

### Notes
- A children's profile is only offered questions about what to watch, and until Pleya has read
  the profile settings every profile is treated that way. Opening Big P a moment after launch
  can therefore show the watch questions first and the full set a moment later.
- Big P's example questions are not written by the model. Which tool the model picks for each
  question has not been checked against a real model yet.
- Trakt sign-in for Big P is not switched on in this build.

### Worth checking
- Nothing in this build has been checked on an iPhone or iPad yet. The questions are covered by
  automated tests and screenshots; the keychain move has not been run on a device with a tracker
  connected.
- Open Big P a few times in a row. Each time the three questions should be from different
  areas, and the set should change. A profile with few options can see the same areas come
  back; the wording of each question still varies.
- On a profile that is not an administrator, none of the questions should be about scanning,
  tasks or users. On a children's profile they should all be about what to watch.
- If you have a tracker connected, open its settings after updating. It should still be signed
  in. If it asks you to sign in again, tell us which tracker.

## 2.8.1 · build 360 · 12 October 2026 · Apple TV

<!-- commit: 2cd3f7630f1f4d811f6eda581fb40dc79232cd1d -->

### New
- **Big P's example questions show what Big P can do for you.** The three questions under the
  greeting used to come from a short fixed list. They now follow your profile and your servers:
  you only see a question Big P can answer, so a profile without administration rights is not
  offered a library scan, and a profile without Seerr is not offered a request. They come from
  different areas (watching, discovering, your own history, the household, administration) and
  change each time you open Big P. A question you saw recently is less likely to come back
  than one you never saw.

### Improved
- Your tracker sign-ins (MyAnimeList, AniList, Simkl and Trakt) are kept in the device keychain
  instead of in the app's readable settings. An existing sign-in moves over the first time the
  app starts and keeps working. Nothing is synced through iCloud.

### Notes
- A children's profile is only offered questions about what to watch, and until Pleya has read
  the profile settings every profile is treated that way. Opening Big P a moment after launch
  can therefore show the watch questions first and the full set a moment later.
- Big P's example questions are not written by the model. Which tool the model picks for each
  question has not been checked against a real model yet.
- Trakt sign-in for Big P is not switched on in this build.

### Worth checking
- Nothing in this build has been checked on an Apple TV yet. The questions are covered by
  automated tests and a screenshot; they have not been run on the device.
- Open Big P a few times in a row. Each time the three questions should be from different
  areas, and the set should change. A profile with few options can see the same areas come
  back; the wording of each question still varies.
- On a profile that is not an administrator, none of the questions should be about scanning,
  tasks or users. On a children's profile they should all be about what to watch.
- If you have a tracker connected, open its settings after updating. It should still be signed
  in. If it asks you to sign in again, tell us which tracker.

## 2.8.1 · build 358 · 12 October 2026 · iPhone and iPad

<!-- commit: 5f6925d8f74f770aa5ecf0176a746d45c20ba002 -->

### Improved
- A Plex server that is out of reach is probed less and less often. Coming back to the app used
  to run a full connection probe against it twice, every time, for as long as it stayed away.
  The second attempt a few seconds after you return still happens, then the wait grows from 10
  seconds to two minutes. A change of network, the reconnect button and the server coming back
  start over.
- "Because you watched" no longer asks about titles the server has deleted. Your history keeps a
  title after it leaves the library, so Home asked the server for it on every refresh and got a
  404. It is now asked once and skipped for half an hour, so the other titles you watched fill
  the rows. A server that answers with an error instead of a 404 is not taken to have deleted
  anything.
- Opening a video file while a menu or sheet is open over the player replaces the film. It used
  to start a second player under the first. A file whose start was cut short because the screen
  went away is kept for the next screen instead of being deleted unseen. This covers the Live TV
  player as well.
- A server error while a Watch Together host switches title now ends in the usual notice. A
  guest whose server answered with an error got nothing at all; they now see that the switch
  failed, as they do when the title is simply missing.

### Notes
- The longer wait applies to Plex servers. Jellyfin and Pleya Server are probed as before.
- Pressing reconnect, or changing network, still tries the server at once.
- Pleya only tries an offline Plex or Jellyfin server again when you come back to the app, when
  the network changes, or when you press reconnect. A Pleya Share host is still checked on a
  timer while the app is open.
- Trakt for Big P is not switched on in this build, so there is no Trakt sign-in to test yet.
- The "Because you watched" change is covered by automated tests only. There is no safe way to
  check it by hand, since it would mean deleting a film from your server.

### Worth checking
- Nothing in this build has been checked on an iPhone or iPad yet. The changes are covered by
  automated tests; the server probing has not been run against a real unreachable server.
- Take a Plex server off the network, then leave Pleya and come back a few times. Home should
  stay usable and the server should show as offline. Bring the server back, then leave Pleya and
  come back after two minutes, or press reconnect: the server should be online again.
- Start a film, open the audio or subtitle sheet, then open a video from Files. The new file
  should replace the film, and you should hear only one of them.

## 2.8.1 · build 357 · 12 October 2026 · Apple TV

<!-- commit: 5b7a5efcb26e97a543337d15c73a85bbc5933bb9 -->

### New
- Big P has a memory. Tell Big P what it should know about you, for example "remember that I
  do not like horror", and it keeps that sentence and uses it when a later question touches on
  it. When Big P thinks something is worth keeping without you asking, it shows a card first:
  Shall I remember this? Outside your own request, nothing is stored, replaced or forgotten
  without your yes.
- Memories belong to one profile and stay on this Apple TV. They do not sync to your other
  devices.
- Settings, Big P, Memory shows what Big P knows about this profile as a short overview that
  Big P writes from your memories. From there you can ask or change something with the keyboard
  or dictation, open the list of memories to search, add, edit and delete them, switch the
  memory off, or clear everything.

### Fixed
- When you ask Big P for one film or show, such as "that film with Tom Hanks about death row",
  it shows the card of that title only, not every film with the same actor.
- When Plex refuses to delete a film or show, the message no longer tells you to switch on
  Allow media deletion when that setting is already on. It names the setting as the cause only
  when it is off. With the setting on it points at what usually blocks a delete: folder
  permissions or a drive that is not available on the server. When Pleya cannot read the
  setting, it mentions both.

### Notes
- With a cloud model, memories leave the device: the ones that match your question go along
  with it, and to write the overview Big P sends the memories of this profile.
- On a children's profile Big P uses no memory. You can still open the screen there to view
  and clear what was stored.
- Big P does not keep children's ages or a language preference in its memory; those stay under
  Children's profile and Language & subtitles. A memory is one sentence of at most 200
  characters, and a profile holds at most 200 of them.
- With the memory switched off Big P remembers nothing and uses nothing. What was stored stays
  until you clear it.
- The new delete message does not make Plex delete anything it refused before. If your server
  still refuses with the setting on, the cause is on the server.
- If you change a memory through Big P while the Memory screen is open behind it, the screen
  keeps showing the old state until you leave it and open it again.
- Trakt for Big P is not switched on in this build, so there is no Trakt sign-in to test yet.

### Worth checking
- Nothing in this build has been checked on an Apple TV yet. The memory is covered by automated
  tests and runs in the simulator; the overview Big P writes has not been run against a real
  language model.
- Big P: say or type "remember that I do not like horror". Big P should answer "Remembered: I
  do not like horror." Then summon Big P again and ask "Do I like horror?". Big P should know. A
  memory only goes along when your question shares a word with it, so "a film for tonight" will
  not bring this one up.
- Mention something in passing, such as "we usually watch on Friday evening", and check whether
  Big P offers the card. Check that you can reach both answers with the Siri Remote.
- Ask for one film by description, such as "that film with Tom Hanks about death row", and
  check that only the card of that film shows.
- Settings, Big P, Memory: check that the overview reads well, that every button can be reached
  with the Siri Remote, including Clear all memories at the bottom, and that Back closes one
  layer at a time.
- Open a memory, change its text and its category and save. Then delete one.
- Dictate a question in Ask or update and check that the answer stays readable while you move
  around.
- Switch the memory off, start a new conversation, ask Big P what it remembers about you, and
  check that it knows nothing.
- Switch to another profile and check that its memory is empty.

## 2.8.1 · build 356 · 12 October 2026 · iPhone and iPad

<!-- commit: 5b7a5efcb26e97a543337d15c73a85bbc5933bb9 -->

### New
- Big P has a memory. Tell Big P what it should know about you, for example "remember that I
  do not like horror", and it keeps that sentence and uses it when a later question touches on
  it. When Big P thinks something is worth keeping without you asking, it shows a card first:
  Shall I remember this? Outside your own request, nothing is stored, replaced or forgotten
  without your yes.
- Memories belong to one profile and stay on this device. They do not sync to your other
  devices.
- Settings, Big P, Memory shows what Big P knows about this profile as a short overview that
  Big P writes from your memories. You can ask or change something right there. On an iPhone
  the menu at the top right holds the rest, on an iPad it sits beside the text: Manage memories
  opens the list, where you search, add, edit and delete them, and from the same place you
  switch the memory off or clear everything.

### Improved
- A video file you opened no longer stays behind on your iPhone or iPad. Some ways of opening a
  film, AirDrop among them, copy it into Pleya; that copy is now removed when the player
  closes, where it used to stay until the next file arrived. For a file opened in place (Files,
  iCloud Drive) Pleya gives its access back at the same moment.

### Fixed
- When Plex refuses to delete a film or show, the message no longer tells you to switch on
  Allow media deletion when that setting is already on. It names the setting as the cause only
  when it is off. With the setting on it points at what usually blocks a delete: folder
  permissions or a drive that is not available on the server. When Pleya cannot read the
  setting, it mentions both.

### Notes
- With a cloud model, memories leave the device: the ones that match your question go along
  with it, and to write the overview Big P sends the memories of this profile.
- On a children's profile Big P uses no memory. You can still open the screen there to view
  and clear what was stored.
- Big P does not keep children's ages or a language preference in its memory; those stay under
  Children's profile and Language & subtitles. A memory is one sentence of at most 200
  characters, and a profile holds at most 200 of them.
- With the memory switched off Big P remembers nothing and uses nothing. What was stored stays
  until you clear it.
- The new delete message does not make Plex delete anything it refused before. If your server
  still refuses with the setting on, the cause is on the server.
- Trakt for Big P is not switched on in this build, so there is no Trakt sign-in to test yet.

### Worth checking
- Nothing in this build has been checked on an iPhone or iPad yet. The memory is covered by
  automated tests and runs in the simulator; the overview Big P writes has not been run against
  a real language model.
- Big P: type "remember that I do not like horror". Big P should answer "Remembered: I do not
  like horror." Then start a new conversation and ask "Do I like horror?". Big P should know. A
  memory only goes along when your question shares a word with it, so "a film for tonight" will
  not bring this one up.
- Mention something in passing, such as "we usually watch on Friday evening", and check whether
  Big P offers the card. Try both answers on it.
- Settings, Big P, Memory: check that the overview reads well. Ask something in the field at
  the bottom with the keyboard open, on a small iPhone if you have one, and check that nothing
  is cut off and every button can be reached.
- Open Manage memories (on an iPhone through the menu), add a memory by hand, edit one and
  delete one. Search for a word.
- Switch the memory off, start a new conversation, ask Big P what it remembers about you, and
  check that it knows nothing.
- Switch to another profile and check that its memory is empty.
- Send a video to Pleya by AirDrop, close the player, and check in the Files app, in Pleya's
  own folder, that no copy of it stays behind.
- Only if your Plex server is known to refuse deletes: as the server owner, long-press a film,
  choose Delete from server and read the message. Do not try this to find out. A delete that
  goes through removes the film and its files from the server for good.

## 2.8.1 · build 355 · 11 October 2026 · iPhone and iPad

<!-- commit: 9e7648a46a705bfcf4b8119346ec5bdd53178a3e -->

### New
- Pleya plays video files from the Files app. Pleya now shows up under Open in and in the share
  sheet for video files such as mkv, mp4, mov and avi, and picking it starts the file in the
  Pleya player. Pleya does not make itself the default app for these files. A file opened this
  way is not added to a library, and Pleya does not remember where you stopped or which audio
  and subtitle track you picked. You need to be signed in with a profile: on the sign-in screen
  the file waits and starts once you are in.

### Fixed
- When you ask Big P for one film or show, such as "that film with Tom Hanks about death row",
  it shows the card of that title only, not every film with the same actor.

### Notes
- Subtitle files that sit next to the video are not picked up when you open a single file,
  because iOS hands Pleya that one file only. Subtitles inside the file should work.
- Audio files are not part of this.
- Trakt for Big P is not switched on in this build, so there is no Trakt sign-in to test yet.

### Worth checking
- Nothing in this build has been checked on an iPhone or iPad yet. Opening a file is covered by
  automated tests and one start of the app in the simulator. That Pleya appears under Open in
  and that the file plays has not been checked on a device.
- Open a video from Files with Pleya closed, and again with Pleya already open. Both should
  start the player.
- Open a video that sits in iCloud Drive and is not downloaded yet. It should start after the
  download, without an error.
- Send an mkv file to the iPhone with AirDrop and open it in Pleya, then do it again with
  another file. Check under On My iPhone, Pleya, Inbox that only the last one is still there.
- Open a video while the profile chooser is on screen. Nothing should play until you picked a
  profile. Then switch profile and open a video again; it should still start.
- Start a film from your server, then open a video from Files. The file should replace the
  film, with no sound from the first one.
- Big P: ask for one film by description, such as "that film with Tom Hanks about death row",
  and check that only the card of that film shows.

## 2.8.1 · build 354 · 11 October 2026 · Mac

<!-- commit: 89455da4a55e0b43ddc80e66b1858dfbda5fdc16 -->

### Improved
- Your recommendations recognise a title you watched on one server when the same
  title sits on another server.

### Fixed
- Pleya Share stays on your local network. After a short Wi-Fi or hotspot hiccup a guest could
  end up on the internet relay, where the share looked online but nothing played. Pleya Share
  no longer uses that relay, so it reconnects over the local network. Sharing between two
  different networks is gone with it.

### Notes
- Big P is not part of the Mac build.
- Two things were already in earlier builds without a note. Home shows movies and shows added
  while the app stays open, and refreshes quietly when you return to Home after two minutes and
  every five minutes while it is on screen. Hidden libraries and library order sync over iCloud
  for Plex Home profiles: the first device to sync sets them for that profile on every device,
  so if you arranged a profile differently on purpose on one device, check it.

### Worth checking
- Nothing in this build has been checked on a Mac yet; the change is covered by automated tests.
- Pleya Share as the host: start sharing, join from an iPad on the same Wi-Fi with the QR code
  and play a film. This is the first sandboxed Mac build to be checked for it, so macOS may ask
  once for permission to use the local network.

## 2.8.1 · build 353 · 11 October 2026 · Apple TV

<!-- commit: 89455da4a55e0b43ddc80e66b1858dfbda5fdc16 -->

### New
- Big P on Apple TV can list the films that have been sitting unwatched in your library. It
  reads up to 100 films per kind, longest-waiting first, and shows the date each film was added.
  When there are more than it read it says "at least 100" instead of giving a total, and the
  cards under the answer are the films named in the text.
- Big P is switched on in the Apple TV build, as it is on iPhone and iPad. Before it can answer
  you pick a model provider in its settings.

### Improved
- Big P and your recommendations recognise a title you watched on one server when the same
  title sits on another server.

### Fixed
- Pleya Share stays on your local network. After a short Wi-Fi or hotspot hiccup a guest could
  end up on the internet relay, where the share looked online but nothing played. Pleya Share
  no longer uses that relay, so it reconnects over the local network. Sharing between two
  different networks is gone with it.

### Notes
- Several things were already in earlier builds without a note. The context menu shows a line
  under the title with genre, runtime, sources and remaining time, the Resume row shows how
  much time is left, and every row has an icon. Live TV sits inside the same one-bar navigation
  as the rest of the app, the guide is denser with five channel rows, and a detail bar under it
  shows what is focused. Season selector labels and the row of extras on a series or movie page
  are laid out consistently. The top bar, player panel and search field can be glass, with a
  switch in Appearance that is off by default.
- Home shows movies and shows added while the app stays open, and refreshes quietly when you
  return to Home after two minutes and every five minutes while it is on screen. Hidden
  libraries and library order sync over iCloud for Plex Home profiles: the first device to sync
  sets them for that profile on every device, so if you arranged a profile differently on
  purpose on one device, check it.

### Worth checking
- Nothing in this build has been checked on an Apple TV yet; the changes are covered by
  automated tests and, for Big P, by one run of two language models against a test library.
- Big P: pick a model provider, then ask "Which films have been sitting unwatched in my library
  for a long time?". Check that the oldest additions come first and that the dates match the
  cards.
- Pleya Share as a guest: join a host on the same Wi-Fi or on a phone hotspot, browse its
  library and play a film. Nothing should ask for an internet connection.

## 2.8.1 · build 352 · 11 October 2026 · iPhone and iPad

<!-- commit: 19ad7e38779a8d5027e48997d295b0c9bf644335 -->

### New
- Ask Big P which films have been sitting unwatched in your library. It reads up to 100 films
  per kind, longest-waiting first, and shows the date each film was added. When there are more
  than it read it says "at least 100" instead of giving a total, and the cards under the answer
  are the films named in the text.

### Improved
- Big P and your recommendations recognise a title you watched on one server when the same
  title sits on another server.

### Fixed
- Pleya Share stays on your local network. After a short Wi-Fi or hotspot hiccup a guest could
  end up on the internet relay, where the share looked online but nothing played. Pleya Share
  no longer uses that relay, so it reconnects over the local network or Wi-Fi Aware. Sharing
  between two different networks is gone with it.
- "Which films have I not watched?" no longer gets twelve personal tips as its answer. A tip
  you ask for still comes from your own history.

### Notes
- Three things from late September were already in builds 348 and 350 without a note. Home
  shows movies and shows added while the app stays open, and refreshes quietly when you return
  to Home after two minutes and every five minutes while it is on screen. The tab bar, player
  controls and movie page on iPhone can be glass, with a switch in Appearance that is off by
  default and does not apply on iPad. Hidden libraries and library order sync over iCloud for
  Plex Home profiles: the first device to sync sets them for that profile on every device, so
  if you arranged a profile differently on purpose on one device, check it.

### Worth checking
- Nothing in this build has been checked on an iPhone or iPad yet; the changes are covered by
  automated tests and, for Big P, by one run of two language models against a test library.
- Pleya Share on a trip: put the host iPhone on its own hotspot, join with an iPad, pair with
  the QR code, play a film and seek. Lock the iPhone and check that the iPad keeps playing.
  Note Pleya's figure under Settings, Mobile Data on the iPhone before the trip and again
  after a whole film. It should have grown by a few megabytes at most, not by the size of the
  film.
- Pleya Share after a break: turn the iPad's Wi-Fi off and on during playback and check that
  it reconnects to the iPhone without a message about an internet connection.
- Big P: ask "Which films have been sitting unwatched in my library for a long time?" and check
  that the oldest additions come first, that the dates match the cards and that no film you
  watched elsewhere is listed.

## 2.8.1 · build 351 · 11 October 2026 · Apple TV

<!-- commit: 584f1e38302fbd944019a55f66b7521203f08ce7 -->

### New
- Ask Big P what was added to your libraries. It answers for the period you name, such as this
  week, up to a month back, and shows the date each title was added. A local folder has no such
  date. The cards under the answer are the same titles as the list in the text.
- When you ask Big P what was watched without saying by whom, such as "What was watched this
  week?", it asks whether you mean yourself, the others or everyone. The choices appear as
  buttons under the question.
- A question about you and the others in one sentence, such as what you watched and what the
  rest watched, is answered as two separate questions.

### Fixed
- Menu on All requests and My requests takes you back to Requests. The remote could not leave
  that page. With the filter panel open, the first press closes the panel and the next one
  closes the page.
- "Request in 4K" on a title page shows only when the requests server has a default 4K
  instance. This corrects the gap noted in the previous build.
- A request sent without choosing a server can only go out when the requests server has a
  default instance for that quality. Without one the button is off and the form says "No default
  server for this quality". When the list of servers cannot be read, HD stays open and 4K is
  closed. This is stricter than the requests server itself.
- Messages in the request form stay in view and take only the room they need.
- "My requests" in the request form shows only when the earlier request is your own.
- Picking "All seasons" in the request form no longer renumbers the list of seasons.
- Search in Discover no longer shows a page of an earlier search twice when you search for the
  same text again.
- A start from the version menu together with an ordinary start of the same title, such as a
  double press, no longer opens the player twice.
- Big P keeps to the kind you ask for. Ask for films and you get films, ask for series and you
  get series. Asked which films are playing right now, it lists active streams of that kind only
  and says how many it left out because their kind is unknown.
- "Family" or "household" in a request for something to watch together no longer quietly
  means only you.
- When your access to a library changes while Big P is looking something up, it does not show
  that result.
- The focus ring stays visible on a light background, and buttons that are not focused stay
  readable while another one has the focus.
- The dialog for picking an option, such as a version or a sort order, has the same proportions
  as the other panels on Apple TV.

### Worth checking
- Passed in the Apple TV simulator: Menu on All requests, and the request form for an account
  that may request but not manage. The other items are covered by automated tests only. Nothing
  in this build has been checked on an Apple TV yet.
- Requests: open All requests or My requests and press Menu on a card. You should be back on
  Requests with the inbox button focused.
- Request form: open a title with an account that may request but not manage. Check that the
  4K switch is there only when the requests server has a default 4K instance, and that you can
  reach the button with the remote.
- This build was made with Big P switched on. That has not been confirmed on a device, so
  please check that you can open it on your Apple TV.

## 2.8.1 · build 350 · 11 October 2026 · iPhone and iPad

<!-- commit: 584f1e38302fbd944019a55f66b7521203f08ce7 -->

### New
- Ask Big P what was added to your libraries. It answers for the period you name, such as this
  week, up to a month back, and shows the date each title was added. A local folder has no such
  date. The cards under the answer are the same titles as the list in the text.
- When you ask Big P what was watched without saying by whom, such as "What was watched this
  week?", it asks whether you mean yourself, the others or everyone. The choices appear as
  buttons under the question.
- A question about you and the others in one sentence, such as what you watched and what the
  rest watched, is answered as two separate questions.

### Fixed
- "Request in 4K" on a title page shows only when the requests server has a default 4K
  instance. This corrects the gap noted in the previous build.
- A request sent without choosing a server can only go out when the requests server has a
  default instance for that quality. Without one the button is off and the form says "No default
  server for this quality". When the list of servers cannot be read, HD stays open and 4K is
  closed. This is stricter than the requests server itself.
- Messages in the request form stay in view and take only the room they need, also on a small
  screen with large text.
- "My requests" in the request form shows only when the earlier request is your own.
- Picking "All seasons" in the request form no longer renumbers the list of seasons.
- Search in Discover no longer shows a page of an earlier search twice when you search for the
  same text again.
- A start from the version menu together with an ordinary start of the same title, such as a
  double press, no longer opens the player twice.
- Big P keeps to the kind you ask for. Ask for films and you get films, ask for series and you
  get series. Asked which films are playing right now, it lists active streams of that kind only
  and says how many it left out because their kind is unknown.
- "Family" or "household" in a request for something to watch together no longer quietly
  means only you.
- When your access to a library changes while Big P is looking something up, it does not show
  that result.
- Big P's confirmation card stays inside the conversation with the keyboard up on a small
  iPhone.
- On iPad the header of a film or series page no longer grows past a fixed height, and the
  spacing between posters in a grid stays the same at every window size.

### Worth checking
- Nothing in this build has been checked on an iPhone or iPad yet. The request form was checked
  in the Apple TV simulator only; everything else is covered by automated tests.
- Request form: open a title with an account that may request but not manage. Check that the
  4K switch is there only when the requests server has a default 4K instance, and that HD can
  be sent.
- Big P on a small iPhone: ask for something Big P has to confirm and keep the keyboard up.
  Cancel and Create should both be fully visible.
- Big P: ask "What was watched this week?" and check that it asks whether you mean yourself,
  the others or everyone. This needs an account that can see what the household watched, and
  it does not happen on a kids profile.

## 2.8.1 · build 349 · 10 October 2026 · Apple TV

<!-- commit: 5a31f6c8d60f77c7c2d4391c812c8c2a88ea83ac -->

### New
- A title page in Requests can now offer "Request in 4K" next to the actions that were already
  there. It shows when your account may request 4K, the title has no 4K copy or 4K request yet,
  and the requests server has a 4K instance. The form opens with 4K selected.

### Fixed
- A film you already have in HD can be requested in 4K. The request form used to stay closed
  for a film that was available, requested or processing in HD. When the quality you picked
  cannot be requested the form says why, and when it was requested before you get "My requests"
  in place of a button that could not send anything.
- Search asks the requests server only for a query you chose. That is a submitted search, an
  entry from your search history, or moving down from the keyboard to the results. Typing alone
  no longer triggers it, and a profile switch or an emptied field drops the chosen query.
- Search in Discover keeps loading further results after a profile switch or a new search term.
- Losing the right to manage requests while the Scope panel is open closes that panel. Focus
  moves to the Status row.
- Big P no longer leaves a film out of its suggestions because you watched something else with
  the same title. A watched Dune from 1984 used to hide Dune from 2021, and a watched series
  used to hide a film of the same name.

### Notes
- Known in this build: "Request in 4K" also shows when the 4K instance is not the default one
  on the requests server. Such a request is created and goes nowhere after approval. The
  request form has the same gap, for 4K and for HD: a request sent without choosing a server
  goes nowhere when the requests server has no default instance for that quality. A correction
  follows in a later build.
- Known in this build: a start from the version menu together with an ordinary start of the
  same title, such as a double press, can still open the player twice. A correction follows in
  a later build.

### Worth checking
- Passed in the Apple TV simulator: "Request in 4K" being there when it should and absent when
  it should not, and moving down from the keyboard to the search results. The other items are
  covered by automated tests only. Nothing in this build has been checked on an Apple TV yet.
- Request in 4K: open a film you have in HD with an account that may request 4K. Check that
  the action is there, that you can reach it with the remote, and that the form opens on 4K.
- Search: type a title and watch the requests row. It should fill after you submit or move down
  to the results, not while you type.
- This build was made with Big P switched on. That has not been confirmed on a device, so
  please check that you can open it on your Apple TV.

## 2.8.1 · build 348 · 10 October 2026 · iPhone and iPad

<!-- commit: 5a31f6c8d60f77c7c2d4391c812c8c2a88ea83ac -->

### New
- A title page in Requests can now offer "Request in 4K" next to the actions that were already
  there. It shows when your account may request 4K, the title has no 4K copy or 4K request yet,
  and the requests server has a 4K instance. The form opens with 4K selected.

### Fixed
- A film you already have in HD can be requested in 4K. The request form used to stay closed
  for a film that was available, requested or processing in HD. When the quality you picked
  cannot be requested the form says why, and when it was requested before you get "My requests"
  in place of a button that could not send anything.
- Search in Discover keeps loading further results after a profile switch or a new search term.
- Big P no longer leaves a film out of its suggestions because you watched something else with
  the same title. A watched Dune from 1984 used to hide Dune from 2021, and a watched series
  used to hide a film of the same name.

### Notes
- Known in this build: "Request in 4K" also shows when the 4K instance is not the default one
  on the requests server. Such a request is created and goes nowhere after approval. The
  request form has the same gap, for 4K and for HD: a request sent without choosing a server
  goes nowhere when the requests server has no default instance for that quality. A correction
  follows in a later build.
- Known in this build: a start from the version menu together with an ordinary start of the
  same title, such as a double press, can still open the player twice. A correction follows in
  a later build.
- Known in this build: Big P's confirmation card can still run below the edge on a small
  iPhone with the keyboard up. In the iPhone SE simulator Cancel and Create stick out about
  4 points on the card with a password field. Not fixed in this build.

### Worth checking
- Passed in the iPhone simulator: "Request in 4K" being there and the form opening on 4K. The
  other items are covered by automated tests only. Nothing in this build has been checked on
  an iPhone or iPad yet.
- Request in 4K: open a film you have in HD with an account that may request 4K. Check that
  the action is there and that the form opens on 4K.
- Big P on a small iPhone: ask for something Big P has to confirm, keep the keyboard up, and
  report how far the card runs below the edge on your device. Keyboard height and safe area
  differ per device.
- Big P suggestions: if you watched an older film that shares its title with a newer one, ask
  for the newer one and check that it shows up.

## 2.8.1 · build 347 · 9 October 2026 · Apple TV

<!-- commit: 055844ce11d2ee43a087a32639b62d464cb6d25b -->

### Fixed
- Big P writes a name such as Spider-Man with a hyphen when its answer joined the two parts
  with a long dash.
- Big P answers a short story question that names no title, such as "what about him", without
  the earlier conversation. The spoiler filter cannot see a question like that, so the earlier
  conversation could carry a spoiler into the answer.

### Worth checking
- This build was made with Big P switched on. That has not been confirmed on a device, so
  please check that you can open it on your Apple TV.
- Still to be checked on an Apple TV: both fixes. They are covered by automated tests only.

## 2.8.1 · build 346 · 9 October 2026 · iPhone and iPad

<!-- commit: 055844ce11d2ee43a087a32639b62d464cb6d25b -->

### Fixed
- Big P writes a name such as Spider-Man with a hyphen when its answer joined the two parts
  with a long dash.
- Big P answers a short story question that names no title, such as "what about him", without
  the earlier conversation. The spoiler filter cannot see a question like that, so the earlier
  conversation could carry a spoiler into the answer.

### Worth checking
- Ask Big P about a title with a hyphen in its name and read how the name is written.
- Talk with Big P about a series you have not finished, then ask a short follow-up without the
  title in it. The answer should not give away what happens later.
- Still to be checked on an iPhone or iPad: both fixes. They are covered by automated tests
  only.

## 2.8.1 · build 345 · 8 October 2026 · iOS

<!-- commit: 1358eb0fa7af29f65c3ef8d4853cf048c0028435 -->

### Fixed
- Big P is enabled again in the iOS TestFlight build. The release lane now includes its rollout flag by default.

### Worth checking
- Open My Pleya and confirm that Big P is available with your existing profile. Check an ordinary question and returning to your content.
- This corrects the release configuration of build 344; physical iPhone acceptance remains open.

## 2.8.1 · build 344 · 8 October 2026

<!-- commit: b392a2e82f8f67e415e51e6c5434f53a98e8f351 -->

### Improved
- Search and discovery distinguish titles you can watch from titles you can request.
- Requests show clearer statuses, filters and recovery after actions. Managers can edit season selections and access the actions allowed by their role.
- Apple TV server tiles open connection information. Disconnect and remove remain separate, confirmed actions.

### Fixed
- Starting playback shows progress immediately and prevents a second start while the first is preparing.
- Request forms preserve existing server options and handle uncertain saves without reporting a false success.
- Changing request-service credentials clears the previous connection test before saving.
- Live TV schedule labels follow the selected language. Shared-session screens prioritise the available positive action.

### Worth checking
- This is an internal test build. Please check playback and resume on Apple TV, request management with your server and account permissions, and returning to the same item after an action.
- Physical Apple TV acceptance, real-server coverage and the complete Requests design matrix remain open. Passing simulator journeys cover selected states only.

## 2.8.0 · build 298 · 24 September 2026 · Apple TV

<!-- commit: 53e2704a -->

### Improved

- **Search on Apple TV has a new field.** It is narrower, starts on the same edge as the
  results below it, and shows the result count in the middle. The hint text stays on one line.
- **The season selector on a series page now sits on the "Episodes" heading line**, next to
  the count of episodes and how many you have watched. The seasons are filled pills with the
  active one in white, and the row steps aside when you move to the cast or extras below.
- **The Appearance settings page has clearer focus movement.** Left from any row returns to the
  active category, and right from a category opens it with the first row selected.

### Fixed

- **Reconnecting a server for the profile you are already using no longer throws you back to
  the start of My Pleya.** The section you had open stays open. It only closes when the server
  behind it (Seerr or Tautulli) went away.
- **The profile button now opens the "Who's watching?" screen** instead of the plain profile
  list. Menu closes it and returns to the button. Managing profiles still opens the list.
- **Full durations now have a space between number and unit**, for example "5 minutes" in the
  sleep timer.

## 2.8.0 · build 296 · 24 September 2026 · iPhone, iPad and Mac

<!-- commit: 5b937630 -->

### Fixed

- **Signing in with Plex from your own Home profile no longer lands on an empty "Nothing to
  borrow yet" page.** The app now recognizes when the target profile already has that Plex
  account, through its own Home profile or a saved connection, and reconnects it directly
  instead of routing through the borrow step.
- **The collapsed sidebar on Mac now fades out the server name and arrow next to a server
  icon**, the same way every other row already does when the sidebar is collapsed, instead of
  leaving clipped text behind.

## 2.8.0 · build 297 · 24 September 2026 · Apple TV

<!-- commit: 5b937630 -->

### Fixed

- **Signing in with Plex from your own Home profile no longer lands on an empty "Nothing to
  borrow yet" page.** The app now recognizes when the target profile already has that Plex
  account, through its own Home profile or a saved connection, and reconnects it directly
  instead of routing through the borrow step.

### Notes

- The collapsed-sidebar fix in build 296 is for the Mac and iPad rail; Apple TV does not use
  that layout.

## 2.8.0 · build 295 · 24 September 2026 · iPhone and iPad

<!-- commit: 81b8be59 -->

### Improved

- **Watchlist filters now open in one sheet**, so you can choose the type and availability together.
- **Marking a title watched while its server is offline updates the screen immediately** and queues the change for that server.

### Fixed

- **A 4K request now picks a matching Overseerr server** instead of retaining the standard-quality server and its profile.
- **Audio and subtitle language choices you set yourself stay saved**, even if server profile data arrives later.

### Worth checking

- On iPhone or iPad, filter the Watchlist, mark a title watched while one server is unavailable,
  and switch a request between standard and 4K quality if your account supports it.

### Notes

- This iOS build includes shared reliability fixes. The latest Home hero and settings redesign
  in build 294 is for Apple TV; the iPhone and iPad layout has not been changed to match it.

## 2.8.0 · build 294 · 23 September 2026 · Apple TV

<!-- commit: 3e46c035 -->

### New

- **Home can feature up to twelve recent films**, and each hero title shows whether it is
  unwatched, in progress (with a percentage), or watched.
- **Collections and Playlists have their own entries in My Pleya** where the connected Plex or
  Jellyfin server provides them. Each overview keeps its source visible.

### Improved

- **Appearance settings are grouped into four TV-friendly categories** while keeping the
  existing options and saved preferences.
- **Home layout makes similar recent rows easier to tell apart** by naming the media type and
  keeps their existing ordering and visibility controls.
- **Add Connection shows all six existing routes in a two-column TV picker** with remote focus
  and a clear way back to Servers.

### Worth checking

- On Apple TV, move through the Home hero with the remote and compare unwatched, in-progress,
  and watched titles. Check that Play, Resume, and Details stay reachable.
- Open Collections, Playlists, Appearance, Home layout, and Add Connection from My Pleya; use
  Back to confirm focus returns to the tile you came from.

### Notes

- This build is for Apple TV. The connection forms and other remaining windows are still being
  redesigned; their existing routes and actions remain available.

## 2.8.0 · build 282 · 16 September 2026

<!-- commit: 69da51d -->

### New

- **Collections open in the same redesigned look as the rest of the catalog on Apple TV**, with
  the same hero artwork, cards, and grid you already browse the rest of your library in.
- **An actor or crew member's page on Apple TV now matches the new design**, with a circular
  photo at the top and their other titles laid out as browsable cards below.
- **The Apple TV player shows resolution, codec, and audio and subtitle language under the
  title**, along with whether it is playing directly or transcoding.
- **Apple TV Home works again when the server is unreachable**, showing the servers this device
  knows about with a status for each, a way to reconnect, and a path into Settings.

### Fixed

- **The on-screen keyboard on Apple TV could leave Select dead across the whole app** until you
  force-quit and reopened it.
- **Typing on the Apple TV keyboard and pressing Select right after could get eaten** instead of
  submitting what you typed.
- **A double press on Apple TV could close a menu or panel you had just opened.**

## 2.8.0 · build 280 · 14 September 2026

<!-- commit: 4364327 -->

### New

- **Film and series detail pages get a top-to-bottom redesign on Apple TV.** They always open
  full screen, a season's episodes sit in a single scrollable rail with your place on the
  current season remembered when you switch, and a long cast or extras row no longer runs into
  the fixed information band above it.
- **The player's info panel on Apple TV is now the one place for audio, subtitles, and
  quality**, redesigned to match the rest of the app. Each source line shows which backend it
  plays from. Rating a title needs a press to open the row before left and right can change the
  score, so a stray remote press can no longer change a rating by accident.
- **A single context menu on Apple TV poster tiles** now covers resume, play from the
  beginning, jump to the info page, and switching source, with the poster shown at the top of
  the menu.
- **Libraries doubles as source management on Apple TV**: manage your Plex, Jellyfin, and Pleya
  Server connections from the same screen you already browse them in.
- **Watchlist, Requests, and Search on Apple TV use the same catalog layout as the rest of the
  app**, filters included. Search keeps its results heading on screen instead of losing it while
  you scroll, and a request keeps showing its real status from Seerr or Overseerr.
- **Activity on Apple TV shows what is actually playing right now**, and only appears for
  accounts allowed to see it.
- **Audio loudness is measured and matched across titles and sources**, on Apple TV and Android,
  so volume no longer jumps between an old film mixed quietly and a new episode mixed loud.
- **iPhone gets the same unified Home, catalog, and detail redesign Apple TV already had.**
  Films and Series are landing pages of their own, with a dedicated "all films" / "all series"
  catalog behind the "›" button and its own filter and sort sheet.
- **Custom rows on Home**: save any filter you can build (a genre, a studio, anything else) as
  its own row, and reorder your rows without leaving Home. A row now survives exporting and
  reimporting your settings.
- **A title available on more than one of your servers now shows once**, with the source you
  last watched it from remembered, and marking it watched applies to every source it exists on,
  not only the one you played.
- **Search on iPhone has dedicated sections for films, series, and people**, matching the
  redesigned catalog.
- My Pleya and Settings are reorganized on iPhone to match the new design.

### Improved

- Home and the catalog landing screens share one underlying layout instead of separate copies,
  so scrolling and rows behave the same way everywhere.
- The hero banner on mobile Home no longer keeps auto-scrolling while you are reading it.
- Catalog tiles use the same code as the rest of the catalog, so filters and sorting stay
  consistent between screens.

### Fixed

- Marking a title as played no longer credits a source you never actually watched it from.
- Tapping an already-selected filter chip on Home switches back to the default view instead of
  doing nothing.
- "Play on [server name]" is translated instead of always showing in English.
- Search remembers which tab you searched from when you come back to it.
- The down button on the player panel no longer falls out of the remote's focus order, and the
  panel asks for its own redraw when it moves focus instead of waiting on something else to.
- A new custom Home row no longer lands at the bottom the moment you have ever reordered rows,
  and a source change made while a row is still loading no longer gets lost.
- A slow library now gets a fair chance to load into a custom row instead of being silently
  skipped, and a Plex server that fails to parse is logged instead of disappearing without a
  trace.
- An empty Home screen no longer blocks access to your own custom rows, and the selection ring
  no longer lingers on a row you just deleted.
- The catalog grid keeps its focus ring after scrolling, and the filter sidebar stays reachable
  after picking a sort order.
- An empty catalog leaves the remote on a control you can actually use, and stepping left out of
  the filter rail no longer jumps you to the wrong catalog.
- Offline mode on Apple TV drops its dead navigation tabs and offers to reconnect once you are
  back online.

## 2.8.0 · build 262 · 5 September 2026

<!-- commit: 06b2cc0 -->

### Notes

- The same Apple TV build as 260, with the release notes below it. Build 261 sits between the two
  and is not this app: it is the code of build 245, rebuilt so a tester who had ended up on an
  Apple TV build they were not meant to see could be moved back to what they already knew. It
  went to one tester group and to nobody else.

## 2.8.0 · build 261 · 5 September 2026

<!-- commit: 55035a2 -->

### Notes

- Build 245 rebuilt under a new number, for one tester group. No code changed between the two, so
  there is nothing here that build 245 did not already have.

## 2.8.0 · build 260 · 5 September 2026

<!-- commit: 72227db -->

### New

- **The Apple TV home screen is a billboard with a feed under it.** The navigation moved to a
  horizontal bar across the top, so nothing takes width away from the artwork. A featured film
  fills the frame, and the first row peeks up from the bottom edge to say the page continues.
  Walking through the rows no longer pushes the billboard around.
- **My Pleya is a destination of its own.** Watchlist, requests, libraries, servers, settings,
  logs, watch together and about sit on one page frame instead of behind a sidebar.
- **Films and Series have their own landing pages, with a catalog behind them.** A title that
  lives on more than one of your servers appears once. Pressing play asks which source to use
  only when that choice makes a difference.
- **Language and subtitles can be set per series.** A show you watch subtitled stays subtitled,
  including the episodes you have not opened yet, and a change offers to apply to the whole
  series rather than to the episode in front of you.

### Improved

- **"Recently released" on the home screen means the last 90 days.** It had no lower bound at
  all, so a library that had just been filled with older films put a 1998 title under a heading
  promising the opposite.
- **The player overlay keeps its distance from the left edge.** Title, season and episode, and
  the timeline sat against the very edge of the picture, which is where a television crops.
- **Artwork is requested at the resolution of the screen it lands on.** The detail backdrop was
  being enlarged from a smaller image.

### Fixed

- **One press on the remote ring is one step.** A press was arriving twice, so the top bar
  skipped a tab and a step down skipped a row. A press on the ring is a touch and a press at the
  same time, and tvOS reports those over two separate paths.
- **Coming back to the home screen after playing something shows the artwork again.** The
  buttons of the billboard could take the remote while the picture itself had scrolled off the
  top, which left two buttons floating over the navigation bar with nothing behind them.
- **Up from the first row brings the billboard back into view**, rather than only back into the
  focus order.
- **A vertical step arrives in the column it left from**, and the last tile of a row has room to
  expand into instead of running off the page.
- **Leaving the player gives you the library back straight away.** Closing a title used to wait
  for the server to confirm where you stopped, and on a slow or unreachable connection that was
  several seconds of black screen. The position is written in the background now, and if it does
  not reach the server it is kept on the device and sent with the next sync.
- **Playback keeps reporting to Plex after the app has been in the background.** Coming back to
  Pleya on Apple TV could close the reporting session for good: nothing showed in Plex or
  Tautulli for the rest of the film, and the resume position stayed frozen at the moment you put
  the app away. Coming back opens a fresh session, and the position you actually stopped at is
  written.
- **"Now playing" in the sidebar can be reached with a remote.** It was drawn but skipped by
  D-pad navigation, so on Apple TV you could see it and never select it.
- **Sending a log no longer runs into the same refusal again and again.** The relay accepts one
  upload per minute. A second press inside that minute now says how much of the minute is left
  instead of firing another request that comes back refused.
- Overlays and context menus stay inside the area a television actually shows.
- The top row of the catalog no longer touches the safe top edge, and the header actions stay
  reachable after stepping left out of the grid.
- A library that disappeared no longer leaves the Libraries page blank, and switching libraries
  quickly no longer lets a slow one overwrite the choice you just made.
- The back button is gone from surfaces a remote could never reach it on.

### Worth checking

This build is the Apple TV redesign, so it is the remote that needs the mileage rather than the
screenshots. Four things in particular:

1. Walk the top bar left and right, landing on Home included. Every press should move exactly
   one tab.
2. Menu on Home should leave the app. Menu anywhere else, a My Pleya section included, should
   stay in it.
3. Scroll the home screen down, open a title, play it, and come back with Menu. The billboard
   should be on screen, not two buttons over the navigation bar.
4. Look at what the home billboard offers. Films released in the last three months, nothing
   older.

### Notes

- iOS and macOS are unchanged in this build. Everything above is Apple TV.
- Build 259 was withdrawn and this one replaces it, with the same code behind it. 259 took the
  number of a build that had been installed straight from Xcode earlier that day and never
  reached TestFlight, which left two different builds wearing one number. It was expired to end
  that, and expiring cannot be undone.

## 2.8.0 · build 242 · 23 August 2026

<!-- commit: aa74004 -->

### New

- **A "Maximum Resolution" setting for playback.** Under Settings → Playback → Maximum
  Resolution, you can cap what the app asks a server for, even when the file itself is larger.
  Useful on a connection where 4K would be more than the link should carry.
- **A Pleya Server can be disconnected from Settings → Connections.** It had no entry there at
  all before; removing one meant going two screens deeper into a profile's management screen,
  and if the session there had expired, that screen only offered to sign back in.

### Improved

- **Jellyfin now plays TrueHD audio tracks directly instead of transcoding them**, on desktop,
  iPhone, iPad and Apple TV. Nothing about the video or the audio changes: the app simply stops
  asking the server to re-encode a track it could already decode itself.

### Fixed

- **A "Session expired" banner that kept coming back after every restart is gone.** Reconnecting
  cleared it once, but the very next launch showed it again, with re-entering the server address
  from scratch as the only way out. A session that was not actually dead now recovers on its own.
- **Disconnecting a Pleya Server now removes it for good.** It could keep the connection around
  behind the scenes, so a stale reconnect banner came back, sometimes only after restarting the
  app.
- **The sidebar no longer gets stuck open with nothing selected.** It could happen when the row
  you were focused on, such as the reconnect prompt or "Now watching", disappeared on its own
  while you were on it.

## 2.8.0 · build 240 · 21 August 2026

<!-- commit: 6f28619 -->

### New

- **Recommendations can start from what you watched before you had Pleya.** The taste engine
  only ever learned from what you played in Pleya itself, so a server you had used for years
  through other clients still left you with an empty profile. If that server is monitored by
  Tautulli, you can connect it and import that history into the same engine. It reads your own
  watch history only, and the profile it builds stays on your device.

### Improved

- **The home billboard no longer crops its artwork.** It is drawn in two layers: a blurred,
  darkened copy fills the canvas and the artwork itself sits on top in its own shape, so nothing
  is cut off and no bare panel shows around it. Both layers come from one image, so this costs
  no second download. On iPhone the artwork clears the Dynamic Island and runs the full width of
  the screen. On iPad in portrait the title is drawn at the size that screen deserves instead of
  at phone size.
- **Settings changed on another device now show up while the app is open.** Hiding a library or
  reordering your libraries on your Mac reaches the Apple TV without restarting it. The same
  happens after importing a settings file or resetting settings.
- **Coming back to Pleya checks for settings changed elsewhere.** A device that was asleep or in
  the background no longer waits for the next launch to catch up.
- **Switching profile loads that profile's own settings.** Each profile has had its own place in
  iCloud since the previous build; now switching also fetches it.
- **The iCloud switch says what the sync is doing.** One line under it: syncing, when something
  was last sent, whether iCloud has run out of room for settings, and whether a setting is too
  large to send. It says what this device sent, never what your other devices received, because
  iCloud does not report that.

### Fixed

- Resume no longer jumps backwards when the same title is open on two devices. A player left
  paused used to keep writing its own position over a device that was still watching.
- Jumping to a new position is saved right away instead of at the next ten-second update, so
  closing straight after a seek keeps the position you jumped to.
- Playing a downloaded file while online now resumes from whichever position is actually the
  most recent, rather than always preferring the one stored on this device.
- A position you jumped to during a network hiccup is no longer lost. It used to be dropped
  while the app was backing off from a failed update, which left the server on the position
  from before the jump until playback happened to continue.
- Turning a setting off on one device now turns it off on your other Apple devices too.
  Switching something on already travelled; switching it off did not.
- Hidden libraries could come back on your other devices. A list that only held local folders
  was read as empty by the sync and removed from iCloud, which put the libraries back on every
  device that read it afterwards.
- Signing out of iCloud while Pleya is open is noticed right away. Settings sync used to keep
  reporting itself as healthy while nothing was actually being sent.
- Importing history from Tautulli brought in nothing at all, or counted episodes twice. Every
  row was checked against a value that names the player rather than the server, so on a real
  server each one was skipped and the import quietly did nothing. Episodes you had also watched
  in Pleya were looked up under the wrong key and came in a second time.
- A saved Tautulli connection stayed idle after a cold start. Discover finished before the
  stored connection had been read, concluded nothing was connected, and did not ask again until
  the next launch.
- Importing history could reach beyond your own account. A profile without admin rights was
  handed the full connection record, key included, and could name whose history to fetch. On a
  shared server that meant one profile could be pointed at another person's viewing. The import
  now decides that itself, and the key never leaves the integration.
- The home screen hero prefers a wide backdrop again on narrow phones. Square art is used only
  when a title has no backdrop at all, where it used to be blown up to fill the box with the
  clear logo drawn on top of it.

### Notes

- **Settings that describe a device now stay on that device.** Volume, download folder,
  hardware decoding, HDR and the last used remote-control address were being copied between
  your Apple devices, where they either meant nothing or were plainly wrong. They are yours
  per device from now on. Everything that is a genuine preference, like subtitle appearance,
  theme and playback behaviour, keeps syncing as before.
- **TestFlight builds carry these notes themselves now.** Attaching a build fills its "What to
  Test" from this file, and the App Store version page gets the same text, so you do not have to
  open the site to see what a build changed.

## 2.8.0 · build 234 · 20 August 2026

<!-- commit: cdeda9c -->

### Improved

- **Error and status messages are easier to read, and the important ones now offer a way to
  act on them.** They used to be plain text on a flat red or green bar, which fell short of
  comfortable reading in the dark theme. They now match the rest of the app's cards, stay
  readable in dark, OLED and light, and a failed action can carry a Retry button right on the
  message instead of leaving you to find one elsewhere. A repeated failure, like a server that
  keeps timing out, now folds into a single message with a counter instead of stacking a new
  one on screen every time.

### Fixed

- **The home screen's hero image no longer crops out the sides on narrower phones.** The app
  was asking the server for a wide picture even when the artwork itself is a tall poster or a
  square, so the server centred and cropped it to fit, cutting off whatever sat at the edges.
  It now asks for the image in its own shape, so the full picture shows.

### Notes

- **Twenty translated error messages had a gap where the underlying, untranslated text used to
  leak in.** That gap is gone across all fifteen supported languages, so a network or login
  failure always shows in your own language now.

## 2.8.0 · build 233 · 19 August 2026

<!-- commit: a15a230 -->

### Fixed

- **A row opens the title you were looking at, not the one that took its place.** Rows reload
  while you are looking at them, and a reload can reorder or drop a card. Until now the app
  remembered a position, so a title that slid into that slot between the frame you saw and
  the moment you pressed was the one that opened. It now remembers the title itself. If that
  title has gone, the press opens nothing rather than the wrong thing, and the next press
  acts on the card you can see. This applies to phone, tablet and desktop rows; the Apple TV
  home rows use a different row and are covered by the next build.
- **Select could stop working on a row entirely.** When a row lost its **View All** card
  during a refresh, or gained a title while the cursor sat on that card, the row kept
  pointing at something that was no longer there. Pressing Select then did nothing at all, or
  opened the whole category instead of the poster under the cursor, until you moved left or
  right.
- **The filter line in Requests can be reached with the remote**, and pressing down from it
  while a search is running now reaches the results instead of doing nothing.

### Notes

- **Groundwork for the wrong-title reports on Apple TV.** Those reports could not be answered
  from a log, because nothing recorded which card a press resolved to or what happened to it
  on the way to the screen that opened. A press now leaves a single line covering that whole
  path, and an unusual one leaves a short timeline instead. Nothing about this changes what
  you see; it is there so the next report can be answered instead of guessed at.


## 2.8.0 · build 232 · 19 August 2026

<!-- commit: 38efe8a -->

### Fixed

- **Controls beside the sidebar respond again.** Moving a mouse or trackpad towards the rail
  handed it the whole strip up to its open width, so a control the page puts there, such as
  **Recommended** on a library page, opened the menu instead of doing its own job, and the
  menu then swallowed the click. The rail claims that strip only once you have actually
  entered over it, and gives it back as it closes. Everything the previous build fixed stays
  fixed: coming in over the rail and moving straight to a label still works, and a click
  aimed at the menu still cannot start the billboard.

### Worth checking

- The sidebar with a mouse or trackpad, both ways round. From the middle of the screen
  straight onto **Recommended** on a library page: it should switch tabs and the menu should
  stay shut. Then in over the rail and quickly on to a menu label without pausing: the menu
  should stay open and respond.
- The two checks from build 231 are still open: the request list with real titles and posters
  on a phone, and subtitle language on Apple TV while Plex is transcoding.

## 2.8.0 · build 231 · 19 August 2026

<!-- commit: 7c3d47e -->

### Fixed

- **Your subtitle and audio language is remembered when Plex transcodes.** Picking a language
  only stuck when the file played directly. As soon as Plex re-encoded, which it always does
  for burned-in or image-based subtitles and for anything streamed over the internet, the
  choice went straight to the server and Pleya never saw it. The next episode then started in
  whatever the server preferred, so you got a different language rather than no language,
  which made it easy to miss. The choice now also lands on the series itself, the way it
  already did on direct play. That is the only thing that can work when the subtitles are
  burned into the picture. Switching no longer waits for that to be written, and a failed
  write can no longer make the switch itself fail.
- **The quick buttons on a hover preview no longer black out the app.** Play, add and info on
  the preview that appears over a card opened their screen outside the profile you were in,
  leaving an error across the whole window. The plus also left the preview standing on top of
  the menu it had just opened, where it swallowed the clicks meant for that menu.
- **A click on the sidebar no longer starts whatever sits behind it.** The rail switches to
  its wide state at once while the width takes 200 ms to catch up, and in that gap a click
  aimed at a menu item could land on the billboard and start playing. The rail now owns the
  strip it is about to fill, from the first frame of opening until the last frame of closing.
  Tapping the billboard opens the title; the play button still plays.
- Filters, Sort and Group open in the middle of the window instead of in the corner you
  clicked them from. They used to open at the mouse, which is right for a context menu and
  for nothing else, so on a desktop window a panel of 700 by 400 ended up clamped against the
  right edge with most of the height unused.

### Improved

- Discover on Requests uses the same header as a library page: film and series as tabs, genre
  as an action beside them. It was a double row of outlined pills that took more room than the
  posters underneath, 92 pixels of it against 42 now.
- Choosing a type on Discover selects that type instead of falling back to All, and clearing a
  genre is a row in the panel rather than a second tap on the chip you just picked.

### Worth checking

Two things in this build are easier to break than to notice, so a look at them helps.

- Your list of requests, on a phone. Every row should carry the real title and poster, and the
  status beside it should agree with what Overseerr says. Then send one request with a
  different server, quality profile and root folder than the defaults: all three should arrive
  in Radarr or Sonarr exactly as you set them.
- Subtitle language on Apple TV, on a series Plex is transcoding rather than playing directly.
  Pick a language partway through an episode, then start the next one. It should open in the
  language you picked.

### Notes

Moving a mouse or trackpad towards the sidebar claims the strip beside it as soon as the
pointer arrives, so a control the page puts there, such as **Recommended** on a library page,
opens the menu instead of responding. Fixed in the next build; on this one, reach those
controls from further right or use the keyboard.

## 2.8.0 · build 228 · 18 August 2026

<!-- commit: 04f1411 -->

### New

- **Pick the quality profile and root folder when you request something.** The advanced
  options on a request only let you choose which Radarr or Sonarr server to send it to, so a
  profile you had set up yourself was out of reach. Both pickers open on whatever that server
  would have used anyway, and changing server clears them rather than carrying the previous
  server's choices over.

### Improved

- **Requests show what was actually requested.** The list used to head every row with
  "Movie" or "Show", above a grey placeholder, because the request itself carries only an id
  and an availability state. Pleya now resolves each title once and remembers it, so the real
  name, year and poster appear, with the kind and year on their own line underneath.
- Seasons on a request fit on one line. A run of consecutive seasons reads as a range, gaps
  stay visible rather than being smoothed into one, and a request spread over too many
  separate runs says how many there are.
- A request no longer shows "Available" next to "Completed". Where the two say different
  things, such as approved but only partly downloaded, both still appear.
- The filter tabs on Requests and on your watchlist keep their margin when you scroll them,
  and the active filter scrolls itself into view. The last chip is no longer faded out
  halfway through its own word.
- The search field on Requests has room for its sentence again instead of being pushed onto
  two lines by a button that repeated what the whole field already did.
- Your watchlist says what it is sorted by, on the button itself. It used to be in a tooltip,
  and tooltips never open on a touchscreen.

### Fixed

- **Sorting your watchlist no longer blanks the screen.** Choosing an order closed the app
  behind the sheet instead of the sheet, leaving nothing on screen and the sort unapplied.
  The same fault sat behind Request, Remove and Cancel on a watchlist title.
- **The audio priority setting responds again.** Choosing between even volume and original
  Dolby Atmos did save your choice, but the selected option looked exactly like the
  unselected one, so there was no way to tell. Every setting of that shape was affected.
- The skip intro button no longer appears on films. Films rarely carry a real intro marker,
  so the button was working off a chapter title and could sit there for minutes, returning
  every time you touched the screen. Skipping the credits is unchanged, on films as much as
  on episodes.
- A status label on a poster stays inside the poster instead of being cut off at its edge.
- Connecting to Tautulli says so when something other than Tautulli answers. Behind a login
  page or a reverse proxy the reply came back as a Tautulli error, which sent you looking in
  the wrong place.

## 2.8.0 · build 227 · 18 August 2026

<!-- commit: 68ad70d -->

### New

- **Who watched this, and who is watching now.** Connect a Tautulli server and a title shows
  who has seen it and how often, with a separate screen for the streams playing at this
  moment. Plex only, and only if you run the server yourself: a Tautulli key opens that
  server's entire admin API, so Pleya keeps it in the vault of the profile you added it to
  and leaves it out of settings export and iCloud sync.
- **Levelling the volume and taming loud effects are two switches now.** They used to be one
  setting with three positions, so softening the bangs late at night also flattened the rest
  of the film. An existing choice carries over to the new pair. While Dolby passthrough is
  running, levelling is not possible and the player says so instead of failing quietly.
- Pleya remembers your audio and subtitle language per title rather than per session, so the
  next episode starts the way you left the last one. On Apple devices that memory follows you
  over iCloud, and an optional switch writes the language onto the show in Plex so the
  official Plex apps pick it up too.
- On the Requests screen a row of posters expands into a full grid, so you can take it in at
  once instead of scrolling sideways.

### Improved

- Settings, tabs and requests follow one layout instead of three.
- The refresh button on the home screen shows that it is working, instead of looking like
  nothing happened.
- Library pages put the library name in the page header and the tabs and filters on one
  line. On Apple TV the artwork above them takes the room the row below leaves unused.
- On Apple TV everything is drawn a little smaller, at scale 1.85 instead of 2.00. A
  settings page fits six rows where five fitted before, and a poster row gains about a card.

### Fixed

- Posters on a phone. A composed list put four cards of roughly 85 points next to each
  other, which cut off nearly every title. That is three columns on a normal phone now, two
  on a small one, and a title may run to two lines without making its neighbours taller. A
  status label that does not fit shows its icon instead of clipping mid-word.
- Cards in a grid have real spacing again, in both directions. A focused card grew over the
  three pixels of padding that were separating it from its neighbour, and the caption came
  out of one ratio that left too little room for two lines of text in a narrow column. The
  caption follows the system text size, so a larger font makes the grid taller instead of
  cutting the year off.
- The first row of a grid no longer sits against the hairline under the heading.
- On Apple TV, the text over the artwork on Libraries ran into the heading of the first row.
- On Apple TV, a focused row in Settings was invisible. Navigating always worked; the
  highlight was painted over by the card behind it.
- iCloud sync is visible in Settings on Apple TV.
- The download location stays on the device you set it on, instead of following iCloud to
  another one.
- A settings page no longer shows a divider with nothing under it. Two playback options are
  Android only, and hiding them left their separator behind.
- Connecting Tautulli: the screen keeps the connection method you were using, and a rejected
  key says whether the token expired or the wrong method is selected. Both used to read as
  "token expired", which sent people off generating tokens they did not need.
- Secrets stay out of the log you can send in for support. Keys in web addresses and
  authorization headers are stripped before a line is written.
- An intro marker is only skipped automatically for an episode. In a film, a chapter called
  "Intro" was skipping real film.

## 2.8.0 · build 221 · 17 August 2026

<!-- commit: 2cb7ae8 -->

### Fixed

- Watchlist cards no longer overlap. On TV, the title of a playable card ran into the row
  below it and posters in the same row came out at different heights. The card was drawn
  32 pixels taller than the cell holding it, in both the Watchlist grid and the watchlist
  row on My Pleya.

### Improved

- On phones, My Pleya is the only personal entry point. The avatar menu in the top right of
  the home screen is gone there; Profiles, Settings and Sign out sit at the bottom of My
  Pleya instead, and the My Pleya tab now shows your actual profile picture. Desktop and
  Apple TV keep the header menu, because they never show a My Pleya tab.
- The two-person icon on the home screen is Watch Together and the phone icon is the
  Companion Remote. Neither one changed.

## 2.8.0 · build 220 · 16 August 2026

<!-- commit: dd75c69 -->

### New

- **Your watchlist, from both sides.** Titles you add to your Plex watchlist on your phone,
  and anything you favourite in Jellyfin, now show up in Pleya as one list. It has its own
  spot in the sidebar on desktop and Apple TV.
- **My Pleya**, a personal tab on phones that gathers your watchlist, downloads, requests
  and settings in one place instead of spreading them across the bottom bar.
- Add and remove from the detail screen, the long-press menu and the sheet. The action only
  appears for movies and shows, and only while you are online: a watchlist change is
  refused rather than silently queued when there is no connection.

### Notes

- The same film can be a Plex watchlist entry and a Jellyfin favourite at once. Removing it
  takes it off both. If one side fails, Pleya re-reads the list instead of guessing what
  happened.

## 2.8.0 · build 219 · 15 August 2026

<!-- commit: 4e9b76b -->

### Fixed

- **Clicking a letter on the Apple TV keyboard does something again.** Swiping worked,
  dictation worked, typing from an iPhone worked, but pressing the touchpad on a letter did
  nothing at all. The press was being claimed before tvOS ever got to see it. Search, sign
  in, server addresses and the Requests screens all use that keyboard, so all four were
  affected.

## 2.8.0 · build 218 · 14 August 2026

<!-- commit: 717ed46 -->

### New

- **Pick a spot on the timeline with the remote.** Press select on the focused progress bar
  and playback pauses on a preview frame; left and right move the preview, select jumps
  there, back cancels. The thumbnail stays pinned while you move.
- **Seeking speeds up as you keep swiping.** The 1.5x to 10x acceleration used to need a
  held D-pad, so swipes on the Siri Remote touchpad were stuck at ten seconds a step
  forever. Scrub thumbnails now show up during swipes too.

### Fixed

- The skip-intro and next-episode buttons were nearly unreachable with a remote. Pressing up
  opened the player controls instead, and the only route to the button ran through the
  timeline. Up now goes straight to it while it is on screen, and it no longer disappears
  while it has focus.
- During the credits, two next-episode buttons could appear at almost the same spot.
- **Autoplay silently skipped episodes.** Three separate faults: a stuck loading flag that
  killed every later attempt in the session, an end-of-file signal that was lost if it
  arrived during a transition or behind the "still watching?" prompt, and a short episode
  that ended before the next one was known. Every decision the countdown makes is now in
  the log.
- Uploading a log always failed with the same unhelpful message. The relay was fine; Pleya
  was sending up to 5 MB at a server that accepts 1 MB, and never read the reply. Logs are
  now trimmed to the newest lines with a marker, and every outcome (too large, too soon,
  refused, server error, no connection) says what it actually was.
- **No macOS build in TestFlight was installable since build 196.** An export-compliance key
  was missing from the macOS app, so Apple hid every upload from testers while the upload
  itself reported success. Builds 214 and 216 were released retroactively.

## 2.8.0 · build 214 · 10 August 2026

<!-- commit: aac9a24 -->

### Fixed

- **The way out to Jellyfin arrived five minutes too late.** On the "Sign in with Plex"
  screen, the "Using a Jellyfin server?" button only appeared after the PIN timed out, so
  anyone who picked Plex by mistake stared at a code for five minutes first. It now sits
  under the PIN itself, in both the QR and the browser flow, and it properly cancels the
  Plex attempt instead of leaving it running in the background.
- **The profile screen on macOS was blank until you pressed Esc.** Two things at once: the
  screen could not tell "still loading" from "empty" from "stalled", and the add-profile
  button sat below the fold with nothing to scroll it into view. There are three distinct
  states now, and the button lives inside the empty state.

## 2.8.0 · build 212 · 9 August 2026

<!-- commit: b1cb51b -->

### Fixed

- **Audio could cut out entirely on Apple TV over HDMI.** With audio output on `auto` and a
  Dolby track, Pleya would send a bitstream to a receiver that never agreed to take one, and
  the audio renderer stalled. `auto` no longer bitstreams at all; passthrough stays a
  deliberate choice.

### New

- **Passthrough that corrects itself.** If a bitstream fails, Pleya falls back to PCM within
  a second, says so, and remembers the route so the next episode does not stall the same
  way. A watchdog covers the case where playback simply stops moving.
- The performance overlay shows the active audio output and its format, which is the only
  way from inside the app to tell whether a bitstream is really leaving the device or mpv is
  quietly decoding it.

## 2.8.0 · build 209 · 8 August 2026

<!-- commit: de48dbb -->

### New

- **Blu-ray ISOs and unpacked BDMV folders play.** An `.iso` is a filesystem rather than a
  stream, so until now it was simply invisible in the app. Pleya recognises both shapes and
  hands them to the player as a disc.

## 2.8.0 · build 209 · 7 August 2026

<!-- commit: bec37b2 -->

### New

- **Dolby Atmos and spatial audio on iPhone, iPad and Apple TV.** On AirPods, Pleya gave you
  stereo where other players gave Atmos. The missing piece was one opt-in: without it the
  audio route reports two channels and everything is mixed down before spatial audio can do
  anything. Passthrough was also closed off on Apple platforms and is now available.

### Fixed

- Discover in Requests always said "Something went wrong. Try again." An expired session or
  a missing permission read the same as a network hiccup, so retrying could never help.
  Each cause now gets its own message.

## 2.8.0 · build 205 · 6 August 2026

<!-- commit: de652d4 -->

### Fixed

- **One swipe moves the focus one poster.** On Apple TV a single swipe sometimes jumped two
  cells, and a diagonal swipe could move in a direction you had not swiped at all. Two
  independent input paths were both turning the same finger movement into arrow presses.
  The first one to produce a direction now owns the whole gesture.
- The same physical swipe gave one step one time and three the next, because the distance
  travelled past the threshold was thrown away. The step count is now simply distance
  divided by threshold.
- **Text entry on Apple TV was unusable and could not be dismissed.** Pleya now opens the
  tvOS system keyboard, which is also the surface the Siri Remote's microphone dictates
  into, so the extra screen in between is gone. Menu closes it. If the keyboard does not
  come up within four seconds, Pleya falls back to the on-screen D-pad keyboard instead of
  leaving you with a dead overlay.
- The D-pad no longer drives the screen behind an open keyboard.

## 2.8.0 · build 202 · 5 August 2026

<!-- commit: 3148604 -->

### New

- **Dictate a search on Apple TV.** The search field was decoration before: it could not be
  selected. Pressing it now opens the system keyboard pre-filled with your query, results
  update while you dictate, and Done focuses the first result.

### Fixed

- Recent searches could not be reached with a remote at all, and "Clear history" threw an
  error and did nothing on every platform.
- Starting a search left the remote dead, because the skeleton placeholders that replaced
  the results had nothing to focus.
- Back could escape out of an open sheet and land on the sidebar in the same press.
- Sheets opened from the Requests detail screen came up with nothing focused.
- On Android, "search X in Pleya" through the Assistant landed on an empty screen when the
  app had been fully closed.

## 2.8.0 · build 201 · 3 August 2026

<!-- commit: a6218ad -->

### New

- **Voice search on Android and Android TV**, using the system recogniser, so it needs no
  microphone permission of its own. Assistant searches and the leanback search row work too.
- An on-screen keyboard built into the TV search page instead of a pop-up over it.

### Fixed

- Plex and Jellyfin are equal starting points when you sign in. Choosing one no longer leaves
  you without a way back to the other.
- The featured hero on Discover could crash the screen while it was laying out.

## 2.8.0 · build 195 · 29 July 2026

<!-- commit: 1b58f73 -->

### New

- **Subtitle tracks are named properly.** When a file plays untouched, the track list only
  carries what the container itself says, which for an untagged track meant "Track 1". Pleya
  now borrows the language and title your server already knows.
- A "Recently Added Shows" row on the home screen.
- Downloads resume after the system pauses them, after the network drops, and on retry.

### Fixed

- The aspect ratio and zoom settings did nothing on iPhone, iPad and Apple TV.
- On Apple TV, the details button on the hero was unreachable with the D-pad, and subtitles
  disappeared when zoomed.
- The billboard on the home screen fetches missing artwork instead of showing a gap, and
  stays readable while you scroll past it.
- Changes to the home screen layout apply immediately rather than after a restart.

## 2.8.0 · build 186 · 23 July 2026

<!-- commit: 71f9d7d -->

### New

- **Pleya Share**, which turns one device into a small media server for your other Pleya
  devices. Pair once with a QR code and stream over Wi-Fi, a personal hotspot, or a cable.
  On iOS 26 and most Android phones it can also connect directly through Wi-Fi Aware, with
  no router or hotspot involved, and when both devices are online it falls back to an
  end-to-end encrypted relay. Several devices can stream from one host at once.
- A locked iPhone keeps serving while it is the host.
- Shared items borrow posters, metadata and watch progress from your Plex or Jellyfin
  account, per episode as well as per title, the same way local folders do.

### Fixed

- Starting a title from the home screen hero began at zero instead of where you left off.
- Watch progress synced through iCloud took the last write rather than the furthest point,
  so a device that was behind could undo one that was ahead.
- Audio kept playing on iOS when the screen locked, episodes in a share sorted correctly,
  local posters appeared on a cold start, and a host restart no longer breaks live streams.

### Improved

- The screen is kept awake only on desktop and TV now, and discovery beacons and polling
  back off when nothing is happening.

## 2.8.0 · build 138 · 4 July 2026

<!-- commit: 3c160b5 -->

### New

- **Requests, through Jellyseerr and Overseerr.** Browse, search and request movies and shows
  without leaving Pleya, and follow each request from pending to available. Without a
  requests server configured, the feature stays hidden.
- The tvOS system keyboard, including typing from a nearby iPhone, and a hero that follows
  your focus. The home billboard is much larger.
- Discover leads with the newest released films across all your servers instead of with
  continue-watching.
- Settings sync through iCloud.

### Fixed

- Signing in to a requests server with a Plex account failed with an "unsupported media
  type" error.
- On Apple TV, the zoom button was reachable again and the AirPlay button (which does
  nothing there) is gone.

## 2.8.0 · build 131 · 3 July 2026

<!-- commit: 394005e -->

### New

- **Recommendations that never leave your device.** Pleya builds a taste profile locally,
  with a 90-day decay, and uses it for "Recommended for you", "Because you watched" and
  "Hidden gems". Nothing about what you watch is uploaded. There is a switch to turn it off.
- Richer home rows on Jellyfin servers: "Top Rated" and "Something Different".
- Empty, error and offline states across the app instead of blank screens.

### Improved

- **The app is called Pleya.** New name, new logo, and the red-to-amber accent that runs
  through the interface. The progress bar under half-watched titles was rebuilt to match.

## 2.8.0 · build 122 · 2 July 2026

<!-- commit: 8a008f0 -->

### New

- First build. Pleya starts as a fork of [Plezy](https://github.com/edde746/plezy) by
  edde746, under the GPL-3.0.
