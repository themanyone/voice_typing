# Local Voice Typing with Whisper/Llama

State-of-the-art, private, offline voice typing/real-time voice translation in Linux tty (or WFL sesson on Windows.) with a tiny bash script. Free and Open-Source. No subscription necessary.

**No graphical OS required.** Yet the voice keyboard *does* work with GUI X, wayland, whatever. Speak text everywhere, like a boss.

- Privacy-focused. Uses [Whisper.cpp](https://github.com/ggerganov/whisper.cpp) for offline speech recognition.
- Organic software (free, off-grid, open-source, unrestrictive license).
- Promotes peace through expediting communications and resolving conflict.
- Hands-free utilizing `sox` for rudimentary sound-level detection.
- Voice keyboard leverages `ydotool` to type text into any active window.
- Low memory requirements. Resources may be freed between each spoken interaction.

**Windowws 11.** Unlike Windows® 11's voice keyboard (voice typing), which sends voice recordings to a datacenter for processing, this project keeps all data under your roof. Let's make that __very clear!__. This is a completely-independent project. If you still want to use Windows' voice keyboard, press Windows-H to set that up, and be off on your Windows journey. We will see you next time!

**Linux users.** We invite you to examine `voice_typing` and `voice_client` scripts and see how easy they are to customize for any occasion. They are around 50-100 lines is all. Do not run untrusted code. This document was intended for humans. Developers & agents review [AGENTS.md](AGENTS.md) for more concise information about this project.

## Whisper flow

There is a popular app with a name similar to Whisper flow. It evidently applies edits using some sort of LLM. So instead of typing out what you say, verbatim, it types more or less what you intended to say. We have included a program, called `llama_edit` to mimic that functionality. It is disabled by default.

To enable it, put `llama_edit` in your $PATH & use the `-flow` flag (e.g., `./voice_typing -flow`). If you don't need it, skip this section.

The prompt we used in `llama_edit` works only with a few small, fast models. It is currently set up to use [prism-ml/Bonsai-1.7B](https://huggingface.co/prism-ml/Bonsai-1.7B-gguf) locally, with [llama.cpp](https://github.com/ggml-org/llama.cpp) so try those out first, before going hog-wild with other LLMs.

Edit `llama_edit` with the server location and preferred language model. Test it like this:

```shell
./llama_edit Please, uh, tell Joe, I mean Josh to bring back the cones from the job site.
Please tell Josh to bring back the cones from the job site.
```

Once you are satisfied that it works, install `llama_edit` where you installed the client.

`cp llama_edit ~/.local/bin`

## Basic Editing Commands

All three clients respond to these spoken voice commands:

| Say this | What happens |
| :--- | :--- |
| "New line." / "Enter." / "Submit." | Presses the Enter key to insert a newline |
| "New paragraph." | Presses Enter twice to insert a blank line |
| "Period." / "Full stop." | Appends a period `.` to the end of the transcript |
| "Backspace." | Presses Backspace to delete the last character |
| "Undo that." / "Scratch that." | Sends Ctrl+Z to undo the last typed text |
| "Shift Enter." / "Send it." | Sends Shift+Enter (useful for chat apps like Slack or WhatsApp) |

These commands are triggered only when spoken by themselves, not mixed in with other text. So saying "I need more coffee period" does not result in "I need more coffee."

## Choosing a Client

[voice_typing](voice_typing) loads `whisper-cli` for each spoken paragraph, which causes a noticeable wait before text appears. It is intended for occasional use. And it is the most economical on resources.

[voice_client_local](voice_client_local) connects to a [Whisper.cpp](https://github.com/ggerganov/whisper.cpp) server that runs, in the background, on the same machine. The server is configured to start and stop with the app. These client/server setups reduce delays but use a little more resources.

[voice_client](voice_client) is intended to connect to a sever that runs continuously somewhere else on the network. It lacks extra code to start and stop the server.

[caption_client_llama](caption_client_llama) connects to `llama-server` from llama.cpp, or any OpenAI-compatible endpoint that has at least one audio-capable model served-up. LFM3-Omni-2B and Qwen2.5-Omni-7B are good candidates.

[whisper_dictation](https://github.com/themanyone/whisper_dictation.git) is a separate, AI assistant project with a conversational chatbot, AI image generation, and voice-controlled program launchers leveraging the full power of Python.

**End feature creep.** This project is just a starting point, and will remain so. [There is no end to what you might do from here](https://github.com/ReimuNotMoe/ydotool).

## Requirements
- [Whisper.cpp](https://github.com/ggerganov/whisper.cpp) decodes speech
- [ffmpeg](https://ffmpeg.org/) used by whisper.cpp
- [sox](https://sox.sourceforge.net/) for recording audio
- [lame](https://lame.sourceforge.io/) used by sox to write mp3 files
- [ydotool](https://github.com/ReimuNotMoe/ydotool) virtual keyboard
- [jq](https://jqlang.org/) for decoding JSON
- [curl](https://curl.se/) for client requests

## Installation

An `install.sh` script is available for testing on Fedora, Debian/Ubuntu, and Arch. Ideally, installation should flow like this.

```shell
git clone https://github.com/themanyone/voice_typing.git
cd voice_tying
./install.sh
    # follow prompts

ydotool type hello! # types hello! to terminal
./voice_typing
```

Speak and text appears. No other interaction is required.

## Manual Install

These are the installation steps, in case the installer misses something.

**Dependencies.** This project depends on [Whisper.cpp](https://github.com/ggerganov/whisper.cpp). The installer will detect, or attempt to build whisper.cpp with acceleration, falling back to CPU if necessary. But it won't install accelerated toolkits and drivers for you. You can also modify voice_typing to use whisper python.

Most other dependencies are available through the official software update app for each platform.

**Ydotool.** Installation has proven difficult. To keep bug reports seperate, `install.sh` calls `install_ydotoold.sh` to help with systemd service setup, socket ownership, and verification that it works.

```shell
sudo ./install_ydotoold.sh
```

It supports Fedora, Debian/Ubuntu, and Arch, with a source-build fallback and a success checklist at the end. The daemon keeps root so it can open `/dev/uinput`, but the socket is handed to your user (`--socket-own`, mode `0600`) so the client never needs root. See the script for details.

There is a tutorial for [building and installing ydotool](https://gabrielstaples.com/ydotool-tutorial). What follows is a brief summary for some systems that already have packages for it.

These are the steps programmed into the installer for now. Fedora/CentOS:
```
dnf -y install sox curl lame ydotool jq
sudo cp /usr/lib/systemd/system/ydotool.service /etc/systemd/system/
sudo mkdir -p /etc/systemd/system/ydotool.service.d
sudo tee /etc/systemd/system/ydotool.service.d/socket-own.conf <<EOF
[Service]
ExecStart=
ExecStart=/usr/bin/ydotoold --socket-path=/tmp/.ydotool_socket --socket-own=$(id -u):$(id -g) --socket-perm=0600
EOF
sudo systemctl daemon-reload
sudo systemctl enable --now ydotool.service
echo 'export YDOTOOL_SOCKET=/tmp/.ydotool_socket' >> ~/.bashrc
```

The `ydotool` package has instructions in `/usr/share/doc/ydotool/README.md` where they say the man page may not be up to date.

Debian-based systems:
```
sudo apt install sox curl lame ydotool openai-whisper libsox-fmt-mp3 jq
sudo cp /lib/systemd/system/ydotoold.service /etc/systemd/system/
sudo mkdir -p /etc/systemd/system/ydotoold.service.d
sudo tee /etc/systemd/system/ydotoold.service.d/socket-own.conf <<EOF
[Service]
ExecStart=
ExecStart=/usr/bin/ydotoold --socket-path=/tmp/.ydotool_socket --socket-own=$(id -u):$(id -g) --socket-perm=0600
EOF
sudo systemctl daemon-reload
sudo systemctl enable --now ydotoold.service
echo 'export YDOTOOL_SOCKET=/tmp/.ydotool_socket' >> ~/.bashrc
```

If ydotool is not available, or you need a later version, snwfdhmp commented:

```
git clone https://github.com/ReimuNotMoe/ydotool
cd ydotool
mkdir build
cd build
cmake -DSYSTEMD_SYSTEM_SERVICE=ON -DSYSTEMD_USER_SERVICE=OFF ..
make -j `nproc`
sudo ln -s $(pwd)/ydotool /usr/local/bin/ydotool
sudo ln -s $(pwd)/ydotoold /usr/local/bin/ydotoold
sudo cp ./ydotoold.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable ydotoold.service # later changed to ydotool.service
sudo systemctl start ydotoold.service
```
```
sudo systemctl status ydotoold  # Should show "Active: active (running)"
journalctl -u ydotoold -b | tail -n 20
```

Then apply the same `--socket-own` override to whichever unit you installed, as shown above.

**Do not** add your user to the `input` group or set a setuid bit on the `ydotool` binary. The installer removes both if an older recipe left them behind. See [Troubleshooting](#troubleshooting).

## Launch client in tray

If there is a server available, edit `voice_client` to change the server location from `localhost` to wherever it resides on the network.

Launch a voice client in text terminal. Or if there is a window manager available, install `Guake` to launch in tray with a hotkey: `guake -e voice_client_local`

## Server setup

The `whisper-cpp` executable is available in the repos. But power users may prefer to compile [Whisper.cpp](https://github.com/ggerganov/whisper.cpp) with GPU optimizations for best results. We compiled using `cmake -B build -DGGML_CUDA=1 -DWHISPER_SDL2=ON -DWHISPER_FFMPEG=yes` for about 4x speedup. If it complains about unsupported compiler, the best option is to search for rpms for a CUDA-compatible version of `gcc`, such as `g++-14`.

To minimize resources, launch `server` with `ggml-tiny.en.bin`. It uses just over 111 MiB VRAM on our budget laptop. (48MiB with `ggml-tiny.en-q4_0.bin` quantized to 4Bits, which is also usable with no graphics card).

```shell
./whisper-server -l en -m models/ggml-tiny.en.bin --port 7777 --convert
```

This works, for testing. But for even better results, try [install some Voice Activity Detection](https://github.com/ggml-org/whisper.cpp?tab=readme-ov-file#voice-activity-detection-vad) (VAD) and start `whisper-server` that way, e.g.

```shell
whisper-server -l en -vm models/ggml-silero-v6.2.0.bin --vad -m models/ggml-base.en-q5_1.bin --convert --port 7777
```

## Industrial client/server on same machine

For the professional at home, at work, and on the go, we have `voice_client_local` pre-configured for noisy environments, with a couple added lines to start and stop the server with the app:

```shell
systemctl --user start whisper.service

cleanup () {
    systemctl --user stop whisper.service
```

To avoid using `sudo`, configure whisper server to run as a user service:

```shell
cat <<EOF>$HOME/.config/systemd/user/whisper.service
Description=Run Whisper server
Documentation=https://github.com/openai/whisper

[Service]
ExecStart=$HOME/.local/bin/whisper-server \
-m $HOME/Downloads/src/whisper.cpp/models/ggml-medium-q5_0.bin \
-sns --convert --port 7777

[Install]
WantedBy=default.target
EOF
```

This will create `$HOME/.config/systemd/user/whisper.service` which should be edited for the preferred port, model, vad, etc. We're still using port 7777 to avoid conflicts.

Next, run `systemctl --user daemon-reload` to make the service available.

Install `Guake` and launch `guake - e voice_client_local` with a hotkey, such as Alt-Ctrl-V.

## Other terminals

Instead of launching in the tray with `Guake`, the script may be launched with `xterm` e.g. `xterm -e voice_client_local` or any other terminal. It does not actually need a desktop to run. But if it does run on the desktop, we can use `ydotool` to press Alt-Tab. That should return control to whatever desktop app was running before it was launched. Add a line like this.

```shell
sleep 0.25 && ydotool key 56:0 42:0 56:1 15:1 56:0 15:0
```

Again, this is not needed with `Guake` as the tray runs in the background.

## Notes

Adjust mic volume for best results. If recording never stops, mic volume is up too high. If you can't adjust volume for some reason, edit `voice_typing` or `voice_client`. And change silence-detection threshold from 4% and 2% to something higher, like 8% and 10%: `rec -c 1 -r 22050 -t mp3 "$tmp" silence 1 0.2 8% 1 1.0 10%`

*Mute.* Optionally create a Keybinding for mic mute/unmute. If there is continuous noise in the background, it can go into a recording loop and never get around to typing text. If your system has pulseaudio/pipewire pulse, this might work for you: `pactl set-source-mute $(pactl get-default-source) toggle`. Put it in a script, named `mute`. Make it executable, and make a desktop hotkey for it. I like to use the mute button. That will mute the speaker and the microphone at the same time. Then manually unmute the volume control in the mixer (desktop taskbar), so it toggles between speaker & mic. Now you can alternate from listening to music to dictating text.

- First run of `voice_typing` might be slow as it needs to download the model (better yet, run `whisper-cli` from the command line to download a model).

## Troubleshooting
"failed to connect socket `/tmp/.ydotool_socket': Permission denied" Error

*Previously*, this section copied an internet post showing how to add user to the `input` group & put a `setuid` bit on the executable to run ydotool as a normal user. We *did not* intend for that to look like a recommendation. Please remove the user from the input group with `sudo gpasswd -d <username> input` and restore the executable by reinstalling ydotool or with `chmod 0755 /usr/bin/ydotool`. Being a member of the input group can enable [Claude keylogging](https://daringfireball.net/2026/12/anthropic_claude_spyware) spyware to snoop on your typing. And `setuid` binaries have been exploited in the past to gain root access. Re-running `sudo ./install_ydotoold.sh` undoes both and applies the socket override below.

### View the crash log:
```bash
# If running as a system service (recommended on Fedora):
journalctl -u ydotool.service -xe --no-pager

# If running as a user service:
journalctl --user -u ydotool.service -xe --no-pager
```
See the [systemd troubleshooting guide](https://www.codewithkarani.com/blog/systemd-start-request-repeated-too-quickly-real-fix).

### Apply the Fedora System Service Fix
Fedora's official ydotool package ships a system unit (/usr/lib/systemd/system/ydotool.service) because [ydotoold requires root access to open /dev/uinput](https://packages.fedoraproject.org/pkgs/ydotool/ydotool/).
If you tried enabling it with --user, disable that first with `systemctl --user disable --now ydotool.service`.

### Configure the system service
A workaround documented by Fedora users on the [ydotool GitHub repository](https://github.com/ReimuNotMoe/ydotool/issues/207).
1. Check your user ID and group ID (usually 1000 and 1000):
```bash
id -u && id -g
```

2. Create a systemd override for the system service:
```bash
sudo systemctl edit ydotool.service
```
Add the following lines in the editor (replacing 1000:1000 if your IDs differ):
```ini
[Service]
ExecStart=
ExecStart=/usr/bin/ydotoold --socket-path=/tmp/.ydotool_socket --socket-own="1000:1000" --socket-perm=0600
```

3. Reset the failed state and start the service:
```bash
sudo systemctl daemon-reload
sudo systemctl reset-failed ydotool.service
sudo systemctl enable --now ydotool.service
```

4. Point the ydotool client to the new socket by adding this to your ~/.bashrc (or ~/.zshrc) and reloading your shell: 
```bash
echo 'export YDOTOOL_SOCKET=/tmp/.ydotool_socket' >> ~/.bashrc
source ~/.bashrc
```

## Similar Projects

- [Whisper Typer Tool](https://github.com/dynamiccreator/whisper-typer-tool)
- [Whisper Dictation](https://github.com/themanyone/whisper_dictation.git)
- [BabelFish Universal Translator](https://github.com/themanyone/BabelFish)

### Thanks for trying out Voice Typing!

- GitHub https://github.com/themanyone
- YouTube https://www.youtube.com/themanyone
- Mastodon https://mastodon.social/@themanyone
- Linkedin https://www.linkedin.com/in/henry-kroll-iii-93860426/
- Buy me a coffee https://buymeacoffee.com/isreality
- [TheNerdShow.com](http://thenerdshow.com/)

Copyright (C) 2026 Henry Kroll III, www.thenerdshow.com.
See [LICENSE](LICENSE) for details.
