/// The "web" OAuth client ID from the Google Cloud project. It is public by
/// design: it names the app to Google and gives no access by itself. Android
/// uses it too, together with the Android client that Google matches by package
/// name and signing key. The client secret isn't needed and must stay out of
/// the repository.
const googleWebClientId = '353119427800-3s09m0lf9i7i2ohnjesj598abr3u0d16.apps.googleusercontent.com';

/// The app's own hidden folder in the family's Drive, and nothing else there.
const driveScope = 'https://www.googleapis.com/auth/drive.appdata';
