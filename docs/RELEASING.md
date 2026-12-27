# Preparing a release

## Build and review

Run these commands from the repository root with the development dependencies installed.

```sh
python -m pip install -r requirements-dev.txt
python -m unittest discover -v
python tools/build_release.py v1.1.0
```

Use the version in `Core.lua` for the tag. The packager checks every file against the addon folder. For 1.1.0 the player archive is `dist/ArcadiaCardPlanner-1.1.0.zip`.

Keep the video outside the install ZIP. The [release notes](1.1.0.md), [CurseForge copy](CURSEFORGE.md), [English guide](GUIDE.md) and [German guide](ANLEITUNG.md) match this release. The screenshots in `assets/card-*.png` show the addon with English labels.

## Player walkthrough

[Watch the published tutorial on Vimeo](https://vimeo.com/1258162168). Keep this link in the release notes and attach the two-page quick guide as a separate PDF.

On CurseForge, link the tutorial cover and the text below it to the public Vimeo page. The author preview plays Vimeo embeds, but the public page removes them. After saving, open the public project page and follow the cover to verify playback. Check the [supported embed domains](https://support.curseforge.com/support/solutions/articles/9000284625-supported-html-tags-css-for-project-descriptions) before switching players.

The English video runs for 2 minutes and 12 seconds. Attach `ArcadiaCardPlanner-Guide-EN.mp4` separately to the release. A matching SRT and cover JPG can accompany it. The MP4 contains selectable English captions. The materials show an in-game purchase, a preview of the attribute plan and a separate card with completed stats.

| Time | Chapter |
| --- | --- |
| 0:00 | Choose four stats |
| 0:18 | Replace a stat with Transmutation |
| 0:37 | Fill empty slots with Chance |
| 0:55 | Compare prices at Asmial |
| 1:14 | Buy only the missing stone |
| 1:32 | Unlock stars for a discount |
| 1:51 | Max out attributes |

## GitHub and CurseForge

1. Run the checks workflow on the intended release commit. Verify the addon ZIP inside the workflow artifact.
2. Create the release for that commit using the matching version tag. Attach the install ZIP, paste the release notes and add the player walkthrough as a separate asset.
3. Publishing the release starts **Publish to CurseForge**. The workflow tests the tagged code and checks the named ZIP against it. It uploads the addon ZIP. Additional media stay on GitHub.
4. Check the workflow receipt and CurseForge status. If the receipt is missing after an error, check the project files before retrying.

Configuration uses the repository variable `CURSEFORGE_PROJECT_ID` and secret `CURSEFORGE_API_TOKEN`. Manual dispatch defaults to verification of an existing release. Avoid duplicate uploads.
