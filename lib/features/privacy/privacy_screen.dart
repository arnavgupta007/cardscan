import 'package:material_ui/material_ui.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Privacy')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: const [
        Text(
          'CardScan privacy',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        SizedBox(height: 16),
        Text(
          'Card photos are processed on your phone. CardScan stores saved card details on your phone and, if you choose Google sign-in, writes them to a spreadsheet in your own Google Drive. The developer does not operate a backend server and cannot see your local cards or private spreadsheet.',
        ),
        SizedBox(height: 16),
        Text(
          'Information handled',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        Text(
          'The app handles the card photo you select and the text fields you review (name, work details, phone, email, website, address and notes). Google Sign-In also provides the account name, email and profile photo shown in the app.',
        ),
        SizedBox(height: 16),
        Text(
          'Storage and services',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        Text(
          'OCR runs on-device with Google ML Kit. Card text and photos are kept in app-private local storage. Photos can be deleted separately while card text remains. If signed in, card text is sent over HTTPS to Google Drive/Sheets in the account you chose. Google Sign-In and Google Drive/Sheets are the app’s third-party services. CardScan sends no card data to a developer server.',
        ),
        SizedBox(height: 16),
        Text(
          'Deleting data',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        Text(
          'Use Settings → Delete my data to remove local cards and photos, sign out, and see links and steps to revoke CardScan access and delete the spreadsheet from Google Drive. Removing local data does not delete the spreadsheet.',
        ),
        SizedBox(height: 16),
        Text(
          'Contact',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        Text('Privacy contact: [REPLACE WITH YOUR CONTACT EMAIL]'),
      ],
    ),
  );
}
