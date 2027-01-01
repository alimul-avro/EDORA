# Changelog

## [1.2.0]

### Added
- **Local sync** switch, off at first. Your own PCs and Android phones keep each other up to date over your Wi-Fi or network, encrypted, without internet or an account. You allow each new device on both sides after comparing a 6-digit number.
- Shared: students, staff, classes, attendance, exams, fees, finance and user accounts.
- Stays on each device: language, theme, logo files, backups, the audit log and who is signed in.

### Good to know
- At least one of the devices must be a Windows PC, and all of them need version 1.2.0 or newer.
- Sync is not a backup. What you delete on one device is deleted on the others too.

### Security
- While the switch is off, EDORA opens no port and sends nothing. While it is on, EDORA talks only to devices that you allowed, at private network addresses.

## [1.1.0] - 2027-01-01

### Added
- **Internet access** switch. EDORA makes no connection until you allow it, and contacts only GitHub, for updates only.
- **Update automatically** switch. EDORA looks for a new version once a day and installs it while you aren't using it: on Windows when you close it, on Android in the background, downloading on Wi-Fi only.
- **Check for updates** button that downloads the new version and shows what changed.
- The Android app updates itself too, and is now published as a signed APK.

### Security
- Updates are installed only when they are signed with the project's own key. A failed install leaves the old version in place.
- The Android app now has the `INTERNET` permission, which only the updater uses.

