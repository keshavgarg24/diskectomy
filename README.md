<p align="center"><img src="packaging/logo/icon-1024.png" width="128" alt="Diskectomy icon"></p>
<h1 align="center">Diskectomy</h1>
<p align="center">Precision removal for Mac junk.</p>
<p align="center"><a href="https://github.com/keshavgarg24/diskectomy/releases/download/v1.1.0/Diskectomy-1.1.0-universal.zip"><strong>Download for Mac</strong></a><br>macOS 13 or newer, on Apple silicon and Intel</p>

<p align="center"><img src="website/public/images/app-overview.jpg" width="820" alt="The Overview screen in Diskectomy"></p>

Diskectomy shows where your Mac's storage went, tells you what is safe to remove and why, and keeps a record of everything it removes. It runs entirely on your Mac.

## Features

* **Overview:** disk use and how much space can safely come off.
* **Storage map:** ring and block maps. Drag anything into the removal tray, or drop files in from Finder.
* **Reports:** space by kind, age, size and type, with your largest files and folders. Export to Markdown.
* **Clean up:** app caches, Xcode and Simulator data, package downloads, hidden app caches, logs, installers, old device backups, project build folders, emulators, AI models, duplicate downloads, unpacked archives and more.
* **Always keep:** mark anything so it is never suggested or removed.
* **Large files:** filter by size, age and location.
* **Apps:** uninstall an app with its related data, or review leftovers.
* **Plain explanations:** what each item is, why it exists, when it last changed and what happens without it.
* **Similar photos:** finds pictures that look alike in Pictures, Desktop and Downloads with Apple's Vision framework. It suggests the sharpest copy to keep and never touches the Photos library.
* **Messages attachments:** large attachments older than three months are listed for you to look at one by one. They are never ticked, and the message database stays protected.
* **Recovery:** restore what you removed, or delete it for good. Keep items for any number of days. Caches and build folders that rebuild themselves take no space, and other items are compressed.
* **Menu bar:** the Diskectomy logo, how full the disk is, and an orange tag with how much could be cleaned. The panel shows the split and offers a one-click review. A quiet daily check and an optional notification are in Settings.
* **Command line:** a `diskectomy` command with the same checks and safety rules, with colour, bars and `--json`. Install it from Settings.
* **Siri and Shortcuts:** ask how full your Mac is, check what can be cleaned, clean safe items (it asks first) or undo the last clean.
* **Other Apple devices:** optionally add a reminder that appears on your iPhone, iPad and Apple Watch, or keep a status file in iCloud Drive for Shortcuts. No app is needed on those devices.
* **Ask:** on a Mac with Apple Intelligence, ask questions about the last check. The answer is written on your Mac, shown as text only, and never removes anything.
* **Updates:** from 1.1.0, a banner offers new versions. Install, skip or turn the check off.
* **Snapshots:** remove Time Machine local snapshots.
* **History:** every removal, with charts, search and CSV export.

<p align="center"><img src="website/public/images/app-clean.jpg" width="820" alt="The Clean up screen in Diskectomy"></p>

## How it decides

Every item gets a verdict with its reasons:

* **Safe to remove:** ticked for you. You still approve the list.
* **Check first:** stays unticked until you decide.
* **Keep:** left alone.

Four checks lead to that verdict:

1. **Protected places.** Keys, passwords, iCloud and cloud folders, Mail, Messages, media libraries and macOS itself can never be removed.
2. **Known folders.** What the item is, and whether it rebuilds itself.
3. **Live check.** Whether its app is open, and whether there is something personal inside.
4. **Tiny model.** A very small model on your Mac asks whether it looks like junk or like your own work.

The live check and the model can only make a verdict more cautious.

## Your files stay yours

* You see the full list before anything is removed.
* With recovery switched off, anything you pick by hand goes to the Trash.
* Removed items are kept for recovery for 30 days by default. You can change that to anything from 1 to 365 days, or delete at once. Things that rebuild themselves are not kept at all, so their space comes back immediately. Other items are compressed, and a checksum is verified before anything is restored.
* Nothing about your files leaves your Mac. The only network request checks GitHub for a newer version, and you can turn it off.
* An administrator password is only needed to delete Time Machine snapshots.

After a cache is removed, the app that made it builds it again, so its next launch or build can be slower.

## Install

1. Download the zip from [Releases](https://github.com/keshavgarg24/diskectomy/releases/latest) and unzip it.
2. Move **Diskectomy** to your Applications folder.
3. Open it. The app is not notarised by Apple, so macOS stops it the first time.
   * **macOS 15 or newer:** open **System Settings**, then **Privacy & Security**, and click **Open Anyway**.
   * **macOS 13 or 14:** right-click the app and choose **Open**.

To use the command in Terminal, open **Settings** in the app and choose **Install the command**.

**Skip the warning:** a file that did not come through a browser is not marked by macOS, so this opens normally. It downloads into a private folder and checks the file against its published SHA-256 before installing. The app is not notarised, so only do this if you trust this page. Paste it in Terminal (for an older version, copy its command from [Releases](https://diskectomy.keshavgarg.com/releases)):

```bash
d=$(mktemp -d) && curl -fsSL -o "$d/Diskectomy.zip" https://github.com/keshavgarg24/diskectomy/releases/download/v1.2.1/Diskectomy-1.2.1-universal.zip && echo "5ffa7fbcadb97f1076905be7a94bd4b4c8016e39553e48e14f7537268d4b690f  $d/Diskectomy.zip" | shasum -a 256 -c - && ditto -x -k "$d/Diskectomy.zip" /Applications; rm -rf "$d"
```

Full Disk Access is optional. Without it, macOS hides some folders and totals can run lower.

Coming from 1.0.0? Download this version once and replace the old app. Later versions can update from inside the app.

## Releases

See [what changed in each version](https://diskectomy.keshavgarg.com/releases).

## Support

If Diskectomy helped, you can [buy me a coffee](https://buymeacoffee.com/keshavgarg24) or star this repository.

## Contact

Made by [Keshav Garg](https://keshavgarg.com). Find me on [GitHub](https://github.com/keshavgarg24).
