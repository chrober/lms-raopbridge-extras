# Airplay Bridge Extras

Experimental standalone companion plugin for Lyrion's official AirPlay bridge (RaopBridge). It does not modify or replace RaopBridge, its configuration file or executable.

## Resume seek recovery

For receivers that play silently after pause/resume, this opt-in workaround captures the position of a seekable track on pause and rebuilds the stream on resume using LMS's normal seek operation. The original timing (50 ms before seeking, 1.25 s before volume restoration, 1.50 s diagnostic checkpoint) is retained from [the original workaround](https://github.com/chrober/LMS-Raop/tree/fix/jbl-resume-recovery) for [issue #58](https://github.com/philippe44/LMS-Raop/issues/58). Defaults to off for every player. No vendor detection.

## Local testing

1. Restore the official, unmodified RaopBridge plugin first; do not run the old patched callback and this plugin together.
2. Copy the `RaopBridgeExtras` folder from this repo into a persistent LMS plugin directory (sibling of other plugin directories). On piCorePlayer, confirm your chosen directory survives reboot and is searched by LMS. Restart LMS.
3. Enable Airplay Bridge Extras in Settings > Plugins if necessary, then restart if requested.
4. Open Settings > Player, choose the affected receiver, and select Airplay Bridge Extras. Enable Resume seek recovery and save. Leave other receivers disabled.
5. Set the `plugin.raopbridgeextras` log category to INFO for diagnostics.
6. Test pause/resume on the JBL, repeated pause/resume, track changes, stop, radio, and unaffected receivers. Test synchronization separately: LMS seeks can affect a whole sync group. Start with the JBL unsynchronized. Test reboot and an official RaopBridge update.

The setting is separate from the RaopBridge XML configuration; existing XML opt-ins are not migrated automatically. Recovery needs RaopBridge enabled at LMS startup. The currently preserved event filter is `[['pause', 'stop']]`; real notification behavior and timing must be checked on the actual LMS instance. No claim is made that this fixes underlying AirPlay protocol behavior.

## Tests

`prove -v tests/*.t` runs isolated Perl tests, including the callback against mocked LMS services. These are not a replacement for live LMS and hardware tests. Minimum LMS version 8.5 is a provisional compatibility target, not a tested version matrix.

## Releases

The Publish Airplay Bridge Extras workflow supports manual dispatch (including dry runs) and stable `vX.Y.Z` tags. It builds one platform-independent installable ZIP plus a source ZIP, generates SHA-1 and SHA-256 checksums, and updates the [central LMS plugin feed](https://github.com/chrober/lms-plugins) only after the stable release asset can be downloaded and verified. Feed updates require `LMS_PLUGINS_TOKEN` (or legacy `MS_PLUGINS_TOKEN`) with write access to that repository.

To install a published release, add the existing central feed `https://raw.githubusercontent.com/chrober/lms-plugins/main/repo.xml` to LMS if it is not already configured. Never install a second copy alongside a manual deployment.

Weekly compatibility checks compare the LMS 9.1.1 baseline and current upstream sources, run isolated recovery tests, and open or close a tracking issue on scheduled failures/recovery. The source checks are static contract smoke tests, not runtime or hardware verification.
