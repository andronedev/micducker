# Installing MicDucker: instructions for AI agents

You are an AI coding agent (Claude Code or similar) and the user asked you to
install MicDucker. This file tells you how. Talk to the user in their own
language.

## What MicDucker is

A small background app for macOS. When any app starts using the microphone,
for example voice dictation in the Claude desktop app, it fades the music out
and pauses it. When the microphone stops, it presses play again and fades the
music back in to the original volume. It has no window and no menu bar icon.

Repository: https://github.com/andronedev/micducker

## Before you start

1. Tell the user in two or three sentences what MicDucker does and what you
   are about to do: download or build an app, put it in `~/Applications`, and
   make it start at login. Ask for their go-ahead before downloading anything.
2. Check the macOS version. MicDucker needs macOS 14.2 or later:

   ```sh
   sw_vers -productVersion
   ```

   If it is older than 14.2, stop and tell the user it is not supported.

## Install

There are two ways. Use option A unless the user wants to build from source.

### Option A: prebuilt app (recommended)

```sh
mkdir -p ~/Applications
curl -fL -o /tmp/MicDucker.zip https://github.com/andronedev/micducker/releases/latest/download/MicDucker.zip
ditto -x -k /tmp/MicDucker.zip ~/Applications/
rm /tmp/MicDucker.zip
open ~/Applications/MicDucker.app
```

On first launch the app registers itself as a login item, so it starts on its
own after a reboot. The user will see it under System Settings → General →
Login Items.

The app is signed with a Developer ID and notarized by Apple, so Gatekeeper
accepts it. If macOS still blocks it, stop and tell the user: do not try to
bypass Gatekeeper yourself.

### Option B: build from source

Needs the Xcode Command Line Tools. Check with `xcode-select -p`. If it fails,
ask the user to run `xcode-select --install` and wait for it to finish.

```sh
git clone https://github.com/andronedev/micducker.git ~/micducker
cd ~/micducker
make install
```

This builds the app into `~/Applications` and installs a LaunchAgent
(`~/Library/LaunchAgents/io.github.andronedev.micducker.plist`) that starts it
at login and restarts it if it crashes. Pick another folder than `~/micducker`
if the user keeps their code somewhere else.

If `security find-identity -v -p codesigning` lists a "Developer ID
Application" identity, offer to sign with it. The Accessibility permission then
survives future rebuilds:

```sh
make install SIGN_IDENTITY="Developer ID Application: Name (TEAMID)"
```

## Permissions (the user has to do this)

MicDucker needs two permissions. You cannot grant them, and you must not try
to: no `tccutil`, no scripted clicks in System Settings, no editing the TCC
database. macOS shows a prompt for each on first launch; if the user dismissed
them, ask them to open System Settings → Privacy & Security and:

1. Under **Screen & System Audio Recording**, turn on MicDucker in the audio
   section. It listens for a quarter of a second to check that something is
   really playing before pausing it; nothing is recorded. Without it, MicDucker
   hears only silence and never does anything.
2. Under **Accessibility**, turn on MicDucker (if it is missing, click + and pick
   `~/Applications/MicDucker.app`). It needs this to send the Play/Pause key.
   The app notices it within about five seconds and restarts by itself.
   Without it, the music is only faded to silence instead of paused.

## Check that it works

1. Check that it is running:

   ```sh
   pgrep -fl MicDucker
   tail -n 5 ~/Library/Logs/MicDucker.log
   ```

   The log should contain `started (accessibility: granted)`. If it says
   `missing`, the permission step is not done yet.

2. Ask the user to play some music, then start voice dictation, for example in
   the Claude app. Then read the log again. You should see lines like:

   ```
   microphone on (com.anthropic.claudefordesktop), sound playing (-18 dB) from com.spotify.client, ducking
   microphone off, fading back in
   ```

   `silent (...), nothing to do` means nothing was playing at that moment. If
   it always says `silent (-inf dB)` even with music on, the System Audio
   Recording permission is missing.

## Settings

Changes apply right away, with no restart needed:

```sh
defaults write io.github.andronedev.micducker fadeOutDuration -float 0.7    # seconds
defaults write io.github.andronedev.micducker fadeInDuration -float 1.8     # seconds
defaults write io.github.andronedev.micducker resumeDelay -float 1.0        # silence before resuming
defaults write io.github.andronedev.micducker pausesMedia -bool true        # false = lower volume only
defaults write io.github.andronedev.micducker ignoredMicrophoneApps -array com.example.app
```

If an app that keeps the microphone open all the time triggers MicDucker for
nothing, add its bundle ID (shown in the log) to `ignoredMicrophoneApps`.

## Uninstall

Prebuilt app:

```sh
pkill -x MicDucker
rm -rf ~/Applications/MicDucker.app
```

Then the user can remove it from Login Items and Accessibility in System
Settings.

From source: `make uninstall` in the cloned folder.

## When you are done

Tell the user in a few lines: where the app is, that it starts at login, how to
change the fade durations, and how to uninstall it.
