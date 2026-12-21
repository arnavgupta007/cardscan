# CardScan Privacy Policy

**Effective date:** [MONTH DAY, YEAR]  
**Developer:** [YOUR NAME OR BUSINESS]  
**Privacy contact:** [YOUR CONTACT EMAIL]

## Summary

CardScan reads business-card photos on your Android device using on-device Google ML Kit. The app stores the card details and, after you choose Google sign-in, writes them to a spreadsheet in your own Google Drive. CardScan has no developer-operated backend server. The developer cannot access your local database or private spreadsheet.

## Information CardScan handles

When you scan a card, CardScan processes the selected image and the text fields you review: name, designation, company, phone, email, website, address, notes, and scan time. OCR runs on the device. If you save the card, text details are stored in the app's private local database. Original card photos are stored in the app's private `Documents/card_photos` folder until you delete them or remove the card.

If you sign in, Google Sign-In provides the account name, email address, and profile image displayed by CardScan. When you choose to back up a card, CardScan sends the reviewed text fields over HTTPS to Google Sheets in a spreadsheet created in that Google account's Drive. Card photos are not uploaded to the spreadsheet.

CardScan does not operate a server and does not receive copies of the spreadsheet data. Google processes sign-in and Drive/Sheets requests under Google's terms and privacy policy. When you choose to export a CSV or vCard, Android shares that file with the app or destination you select.

## Third-party services

- Google Sign-In for account authentication.
- Google Drive and Google Sheets for the spreadsheet you choose to create and use.
- Google ML Kit Text Recognition runs on-device for OCR; card images are not sent to a developer server for recognition.
- Android's system photo picker, camera picker, and share sheet are used when you choose those actions.

## Storage and security

Local data is stored in CardScan's private application storage. Network requests to Google's APIs use HTTPS and the user's Google authorization. CardScan requests the `drive.file` scope, which limits app access to the files the app uses. No security method can guarantee absolute security; keep your device and Google account protected.

## Retention and deletion

Use **Settings → Delete stored photos** to remove local card images while keeping text details. Use **Settings → Delete my data → Delete local data** to remove local card records, photos, and pending sync operations. This does not delete the Google spreadsheet. Delete the spreadsheet separately in Google Drive. Revoke access at [Google Account connections](https://myaccount.google.com/connections). If the spreadsheet is shared with other people, manage those shares in Google Drive as well.

## Children's privacy

CardScan is a business-card utility and is not designed for children. [Confirm your intended audience and replace this text if needed.]

## Changes and contact

We may update this policy when the app changes. The current policy will be available at the public URL linked in the app and Play Store listing. For privacy questions or deletion assistance, contact **[YOUR CONTACT EMAIL]**.
