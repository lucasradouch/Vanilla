# Vanilla

Vanilla is a folder and file organization tool for macOS.

[lucasradouch.com/vanilla](https://lucasradouch.com/vanilla)

## System Requirements

* Apple Silicon or Intel Mac
* macOS 14.5 or later

## Installation

Download [Vanilla.zip](https://github.com/lucasradouch/Vanilla/releases/latest/download/Vanilla.zip).

The zip is not signed with an Apple certificate. Unzip it, move Vanilla to the Applications folder, then right-click Vanilla and choose Open the first time.

## How to Use Vanilla

Vanilla lives in the menu bar. Click the icon and choose Settings to open the window.

The icon flashes while a cleanup is running, green when it finishes, yellow when there was nothing to change, and red when it fails.

### Choosing a Folder

On the first tab, drop a folder onto the Folder box or click Choose Folder. The folder has to still be on this Mac. If it is missing when you apply, Vanilla stops and does not write anything.

### Renaming

The Options box has a switch for Folders and a switch for Files. The line under each switch shows an example of the result. Click the gear to change that side:

* Separator: Spaces, Dashes, Underscores, or No Space
* Capitalization: All Lowercase, All Uppercase, Title Case, or No Change
* Replace symbols, in the folder options. Periods and other symbols are swapped for the separator. `hello.world` with dashes becomes `hello-world`.
* Delete empty folders, in the folder options

File extensions keep their dot. `example_file.txt` stays a `.txt` file.

### File Types

The list is the kinds of files Vanilla can move to the Trash. Each row has a light:

* Green, Keep all. Nothing in that group is selected.
* Yellow, Delete, followed by the extensions you picked.
* Red, Delete all. Every extension in that group is selected.

Click the gear on a row to choose extensions. The built-in groups are Audio, Image, Video, Text, Apple, Adobe, Archives, and Installers. The plus button adds a group of your own. Custom groups can be removed with the minus button. Built-in groups stay in the list.

### Preview

Click Apply. Vanilla lists every rename and every file that would go to the Trash, grouped by folder. Nothing is changed until you confirm. Cancel closes the preview and leaves the folder alone.

Confirmed deletions go to the Trash. If Delete empty folders is on, folders that are empty after that are removed, starting from the deepest ones. Hidden items, packages, and a folder named `Vanilla Backup` are left alone.

### Log

The Log tab lists recent cleanups. Clear removes the list. Vanilla keeps the latest 300 lines.

### Settings

* Profile. Import or export your options and file-type choices as a file.
* Open at Login. Launch Vanilla when you sign in. If macOS needs approval, use the System Settings button.
* Notifications. Turn on Show Notifications. The System Settings button asks macOS for permission. If the app was removed from Notification settings, that request puts the prompt back. If it is still off, System Settings opens.
* Sound. Glass when a cleanup finishes, Basso when it fails.

## Troubleshooting

1. Check the Log tab for the message from the last run
2. Confirm the folder is still where you chose it
3. If a file did not move, see whether its extension is selected
4. Quit Vanilla and open it again

There is no undo inside Vanilla. Files that were moved can be put back from the Trash. Renames have to be changed again by hand.

## Uninstallation

1. Quit Vanilla
2. Remove it from Login Items if you added it
3. Move Vanilla to the Trash

Vanilla is released under the [MIT License](LICENSE).

Lucas Radouch  
[@lucasradouch](https://x.com/lucasradouch)  
[dev@lucasradouch.com](mailto:dev@lucasradouch.com)
