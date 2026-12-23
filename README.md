# CardScan

CardScan scans business cards and helps you keep the details organized. Capture a card with your Android phone, review the text recognized on the device, edit any fields, and save the contact to your card history.

## How it works

- Card text recognition runs on the phone using Google ML Kit.
- Reviewed card details are saved in CardScan's private storage on your device.
- You can organize cards by category and export contacts as CSV or vCard.
- If you choose to sign in with Google, CardScan can back up card details to spreadsheets in **your own Google Drive**. Each category can have its own spreadsheet.
- Card photos are processed and stored locally. They are not uploaded to the spreadsheet.

CardScan has no developer-operated backend server. The developer cannot access your local card database or your private Google Drive spreadsheets. Google Sign-In and Google Drive/Sheets handle the Google account and spreadsheet operations using the `drive.file` permission.

## Privacy

Read the [CardScan Privacy Policy](PRIVACY.md) for details about information handled by the app, storage, Google services, and deletion.

## Platform and technology

CardScan is currently developed and tested for Android. It is built with Flutter and Dart. Camera and gallery selection, on-device text recognition, local storage, Google sign-in, and optional Google Sheets backup are provided through the app's Flutter packages.

## Build and run

Install Flutter, connect an Android device or start an emulator, then run:

```powershell
flutter pub get
flutter run
```

## Security note

Do not commit signing keystores, `key.properties`, OAuth secrets, or passwords. Google OAuth client IDs used by Android apps are identifiers, not passwords; configure them in Google Cloud as described in the project setup notes.
