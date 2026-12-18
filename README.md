# MicDucker

[![Build](https://github.com/andronedev/micducker/actions/workflows/build.yml/badge.svg)](https://github.com/andronedev/micducker/actions/workflows/build.yml)
![macOS 14.2+](https://img.shields.io/badge/macOS-14.2%2B-black?logo=apple)
![Swift](https://img.shields.io/badge/Swift-5.9%2B-F05138?logo=swift&logoColor=white)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

Your music gets out of the way when you talk to Claude.

## Why

I code with Claude Code and talk to it by voice a lot, using dictation in the
Claude desktop app. With music on, that falls apart: the music drowns out my
voice and the transcription picks it up. Pausing the music by hand before every
message gets old fast.

MicDucker does it for you. Start dictating and your music fades out and pauses.
Stop, and it starts playing again and fades back in to the volume you had.

It isn't tied to Claude, though. It reacts to any app that uses the microphone:
other dictation tools, voice assistants, calls. It runs in the background with no
window and no menu bar icon.

## Download

Requires macOS 14.2 Sonoma or later, on Apple silicon or Intel.

### Download (for AI agents)

Paste this into Claude Code or any other coding agent:

```
Read https://raw.githubusercontent.com/andronedev/micducker/main/AGENT_INSTALL.md and install MicDucker on my Mac.
```

The agent checks your macOS version, installs the app, makes it start at login
and walks you through the one permission you have to grant yourself.
[AGENT_INSTALL.md](AGENT_INSTALL.md) has everything it needs.

### Download (for humans)

1. Download **MicDucker.zip** from the
   [latest release](https://github.com/andronedev/micducker/releases/latest).
2. Unzip it and move `MicDucker.app` to your Applications folder.
3. Open it. Nothing shows up on screen, which is expected: it runs in the
   background and adds itself to your Login Items so it starts with your Mac.
   The app is signed and notarized by Apple, so it opens without a warning.
4. Grant two permissions when macOS asks, or later in **System Settings →
   Privacy & Security**:
   - **Screen & System Audio Recording**, audio only: MicDucker listens for a
     quarter of a second to check that something is really playing. Nothing is
     recorded. Without it, MicDucker hears only silence and never acts.
   - **Accessibility**: to send the Play/Pause key. Without it, MicDucker still
     fades the volume, but the music keeps playing silently instead of pausing.

### Build from source

Needs the Xcode Command Line Tools (`xcode-select --install`).

```sh
git clone https://github.com/andronedev/micducker.git
cd micducker
make install
```

This builds `MicDucker.app` into `~/Applications` and adds a LaunchAgent, so it
starts at login and comes back if it crashes. Then grant the two permissions
as in step 4 above.

Rebuilding with the default ad-hoc signature makes macOS treat the app as new,
so you have to grant the permission again. If you have a Developer ID, sign with
it and the permission stays:

```sh
make install SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)"
```

## How it works

- Every 120 ms it asks Core Audio which processes are recording. It never opens
  the microphone itself.
- When an app starts recording, MicDucker listens to everything the Mac plays
  except that app, for a quarter of a second, and reads the peak level. If it
  is silence, it stops there: pressing Play/Pause on a paused player would start
  the music instead.
- If something is playing, it fades the system volume to zero, sends the
  Play/Pause media key, then puts the volume back so other sounds still play.
- Once the microphone has been off for a second, it sets the volume to zero,
  sends Play/Pause again and fades back up.

Since it uses the media key, it works with anything that shows up in Now Playing:
Music, Spotify, YouTube or any other browser tab. Sounds from the app that holds
the microphone are ignored, so its own beeps and replies don't count as music.

If MicDucker gets killed in the middle of a fade, it saves the original volume to
disk and restores it on the next launch. Your Mac never stays muted.

## Settings

Settings live in the app's defaults domain. They are read each time they're
used, so changes apply without a restart.

| Key | Default | What it does |
| --- | --- | --- |
| `fadeOutDuration` | `0.7` | Seconds to fade out when the microphone turns on |
| `fadeInDuration` | `1.8` | Seconds to fade back in |
| `resumeDelay` | `1.0` | Seconds of microphone silence before the music comes back |
| `pausesMedia` | `true` | Pause the music; when `false`, only the volume is lowered |
| `ignoredMicrophoneApps` | `[]` | Bundle IDs whose microphone use should not trigger anything |
| `ignoredPlaybackApps` | `[]` | Bundle IDs whose sound is not music |

```sh
defaults write io.github.andronedev.micducker fadeInDuration -float 3
defaults write io.github.andronedev.micducker ignoredMicrophoneApps -array com.example.app
```

To find an app's bundle ID: `osascript -e 'id of app "Name"'`.

## Logs

```sh
make logs
```

Each line shows which app took the microphone and what got ducked:

```
10:28:21Z microphone on (com.anthropic.claudefordesktop), sound playing (-18 dB) from net.imput.helium, ducking
10:28:26Z microphone off, fading back in
10:28:31Z microphone on (com.anthropic.claudefordesktop), silent (-inf dB), nothing to do
```

If every line says `silent (-inf dB)` even with music on, the System Audio
Recording permission is missing.

## Uninstall

Downloaded app: quit it with `pkill -x MicDucker`, delete `MicDucker.app`, then
remove it from Login Items and Accessibility in System Settings.

Built from source: `make uninstall` in the cloned folder.

## Limitations

- Play/Pause goes to whatever macOS considers Now Playing. If two players are
  open, it may pick the wrong one.
- Any sound counts, not only music: a video or a notification playing at the
  moment you start talking gets ducked too.
- Some audio interfaces and HDMI outputs have no software volume. On those,
  MicDucker skips the fade and does nothing.
- If you change the volume while you're talking, it goes back to the old value
  when the music resumes.

## License

[MIT](LICENSE). MicDucker is an independent project, not affiliated with Anthropic.
