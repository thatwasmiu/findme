import 'package:findme/features/auth/data/google_login.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';

void main() {
  test('refused by Google, or closed by the person', () {
    GoogleSignInException e(GoogleSignInExceptionCode code, [String? text]) =>
        GoogleSignInException(code: code, description: text);
    const canceled = GoogleSignInExceptionCode.canceled;
    expect(googleRefused(e(canceled, '[16] Account reauth failed.')), isTrue);
    expect(
      googleRefused(e(canceled, 'activity is cancelled by the user.')),
      isFalse,
    );
    expect(googleRefused(e(canceled)), isFalse);
    expect(
      googleRefused(
        e(GoogleSignInExceptionCode.unknownError, 'Account reauth failed'),
      ),
      isFalse,
    );
  });
}
