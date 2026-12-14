<p align="center">
  <img src="assets/branding/logo.png" alt="Takion app icon" width="128" />
</p>

<h1 align="center">Takion</h1>

<p align="center">
  <strong>An Android app to track your comic pulls, collection and reading, powered by <a href="https://metron.cloud">Metron</a>.</strong>
</p>

<p align="center">
  <a href="https://github.com/allanabiud/takion/releases/latest"><img src="https://img.shields.io/github/v/release/allanabiud/takion?style=for-the-badge&label=Latest%20release" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/Android-7.0%2B-green?style=for-the-badge" alt="Android 7.0 and up">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue?style=for-the-badge" alt="MIT license"></a>
</p>

<table align="center">
  <tr>
    <td><img src="assets/images/screenshots/home.png" width="200" alt="Home with this week's pulls and what to continue reading"></td>
    <td><img src="assets/images/screenshots/releases.png" width="200" alt="Releases of this week and your subscriptions"></td>
    <td><img src="assets/images/screenshots/library.png" width="200" alt="Library with your comics, what to read and your streak"></td>
    <td><img src="assets/images/screenshots/issue_details.png" width="200" alt="Details of a comic"></td>
  </tr>
  <tr>
    <td><img src="assets/images/screenshots/series_details.png" width="200" alt="Details of a series with your progress"></td>
    <td><img src="assets/images/screenshots/character.png" width="200" alt="Details of a character"></td>
    <td><img src="assets/images/screenshots/stats_share.png" width="200" alt="Reading stats as a picture to share"></td>
    <td><img src="assets/images/screenshots/metron_sync.png" width="200" alt="Sync with Metron, all caught up"></td>
  </tr>
</table>

## Features

### Pulls and releases

- **Releases**: See what is out last week, this week and next week, new first issues and final order cutoffs.
- **Subscriptions**: Subscribe to a series to have its comics pulled for you, and see when the next one is out.
- **Reminders**: Get a weekly notification about your pulls.
- **Widgets**: Keep this week's pulls, your next comic and your reading streak on your home screen.

### Library

- **Collection**: Track what you own, with its format, condition, price and notes.
- **Reading**: Mark comics as read, rate them, and see how far you are in each series.
- **Wishlist**: Keep a list of the comics you are looking for.
- **Reading lists**: Make your own, follow lists from Metron or story arcs, and import or export them.
- **Stats**: Follow your streak, goals, favorites and the value of your collection, and share them as pictures.

### Finding comics

- **Browse Metron**: Look up series, characters, creators, teams, story arcs and publishers.
- **Barcode scanner**: Scan comics to look them up or add several at once.
- **Bulk changes**: Collect, read, rate or wishlist many comics together, and undo it if needed.

### Made yours

- **Themes**: Choose from 11 color schemes or the colors of your wallpaper, in light, dark or pure black.
- **Home**: Pick the sections you want to see and their order.
- **Works offline**: Your library is on your phone. Changes are sent to Metron once you are connected.
- **Backups**: Save a backup to a file or to Google Drive.

## Install

Download the APK from the [latest release](https://github.com/allanabiud/takion/releases/latest). Most phones need `app-arm64-v8a-release.apk`.

You need a free [Metron](https://metron.cloud) account. The app shows you how to connect it when you first open it.

## Built with

| Part             | Package                                                 |
| ---------------- | ------------------------------------------------------- |
| App              | [Flutter](https://flutter.dev/)                         |
| State management | [Riverpod](https://riverpod.dev/)                       |
| Database         | [Drift](https://pub.dev/packages/drift)                 |
| Networking       | [Dio](https://pub.dev/packages/dio)                     |
| Logging          | [Talker](https://pub.dev/packages/talker)               |
| Backups          | [Google Drive API](https://pub.dev/packages/googleapis) |

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for setup, code generation, tests and guidelines.

## License

Takion is available under the [MIT license](LICENSE). Comic covers belong to their publishers.

Comic data comes from [Metron](https://metron.cloud).
