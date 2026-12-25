# StreamGrid

My friends kept teasing me about vibe coding, so I made my Mac look like it had 12 AI agents working at once.

StreamGrid is a Swift menu bar app that draws an animated 4 × 3 wallpaper behind your desktop icons. The panes replay 36 scripted coding exchanges offline. Nothing you see in the terminals actually runs. You can try it without a model, API key, or network connection.

![StreamGrid showing twelve colorful coding sessions on a dark desktop](preview.png)

## Run it on your Mac

You’ll need an Apple silicon Mac, macOS 14 or later, and the Xcode Command Line Tools.

~~~sh
git clone https://github.com/AndreDon0/StreamGrid.git
cd StreamGrid
./build.sh
open StreamGrid.app
~~~

The build script compiles and signs the app locally. The repository includes the prepared dialogue, so you only need Python if you want to change it.

## Control the wallpaper

Click the grid icon in the menu bar. If the icon is hidden, open StreamGrid again to show the menu at your pointer.

- **Pause** freezes the grid. **Resume** continues playback.
- **Skip ahead** jumps to a new point in the conversations.
- **Variable speed** gives each pane its own changing pace. For a uniform pace choose 5, 10, 15, or 20 tokens per second.
- **All displays** extends the wallpaper beyond the main screen.
- **Quit StreamGrid** reveals your original wallpaper. Open the app again after a restart to bring the grid back.

## How it works

[main.swift](main.swift) creates a borderless window behind the desktop icons and lets mouse clicks pass through. Each pane has separate layers for the header, history, and active line, so a new token can appear without redrawing the entire grid.

[Pace.swift](Pace.swift) keeps all twelve panes on one timer. Every half second, it adjusts each pane’s rate around a base speed of 6–14 tokens per second. It carries fractions of a token over to the next tick to keep the pace steady between updates. The app skips drawing when macOS reports that the wallpaper is fully covered and stops its timer when the displays sleep.

## Customize the dialogue

Edit [sessions.txt](sessions.txt), keeping all 12 sections and using ASCII text. Start prompts with `> `, code with `| `, commands with `$ `, status lines with `~ `, and results with `+ `. Unprefixed lines are ordinary responses.

To regenerate [streams.json](streams.json), use a local Qwen2.5-Coder tokenizer file. Quit the app before rebuilding.

~~~sh
python3 -m venv .venv
.venv/bin/python -m pip install tokenizers
.venv/bin/python prepare.py /path/to/tokenizer.json
./build.sh
open StreamGrid.app
~~~

To render a still image without starting the wallpaper, run the command below from the project directory. The first two numbers are the width and height in points. The third is the playback time in tenths of a second. The image is rendered at 2× resolution.

~~~sh
./StreamGrid.app/Contents/MacOS/StreamGrid --preview 1440 836 42 /tmp/StreamGrid.png
~~~
