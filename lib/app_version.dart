/// The version from pubspec.yaml. A test keeps the two the same.
const appVersion = '1.0.0';

/// The GitHub build number, such as 9 for the release "build-9". Set by
/// `--dart-define=BUILD_NUMBER=…` in build.yml, and empty in local builds.
const buildNumber = String.fromEnvironment('BUILD_NUMBER');

const versionLabel = 'Version $appVersion (${buildNumber == '' ? 'test build' : 'build $buildNumber'})';
