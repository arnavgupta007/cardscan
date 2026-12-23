# CardScan Privacy Policy

**Effective date:** December 23, 2026  
**Developer:** Arnav Gupta  
**Privacy contact:** gdg.geu.arnavgupta.25062004@gmail.com

## Summary

CardScan reads business-card photos on your Android device using on-device Google ML Kit. The app stores the card details and, after you choose Google sign-in, writes them to spreadsheets in your own Google Drive. CardScan has no developer-operated backend server. The developer cannot access your local database or private spreadsheets.

## Information CardScan handles

When you scan a card, CardScan processes the selected image and the text fields you review: name, designation, company, phone, email, website, address, notes, and scan time. OCR runs on the device. If you save the card, its text details are stored in the app's private local database. Original card photos are stored in the app's private `Documents/card_photos` folder until you delete them or remove the card.

If you sign in, Google Sign-In provides your account name, email address, and profile image for display in the app. When you choose to back up a card, CardScan sends its reviewed text fields over HTTPS to a spreadsheet in the Google account you chose. Card photos are not uploaded to the spreadsheet. CardScan requests Google's `drive.file` scope and uses it for files created or opened by CardScan.

CardScan does not operate a server and does not receive copies of spreadsheet data. Google processes sign-in and Drive/Sheets requests under Google's terms and privacy policy. When you export a CSV or vCard, Android shares the file with the app or destination you select. If you choose **Save to phone contacts**, CardScan requests contacts permission at that time and writes the selected card details to your device's contacts.

## Third-party services

- Google Sign-In for account authentication.
- Google Drive and Google Sheets for spreadsheets you choose to create and use.
- Google ML Kit Text Recognition for on-device OCR; card images are not sent to a developer server for recognition.
- Android system photo and share interfaces when you choose those actions.
- Your device's contacts service when you choose to save a card to contacts.

## Storage and security

Local data is stored in CardScan's private application storage. Network requests to Google's APIs use HTTPS and your Google authorization. CardScan requests the `drive.file` scope. CardScan does not run a developer backend or store a copy of your spreadsheet data. No security method can guarantee absolute security; keep your device and Google account protected.

## Retention and deletion

Use **Settings → Delete stored photos** to remove local card images while keeping text details. Use **Settings → Delete my data → Delete local data** to remove local card records, photos, and pending sync operations. This does not delete Google spreadsheets. Delete those separately in Google Drive. Deleting a category in CardScan deletes that category's linked spreadsheet from your Google Drive after queued card moves finish syncing. Revoke CardScan access at [Google Account connections](https://myaccount.google.com/connections). If a spreadsheet is shared with other people, manage those shares in Google Drive as well.

## Children's privacy

CardScan is a business-card utility intended for general audiences and is not designed for children under 13. It does not knowingly collect personal information directly from children.

## Changes and privacy questions

This policy may be updated when the app changes. The current policy will be available at the public URL linked from the app and its store listing. For privacy questions or deletion assistance, email **gdg.geu.arnavgupta.25062004@gmail.com**.
