> Preserved from upstream, merged (see item references.md).

# Assets

Still images are generated through this skill's image client
(`scripts/provider.py`); everything that moves is
encoded for scrubbing with `encode.ps1` (Windows / PowerShell 7) or `encode.sh`
(bash) in the same scripts folder. Clips and any other video are bring-your-own:
supply footage, or generate it with a video tool of your own choice — the
scrub rules and the encode steps below are what make any of it usable on a
scroll page.

## The image client

`provider.py` generates stills only. It runs on the Python standard library and
reads its configuration from the environment (or `.env`, per this skill's
convention):

| Env | Meaning | Default |
|---|---|---|
| `DESIGN_PROVIDER` | `google` or `openai` | `google` |
| `DESIGN_API_KEY` | the provider's API key | — |
| `DESIGN_IMAGE_API_KEY` / `DESIGN_LLM_API_KEY` | per-call key overrides | falls back to `DESIGN_API_KEY` |
| `DESIGN_IMAGE_MODEL` / `DESIGN_IMAGE_PRO_MODEL` | model id for normal / `--pro` calls | unset — the client sends what the env names |
| `DESIGN_LLM_MODEL` | model id for any text calls a provider needs | unset |
| `DESIGN_GOOGLE_BASE_URL` / `DESIGN_OPENAI_BASE_URL` | endpoint overrides | each provider's documented endpoint |

No model id is hardcoded, and there is no video endpoint.

```bash
python <this skill's own deployed folder>/scripts/provider.py -p "<prompt>" --aspect 16:9 [-pro] -o out/01.png
```

Aspects: `1:1`, `16:9`, `9:16`, `4:3`, `3:4`. The client writes the file it gets;
derive layout from the rendered pixels, not from the string you asked for.

## How many assets

Fewer than you think. A six-act page needs roughly:

- **2 clips.** One hero move, one texture or detail move. That is the cap from
  the mode file (Step 3), and it is a quality rule as much as a budget one.
- **4 to 6 stills.** Posters for the clips, plus whatever the flow and rail acts
  show.

Every clip also needs a poster, and the poster must be **the clip's own first
frame**, not a separate generation. Pull it with ffmpeg rather than generating
a lookalike; a poster that does not match causes a visible jump the moment the
video paints.

```bash
ffmpeg -y -i out/01.mp4 -frames:v 1 -q:v 2 assets/01-poster.png
```

**Use the same ffmpeg the encoders resolve, not bare `ffmpeg`.** The encoders go
looking for a full build precisely because the one on PATH may be stripped, but
this poster line and the seam check below call `ffmpeg` directly. On a stripped
build the WebP muxer is missing and you get `Unable to choose an output format
for 'poster.webp'`, which reads like a bad filename rather than a missing
encoder. Resolve it once and reuse it:

```powershell
# Windows — the same discovery the encoders run
$ff = Get-ChildItem "$HOME\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg_*\ffmpeg-*-full_build\bin\ffmpeg.exe" | Select-Object -First 1
& $ff.FullName -y -i assets/01.mp4 -frames:v 1 -vf scale=1600:-2 -c:v libwebp -quality 82 assets/p01.webp
```

```bash
# Unix
FF=$(ls -d "$HOME"/AppData/Local/Microsoft/WinGet/Packages/Gyan.FFmpeg_*/ffmpeg-*-full_build/bin/ffmpeg.exe 2>/dev/null | head -1)
"$FF" -y -i assets/01.mp4 -frames:v 1 -vf scale=1600:-2 -c:v libwebp -quality 82 assets/p01.webp
```

## Stills

1. Pick a world in [worlds.md](worlds.md) and write its preamble once.
2. Every prompt is: **preamble, blank line, scene**. Verbatim preamble, every
   time. This is the single thing that makes separately generated images look
   like one shoot.
3. Name where the empty space goes, because copy sits on these images.
4. **Read every PNG before using it.** Generation is cheap; shipping a bad frame
   is not.

**Pass the real brand object when the provider takes image input.** For anything
with packaging, a logo, or a product, hand the client the actual asset (the
google provider's image-editing dialect accepts one). A label that drifts
between shots is the first thing a client notices, and a passed cutout holds up
remarkably well across a dark kitchen, a hard-light flat-lay and a studio
backdrop. Where you are limited to text, describe the packaging exactly and
check the stills sheet for drift.

## Real footage the client already has

Supplied footage is usually **flat**: shot log-ish or picture-profiled, with no
white point. Downscaled straight into the page it produces washed-out acts that
no amount of scrim tuning rescues, and the instinct to fix it with a CSS filter
over full-bleed media is the thing taste.md warns against, because a filter
flattens the whole frame.

Grade it into a pre-encode intermediate instead:

```bash
# 1. measure. YMIN/YMAX/YAVG tell you whether the clip ever reaches white
ffmpeg -i raw.mov -vf signalstats,metadata=print:key=lavfi.signalstats.YMAX -f null -

# 2. expand levels + a small saturation lift, and land the fps you want
ffmpeg -y -i raw.mov -vf "colorlevels=rimin=0.09:gimin=0.09:bimin=0.09:\
rimax=0.64:gimax=0.64:bimax=0.64,eq=saturation=1.08,fps=30,scale=1920:-2" \
  -c:v libx264 -crf 16 -an graded.mp4

# 3. then the normal dense-GOP encode for scrubbing
bash <this skill's own deployed folder>/scripts/user-scroll-optimization/encode.sh graded.mp4 assets/01.mp4
```

Three more things real footage needs that generated clips do not:

- **Trim before anyone enters frame.** "Nothing enters or leaves" is a hard
  requirement for a clip the reader can park anywhere in, and real recordings
  routinely have someone walk through at second nine.
- **Target 24 to 30fps before the encode.** A 60fps phone clip at a dense GOP
  is several times the size for motion no hand can resolve. Decimate with
  `fps=30` in the intermediate; the dense keyframes then cost half as much.
- **Re-encode, never stream-copy.** Cuts made with `-c copy` decode badly under
  a scrubber.

## What makes a clip scrub well

Not the same as what makes it watch well:

- **One continuous move, one direction.** A dolly-in, a drift down, a slow
  orbit. Any cut, snap or direction reversal becomes a jolt under the wheel,
  because the reader controls the playhead and will sit on the reversal.
- **Slower than feels right when previewed.** The move is spread over two or
  three viewport-heights of scroll. A move that looks sedate at 24fps feels
  correct under a hand.
- **The subject stays in frame throughout.** The reader may park anywhere.
- **Nothing enters or leaves.** A person walking in is a different shot at
  frame 1 and frame 120, and the poster will match neither.

Prompt shape, if you are generating the move yourself: what continues, how the
camera moves, then the negatives.

> The camera pushes slowly and steadily forward toward the can, a smooth
> continuous dolly-in with a very slight downward tilt. The blurred window
> slides past on the left as parallax. The can stays perfectly still and in
> frame throughout. One single continuous take, no cuts, no camera shake, no
> zoom snap. Slow, cinematic, controlled.

### Seam locking, if you actually need a chain

Extract the seam frame from the **encoded** clip, not the source: re-encoding
shifts frames slightly, and a seam built from the wrong file is a one-frame pop.

```bash
ffmpeg -y -sseof -0.05 -i leg1.mp4 -frames:v 1 -q:v 2 seam1.png
```

Most pages should not do this at all. A chain exists only to hide cuts between
scenes, and varying the device between acts removes the cut instead of hiding
it, for free and with no failure mode. Chain only when the brief is literally
"one continuous journey" — and a continuous world is a mode
([worldflight.md](worldflight.md)), not a chain of acts.

## Encoding

The encoders set a dense GOP (`-g 8` desktop, `-g 4` mobile), strip audio, and
add `+faststart`.

The reason is the whole trick: **a normal web encode places a keyframe every two
to five seconds.** Seeking to an arbitrary time makes the decoder walk forward
from the previous keyframe, so a sparse-GOP file plays perfectly and scrubs like
mud. Dense keyframes cost file size and buy responsiveness.

```powershell
pwsh <this skill's own deployed folder>/scripts/user-scroll-optimization/encode.ps1 out/01.mp4 assets/01.mp4
pwsh <this skill's own deployed folder>/scripts/user-scroll-optimization/encode.ps1 out/01.mp4 assets/01-m.mp4 mobile
```

```bash
bash <this skill's own deployed folder>/scripts/user-scroll-optimization/encode.sh out/01.mp4 assets/01.mp4
bash <this skill's own deployed folder>/scripts/user-scroll-optimization/encode.sh out/01.mp4 assets/01-m.mp4 mobile
```

(4th argument, on both: CRF. Desktop default 20, mobile default 24.)

Expect roughly 3MB for a 5s 1080p desktop clip and 1.5MB for the 720p mobile
one. Two clips is about 9MB of video on the page, and the engine fetches each
only as its act approaches.

**Grain-heavy worlds run about double that.** Documentary grain, moving foliage
and film texture gave 5 to 6MB per desktop clip at the default CRF; `22` is a
reasonable dial if a page needs the megabytes back. Longer real footage costs
proportionally more, so a page carrying 15 seconds of supplied video will sit
above the 9MB guideline. That can be the right trade, but make it deliberately
rather than discovering it at the end.

Audio is stripped because these clips are scrubbed, never played. A muted track
is dead weight and an autoplay-policy hazard.

**A stripped ffmpeg will fail here.** Some toolchains put an ffmpeg on PATH with
about 50 filters and no `scale`, `fps` or `tile`. It reports `No option name
near ...`, which reads like a syntax error in your command rather than a
missing filter. The encoders count filters and go looking for a real build
(WinGet's Gyan.FFmpeg full build on Windows, plain `ffmpeg` on PATH on Unix);
override with `SCROLL_FFMPEG`.

## Portrait

A 16:9 clip covering a 9:16 viewport crops to the middle third, and a
composition built around negative space on the left loses exactly that space.

Options, in order of cost:

1. **Compose for both.** Keep the subject in the centre third and the copy in a
   bottom band rather than in side negative space, because the bottom band
   survives a centre crop and side space does not. Cheapest, and usually enough.
2. **Native portrait renders.** Generate a 9:16 still through the image client
   and cut a portrait clip from the master, wire them as `data-sc-src-mobile`,
   and swap the poster with `<picture>` so the frame-holder matches the clip it
   is holding for:

   ```html
   <picture>
     <source media="(max-width: 860px)" srcset="assets/01-hero-p.webp">
     <img class="sc-stage__poster" src="assets/01-hero.webp" alt="">
   </picture>
   <video data-sc-scrub data-sc-src="assets/01.mp4"
          data-sc-src-mobile="assets/01-p.mp4" playsinline muted></video>
   ```

   No encode script has a portrait mode; cut the phone clip by hand:

   ```bash
   ffmpeg -y -i src.mp4 -vf "scale=720:-2" -c:v libx264 -crf 20 -g 4 \
     -pix_fmt yuv420p -an -movflags +faststart assets/01-p.mp4
   # cropping a 16:9 source to 9:16 instead of rendering native:
   #   -vf "crop=ih*9/16:ih,scale=720:-2"
   ```
3. **Drop the clip on phones.** Serve the poster and let the copy carry the act.
   Under reduced motion the engine already does exactly this, so the layout is
   known to work.

Also step the hero display size down on phones. `--sc-t-4xl` floors at 3.4rem,
which is a desktop floor: it wraps a normal hero headline to six lines at 390px.
See [taste.md](taste.md).

Do not solve it with `object-fit: contain`. Letterboxed video on a landing page
reads as a broken embed.
