# 04. Sign-in (Cognito) and secure storage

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

## The four screens before the map

`AuthController` holds an `AuthPhase`:

| Phase | Shown |
|---|---|
| `loading` | "Đang khởi động…" while checking the stored session |
| `signedOut` | the email + password form |
| `signedIn` | the map |
| `noAccount` | the login worked but has no map (the admin login): a message pointing to the web `/admin` page, and Đăng xuất |

The app has **no admin screen** on purpose: admin work stays on the web.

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

## Account sheet and deleting your account

The App Store requires in-app account deletion for an app that has sign-up (guideline 5.1.1(v)). **Tài khoản** on the top bar
opens `AccountSheet` (the web's `AccountPanel.tsx`): 🎒 bag & avatar (moved out of 👥), 👋 Đăng xuất, and
🗑️ Xoá tài khoản. Delete asks you to type your own name, calls `DELETE /me` (`FriendsRepository.deleteMe`), then runs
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
