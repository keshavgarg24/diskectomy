<p align="center"><img src="packaging/logo/icon-1024.png" width="128" alt="Diskectomy icon"></p>
<h1 align="center">Diskectomy</h1>
<p align="center">Precision removal for Mac junk.</p>

Diskectomy shows where your Mac's storage went, says what is safe to remove and why, and keeps a record of everything it removes. It runs entirely on your Mac.

Made by [Keshav Garg](https://keshavgarg.com) · [github.com/keshavgarg24](https://github.com/keshavgarg24)

## Install

1. Download `Diskectomy-1.0.0-universal.zip` from [Releases](https://github.com/keshavgarg24/diskectomy/releases/latest).
2. Unzip it and move **Diskectomy.app** to Applications.
3. Open it. The app is not notarized by Apple, so macOS blocks it the first time:
   - **macOS 15 or newer:** open **System Settings → Privacy & Security**, scroll down and click **Open Anyway**.
   - **macOS 13 or 14:** right-click the app, choose **Open**, then click **Open**.

Needs macOS 13 or newer, on Apple silicon or Intel.

**Full Disk Access** is optional. Without it, macOS hides some folders and totals run lower. Because the app has no Developer ID, you may need to grant it again after an update.

## What it does

| Screen | |
|---|---|
| Overview | Disk use, a diagnosis of removable space, and large system files with the supported way to handle them |
| Storage map | Ring and block maps. Drag any shape or row into the removal tray |
| Reports | Space by kind, age, size and type, largest files and folders, and disk use over time. Exports to Markdown |
| Clean up | Junk in 12 groups, each item with a verdict and its reasons |
| Large files | Filter by size, age and path |
| Apps | Uninstall with related data, or review leftovers |
| Snapshots | Remove Time Machine local snapshots |
| History | Every removal, with charts, search and CSV export |

You can also drag files and folders from Finder onto the window.

## How it decides

Every item is marked **Safe to remove**, **Check first** or **Keep**. Only the first is ever selected for you.

1. **Protection.** A fixed wall (`PathGuard.swift`) around macOS, keys, iCloud and cloud storage, Mail, Messages, media libraries and your main folders. Nothing overrides it, including a manual drag.
2. **Known locations.** What the folder is, and whether it rebuilds itself.
3. **Evidence.** Is the owning app open? Does it hold a login file, a Git repository or documents? Is this the newest backup of a device?
4. **Model.** A logistic regression over 26 signals, a few hundred bytes, running offline.

Layers 3 and 4 can only make a verdict **more** cautious.

The model is trained by `tools/train_model.py` on **synthetic examples** written from domain knowledge. It has not been measured on real disks, which is why it is advisory only.

## What it will not do

- It never removes anything without showing you the list first.
- It never asks to bypass System Integrity Protection, and installs no background helper.
- It deletes permanently only inside folders that hold rebuildable or already-trashed data. Anything you pick by hand goes to the Trash.
- It does not touch Spotlight indexes, system caches or anything under `/System` or `/Library`.
- It sends nothing over the network.
- It uses an administrator password only to delete Time Machine snapshots, through the macOS password window.

Removing a cache means the app builds it again, so its next launch, build or install can be slower. That is expected.

## Build

```bash
swift run DiskectomyChecks    # safety checks (XCTest is not needed)
scripts/build-app.sh          # checks, then dist/Diskectomy-<version>-universal.zip
scripts/make-icon.sh          # only after editing the logo; needs librsvg
```

To retrain the model: `python3 tools/train_model.py`.

## Release

Run `scripts/build-app.sh`, create a release on GitHub, and attach the zip and its `.sha256` file. Keep the file names, because the website links to them.

## Layout

```
Sources/DiskectomyCore    scanner, safety layers, cleaners, history, reports
Sources/Diskectomy        the app: design system, charts, screens
Sources/DiskectomyChecks  behaviour checks against a throwaway home folder
packaging/  scripts/  tools/
website/                  static site
```
