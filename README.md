# NoThink

Save decisions and details once, then get them back without thinking. There is no account and no server.

- **One box to search or save.** Type or say `lunch = dal or rajma`, or `gate code is 4821`.
- **Several answers.** They take turns, or get picked at random.
- **Right time.** A lunch decision comes first at lunchtime.
- **Reminders** for dates such as birthdays.
- **Lock:** open it with a fingerprint, face or the phone's PIN. Off until turned on in Settings.
- **Backup:** save everything to a file and restore it on another phone. The file isn't encrypted.
- **Android only:** a home screen widget, and saving text from any app's share menu.

## Getting Started

Create your local config first; the build and tests need the file to exist:

```sh
cp .env.example .env
flutter pub get
flutter test
```

## Website

`site/` is the landing page, https://nothink-beta.vercel.app. Vercel deploys it from `main`. It has no build step.

The page's words and tone follow the product's motto, “Think less. Live more.” The film in `site/film/` comes in a wide and a tall cut; phones held upright get the tall one.

For a new version, replace the APK in `site/download/` and update its name, version, size and checksum in `site/index.html`.
