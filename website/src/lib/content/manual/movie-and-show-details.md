---
title: Movie and show details
slug: movie-and-show-details
order: 6
group: Watching
icon: info
summary: The detail page, its action buttons, and the season and episode list.
updated: 2026-12-26
---

# Movie and show details

Tapping a title opens its detail page: a large backdrop, the title or its logo, rating,
year and summary, then seasons and episodes for a show, then cast, trailers and extras,
and finally more like this.

![A show detail page](/docs-media/detail-show.png)

## The action buttons

| Button | What it does |
|---|---|
| **Play** / **Resume** | Starts playback. For a show it picks the right next episode. |
| **Trailer** | Plays the trailer |
| **Shuffle** | Plays episodes in random order |
| **Download** | Saves it for offline, turning into a progress ring while it runs |
| **Watched tick** | Marks the title watched or unwatched |
| **Watchlist** | Adds or removes it, films and shows only, online only |
| **More** | Opens the full menu |

Which of these are buttons depends on the device. On iPhone, Shuffle is in the **More** menu,
and so is Download for a whole show. On Apple TV the row holds Play, play from the beginning,
the watchlist and More; the rest is in **More**, and there is no download.

## Seasons and episodes

Every episode shows a thumbnail, its number, title, a short description and a red progress
bar when you are part way through. Tap to play, or to open details, whichever you set in
Settings. The season picker switches seasons.

![The episode list with one episode in progress](/docs-media/detail-episodes.png)

If you would rather not read what happens next, turn on **Hide spoilers for unwatched
episodes**. Thumbnails and descriptions of episodes you have not seen are blurred until you
have.

## Who watched it

With a **Tautulli** server connected, a detail page also shows who has seen this title, how
often it has been played, and how much of it has been watched in the past month. A separate
screen lists what is streaming from your server right now, reachable from the toolbar on
desktop, where it only appears while someone is actually watching, and from **Activity** in My
Pleya on Apple TV.

![Who watched a title, with the statistics line](/docs-media/detail-watched-by.png)

This is Plex only, and it is for the person who runs the server. Both a device token and an API key provide access to Tautulli’s administration API.
Pleya keeps those credentials on the device you connected, out of settings export and
out of iCloud. See [Connecting Tautulli](/docs/tautulli) for setup and optional history import. The people you share your server
with see none of this and have nothing to set up.

## Versions

A title can exist on the server in more than one quality, for example a 4K file and a 1080p
one. Pleya picks one to start with, and you can switch during playback through **Version &
quality** in the player.

## Extras

Trailers, deleted scenes and behind-the-scenes material appear as their own row when the
server has them. They play in the same player as everything else.
