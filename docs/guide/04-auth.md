# 04. Sign-in (Cognito or Firebase) and secure storage

Files: `lib/features/auth/` — `data/cognito_api.dart`, `data/session_store.dart`, `data/auth_repository.dart`,
`presentation/auth_controller.dart`, `presentation/welcome_screen.dart`. Web twin: `web/src/auth.ts`, `SignIn.tsx`.

## How it works

Like the web, the app talks **directly** to Cognito's API. There is no redirect to a Cognito web page.

1. `login(email, password)` → `POST https://cognito-idp.<region>.amazonaws.com/` with header
   `X-Amz-Target: AWSCognitoIdentityProviderService.InitiateAuth` and `AuthFlow: USER_PASSWORD_AUTH`.
2. Cognito answers with an **access token** (lives 1 hour) and a **refresh token** (lives 30 days).
3. Both are saved as one `Session` in **secure storage**: the Android Keystore / iPhone Keychain. They are encrypted
   by the phone. (The web keeps them in `localStorage`, which any script on the page could read.)
4. Every API call asks `getAccessToken()`:
   - more than 60 s left → the stored access token;
   - nearly expired → trades the refresh token for a new access token (`REFRESH_TOKEN_AUTH`). If several calls ask
     at the same moment, they share **one** renewal;
   - Cognito refuses the refresh token → session deleted → you see the sign-in form;
   - no internet → `null` but the session is **kept**, so the next try can still renew.
5. `logout()` deletes the session here and revokes the refresh token at Cognito (best effort).

## With Firebase instead

`FIREBASE_AUTH_KEY` in the config swaps `CognitoApi` for `FirebaseApi` (both are an `IdpApi`: log in, renew, revoke);
everything above stays the same. The server must use the same one (travel-heatmap chapter 33). It adds:

- **Quên mật khẩu?**: Firebase emails a link. The form never says whether the address has an account.
- **Tiếp tục với Google** (`google_login.dart`): Google's picker on Android (`GOOGLE_CLIENT_ID`), Google's page in the system's
  sign-in sheet on the iPhone (`GOOGLE_IOS_CLIENT_ID`, OAuth with PKCE, nothing in Info.plist) gives an ID token, Firebase swaps it for a session, `POST /me` makes the account if it is the first time, then the one-phone check
  runs as after a password. The session is kept only once `/me` agreed. Signing out signs out of Google too.
  - **No account back.** The form says "Chưa đăng nhập xong với Google…" in the quiet colour, and Mật khẩu says the password
    is not saved yet. Android answers "canceled" both when the person closes the picker and when Google turns the app down,
    so the words fit both. `[16] Account reauth failed` (after an account was picked) also goes to Sentry as
    `sign-in: Google refused`.
  - **Works from your PC but not from Google Play?** Play signs the app with its own key. Add the SHA-1 of the **App signing
    key** (Play Console, not the upload key) to the app `app.findme.mobile.dev` in Firebase's project settings.
- **GitHub, Facebook, Discord** (`SOCIAL_LOGINS`): `SocialPage` (`browser_login.dart`) opens the server's page in the
  browser sheet (`flutter_web_auth_2`) with the hash of a random secret; the link back, `app.findme.mobile[.dev]://auth`,
  carries a ticket that is worthless without that secret. `POST /auth/social` then gives a Firebase token, or, the first
  time, asks for an email and its 6-digit code (`ProveEmailCard`). If Android ends the app meanwhile, press the button again.
- Only a refused refresh token signs you out; a busy Firebase or no internet does not.
- The debug console shows Firebase calls as `Firebase signInWithPassword` with the code, never a body.

## The four screens before the map

`AuthController` holds an `AuthPhase`:

| Phase | Shown |
|---|---|
| `loading` | "Đang khởi động…" while checking the stored session |
| `signedOut` | the email + password form |
| `signedIn` | the map |
| `noAccount` | the login worked but has no map (the admin login): a message pointing to the web `/admin` page, and Đăng xuất |

The app has **no admin screen** on purpose: admin work stays on the web.

**Signing out** shows the form at once and finishes behind it: the last upload (chapter 15), the push token, the login at
the provider, each with a time limit. The next sign-in waits for it, so it can never delete the new login. The app
closed meanwhile finishes it at its next start (`findme.leaving`). A login renewal still on its way when you sign out
does not bring the old login back (`AuthRepository`; the web's `getAccessToken` does the same).

## One phone per account

An account records from one phone at a time (the web can be signed in anywhere). The server's side is travel-heatmap
chapter 17 §15.

- **The phone's id** (`lib/core/storage/phone_id.dart`): 32 random hex characters made at the first start, kept in the
  secure storage, sent as `x-findme-phone` with every Find Me call (never to the check-in service). It is left out of
  iPhone backups, so a second iPhone never gets the same id. Reinstalling on Android makes a new id: a new phone, which
  needs a code.
- **Signing in** asks `POST /me/phone` before the map opens. If the account is on another phone, the welcome card shows
  `PhoneSwitchCard`: it says what will happen, emails a code only when asked, and the right code moves the account here.
  No answer (offline): you are signed out again and can retry.
  Closing the app at this step is fine (to read the email, say): `Prefs.phoneMove` brings the card back at the next start.
- **The old phone** gets `401 other-phone` at its next call. `ApiClient` tells `AuthController.otherPhone()`: tracking
  stops, points not sent yet are dropped, the session ends, and the sign-in form and a notification say why. The
  notification needs the notification permission; the app never asks for it here.
- **A locked iPhone** (not unlocked since it started) cannot read the id. The call goes without it, the server answers
  `400 phone`, and the tracker tries again later: nobody is signed out.

## Password managers

The form is wrapped in an `AutofillGroup` with `AutofillHints.username` / `password`, so Google Password Manager (and
the iPhone Keychain) offer to save and fill the password, like the web's `autocomplete` attributes.

## Sign-up

"Chưa có tài khoản? Đăng ký" under the form switches it to sign-up, like the web's `<SignIn register>`:

1. Name, email, password → `POST /signup` on the Find Me API (no token: there is no account yet). The server keeps
   the name and email for 15 minutes and emails a 6-digit code through its own mail providers, not Cognito's
   sender (that one allows only ~50 emails a day for everyone; travel-heatmap chapter 7 §6). The password stays in
   the form, in memory only.
2. The code and the password → `POST /signup/verify`; the server creates the account, then the app signs in at once
   with `InitiateAuth`. A refused password shows the usual message: fix it on the same screen and press Xác nhận
   again with the same code. "Gửi lại mã" just calls `/signup` again, and the new code replaces the old (4 emails a
   day per address).

There is no invite code any more. A sign-in with an email the old sign-up left unconfirmed jumps back to the sign-up
form, which sends a new code. The calls are `signUp` and `confirmSignUp` in `AuthRepository` (through `SignupApi`);
the modes live in `SignInForm`.

## Setting or changing your password

**Tài khoản → Mật khẩu** (`password_setting.dart`). The row says whether the account has a password
(`IdpApi.passwordInfo`, asked each time the page opens) and opens the form. The app talks to Cognito or Firebase
directly; the Find Me server has no part in it.

| Account | What the form asks | What happens |
|---|---|---|
| Google only (Firebase) | a new password | `accounts:update`. Signing in with the email works from then on, Google still does |
| has a password (Firebase) | the current and a new one | `accounts:signInWithPassword` proves the current one, then `accounts:update` |
| Cognito (always has one) | the current and a new one | `ChangePassword` |
| joined with GitHub, Facebook or Discord | the same, plus a line that points to the email link | the server gave the account a password nobody knows, and Firebase cannot tell that from a chosen one |
| address not proven, or none | no row | a password would open nothing |

- **Recent sign-in.** Firebase takes a first password only shortly after a sign-in (`CREDENTIAL_TOO_OLD_LOGIN_AGAIN`, our
  `too-old`). Then Google's picker opens once more. The Google id in its token must be the one linked to the account; this
  is checked before Firebase sees the token, because another Google account would make a new user there.
- **This phone stays signed in.** Firebase ends every refresh token of the account on a password change and answers with a
  new session, which takes the old one's place. A renewal that comes up meanwhile waits for it (`AuthRepository._changing`),
  and a refused renewal never ends a session that was replaced. Other places (the web) are signed out when their token
  runs out, within an hour. Cognito leaves all sessions alone.
- **A lost answer.** The app tries the new password: if it signs in, the change is done; if it is refused, nothing changed; if
  there is still no network, the form says it cannot tell.
- **Email me a link** (Firebase): the same mail as "Quên mật khẩu?". Choosing a password there signs this phone out within
  the hour.
- The rules (8 characters, upper, lower, number, symbol) are checked on the phone first, then by the provider.
- What is typed stays in the two fields: not logged, not in Sentry, not saved, and gone once it worked.

## Account sheet and deleting your account

The App Store requires in-app account deletion for an app that has sign-up (guideline 5.1.1(v)). **Tài khoản** on the top bar
opens `AccountSheet` (the web's `AccountPanel.tsx`): bag & avatar (moved out of 👥), the password (above), a preview of your look with
Kho kiểu, and the settings in one card per category (on the map, app, phone); a row shows how it is set and opens its
choices in a sheet of its own. Then Đăng xuất, and
Xoá tài khoản. The page scrolls under its title, so the last button is in reach on any phone. Delete asks you to type your own name, calls `DELETE /me` (`FriendsRepository.deleteMe`), then runs
the deliberate `signOut()`, so the tracker stops and forgets its token too. The server removes everything the admin
page's remove does. `Me.owner` (from `GET /me`) hides the button on the original account (the server refuses it with
400 `owner` anyway). A failed delete says to try again: the server switches the account off first, so a retry
finishes it, and a 401/403 on the retry just signs out.

## Error messages

`signInMessage()` turns error codes into the web's Vietnamese wording (the table in `SignIn.tsx`): Cognito's
`NotAuthorizedException` → "Sai email hoặc mật khẩu.", and the sign-up routes' own `{error}` names: `code` → "Mã không
đúng hoặc đã hết hạn.", `email` → "Email này đã có tài khoản.", `too-many`, `mail`, `name`, `bad-email`. The server's
`password` becomes `InvalidPasswordException`, so it reads as before. When a Cognito trigger refuses
(`UserLambdaValidationException`), its text is shown as is, without Cognito's "PreSignUp failed with error" prefix
(`AuthError.detail`).

## Tests

`test/features/auth/` — the web's `auth.test.ts` cases ported (fake HTTP adapter, in-memory session store), plus the
phase changes and the welcome screen.

Next: [05. The map and paw prints](05-map-and-paws.md).
