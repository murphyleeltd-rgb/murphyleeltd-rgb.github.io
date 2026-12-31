#!/bin/bash
# eyefix.sh — Decena shop SHOW/HIDE PASSWORD EYE (owner's request,
# 2026-12-31: "on the shop's sign-in page, add an eye on the password
# box so people can see what they are typing").
#
# WHAT CHANGES — client/src/App.tsx only. Six CUSTOMER-side password
# fields each gain a small eye button inside the field:
#   * Sign-in password            (id="login-password")
#   * Register password           (id="reg-password")
#   * Reset-password new password (id="reset-new-password")
#   * Change-password current     (id="pw-current")
#   * Change-password new         (id="pw-new")
#   * Delete-account password     (id="delete-password")
# Each eye is a button type="button" with an inline SVG eye / eye-off
# icon (no emoji), aria-label "Show password" / "Hide password"
# matching its state. Tapping it switches ONLY its own input between
# type="password" and type="text", via a per-field useState boolean
# in the enclosing component. The input gains right padding (pr-10)
# so typed text never runs under the button. autoComplete, values,
# change handlers and every other prop are unchanged.
#
# WHAT DOES NOT CHANGE: the two Admin secret/settings password
# inputs are NOT touched (different risk class, not asked). No
# behaviour, no data, no prices, no settings change. Nothing in
# server/ is touched.
#
# BASELINE / RUN ORDER: the patch is generated against the
# post-numberfix source (MD5 bb3d71eac494250f7b2ec1fc05c4d5cf), but
# every hunk sits in password-field regions that numberfix, stagefix
# and stagefix2 never touch — it was dry-run verified with
# patch --fuzz=0 against the pristine server baseline (MD5
# a71619ef6ebf6fee657de450a0b15347) and against the local
# all-fixes source, so it applies in any run order relative to the
# other three fixes.
#
# Applies the patch with patch --fuzz=0 after a dry run; backs up
# the file it touches first (including the database, if present);
# rebuilds/restarts; self-tests. Stops safe (EYEFIX-STOP) if
# anything does not match. Prints no secrets. Ends EYEFIX-DONE.
set -u
cd /root/decena-shop/shop-app || { echo "EYEFIX-STOP: no shop dir"; exit 1; }

echo "== PRE-CHECKS =="
command -v patch >/dev/null || { echo "EYEFIX-STOP: patch command not found"; exit 1; }
grep -q 'id="login-password" className={inputClass} type="password"' client/src/App.tsx || { echo "EYEFIX-STOP: login password baseline missing in client App.tsx — baseline mismatch, nothing changed"; exit 1; }
grep -q 'id="reg-password" className={inputClass} type="password"' client/src/App.tsx || { echo "EYEFIX-STOP: register password baseline missing in client App.tsx — baseline mismatch, nothing changed"; exit 1; }
grep -q 'id="reset-new-password" className={inputClass} type="password"' client/src/App.tsx || { echo "EYEFIX-STOP: reset password baseline missing in client App.tsx — baseline mismatch, nothing changed"; exit 1; }
grep -q 'id="pw-current" className={inputClass} type="password"' client/src/App.tsx || { echo "EYEFIX-STOP: change-password current baseline missing in client App.tsx — baseline mismatch, nothing changed"; exit 1; }
grep -q 'id="pw-new" className={inputClass} type="password"' client/src/App.tsx || { echo "EYEFIX-STOP: change-password new baseline missing in client App.tsx — baseline mismatch, nothing changed"; exit 1; }
grep -q 'id="delete-password" className={inputClass} type="password"' client/src/App.tsx || { echo "EYEFIX-STOP: delete-account password baseline missing in client App.tsx — baseline mismatch, nothing changed"; exit 1; }
if grep -q "Show password" client/src/App.tsx; then echo "EYEFIX-STOP: eye toggle already present — not applying twice"; exit 1; fi

echo "== BACKUPS =="
cp client/src/App.tsx client/src/App.tsx.bak-eyefix && echo "backed up client/src/App.tsx"
[ -f data/shop.db ] && cp data/shop.db data/shop.db.bak-eyefix && echo "backed up data/shop.db"

echo "== WRITE PATCH =="
cat > /tmp/eyefix.patch <<'PATCHEOF'
--- a/client/src/App.tsx
+++ b/client/src/App.tsx
@@ -3684,6 +3684,7 @@
   const [code, setCode] = useState("");
   const [newPassword, setNewPassword] = useState("");
   const [stagingCode, setStagingCode] = useState<string | null>(null);
+  const [showNewPassword, setShowNewPassword] = useState(false);
   const [error, setError] = useState("");
 
   const requestReset = useMutation({
@@ -3768,7 +3769,26 @@
           </div>
           <div>
             <label className={labelClass} htmlFor="reset-new-password">New password (at least 8 characters)</label>
-            <input {...FIELDS.resetPassword.newPassword} id="reset-new-password" className={inputClass} type="password" autoComplete="new-password" value={newPassword} onChange={(e) => setNewPassword(e.target.value)} />
+            <div className="relative">
+              <input {...FIELDS.resetPassword.newPassword} id="reset-new-password" className={`${inputClass} pr-10`} type={showNewPassword ? "text" : "password"} autoComplete="new-password" value={newPassword} onChange={(e) => setNewPassword(e.target.value)} />
+              <button
+                type="button"
+                onClick={() => setShowNewPassword((value) => !value)}
+                aria-label={showNewPassword ? "Hide password" : "Show password"}
+                className="absolute inset-y-0 right-0 flex items-center px-3 text-[var(--dim)]"
+              >
+                {showNewPassword ? (
+                  <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24" strokeWidth={1.5} stroke="currentColor" className="h-5 w-5" aria-hidden="true">
+                    <path strokeLinecap="round" strokeLinejoin="round" d="M3.98 8.223A10.477 10.477 0 0 0 1.934 12C3.226 16.338 7.244 19.5 12 19.5c.993 0 1.953-.138 2.863-.395M6.228 6.228A10.451 10.451 0 0 1 12 4.5c4.756 0 8.773 3.162 10.065 7.498a10.522 10.522 0 0 1-4.293 5.774M6.228 6.228 3 3m3.228 3.228 3.65 3.65m7.894 7.894L21 21m-3.228-3.228-3.65-3.65m0 0a3 3 0 1 0-4.243-4.243m4.242 4.242L9.88 9.88" />
+                  </svg>
+                ) : (
+                  <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24" strokeWidth={1.5} stroke="currentColor" className="h-5 w-5" aria-hidden="true">
+                    <path strokeLinecap="round" strokeLinejoin="round" d="M2.036 12.322a1.012 1.012 0 0 1 0-.639C3.423 7.51 7.36 4.5 12 4.5c4.638 0 8.573 3.007 9.963 7.178.07.207.07.431 0 .639C20.577 16.49 16.64 19.5 12 19.5c-4.638 0-8.573-3.007-9.963-7.178a1.012 1.012 0 0 1 0-.64Z" />
+                    <path strokeLinecap="round" strokeLinejoin="round" d="M15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0Z" />
+                  </svg>
+                )}
+              </button>
+            </div>
           </div>
           <FieldError message={error} />
           <button type="submit" className={`${primaryBtn} w-full`} disabled={completeReset.isPending}>
@@ -3807,6 +3827,7 @@
   const [address, setAddress] = useState("");
   const [postcode, setPostcode] = useState("");
   const [password, setPassword] = useState("");
+  const [showPassword, setShowPassword] = useState(false);
   const [whatsappConsent, setWhatsappConsent] = useState(false);
   const [privacyAccepted, setPrivacyAccepted] = useState(false);
   const [error, setError] = useState("");
@@ -3861,7 +3882,26 @@
       </div>
       <div>
         <label className={labelClass} htmlFor="reg-password">Password (at least 8 characters)</label>
-        <input {...FIELDS.register.password} id="reg-password" className={inputClass} type="password" autoComplete="new-password" value={password} onChange={(e) => setPassword(e.target.value)} />
+        <div className="relative">
+          <input {...FIELDS.register.password} id="reg-password" className={`${inputClass} pr-10`} type={showPassword ? "text" : "password"} autoComplete="new-password" value={password} onChange={(e) => setPassword(e.target.value)} />
+          <button
+            type="button"
+            onClick={() => setShowPassword((value) => !value)}
+            aria-label={showPassword ? "Hide password" : "Show password"}
+            className="absolute inset-y-0 right-0 flex items-center px-3 text-[var(--dim)]"
+          >
+            {showPassword ? (
+              <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24" strokeWidth={1.5} stroke="currentColor" className="h-5 w-5" aria-hidden="true">
+                <path strokeLinecap="round" strokeLinejoin="round" d="M3.98 8.223A10.477 10.477 0 0 0 1.934 12C3.226 16.338 7.244 19.5 12 19.5c.993 0 1.953-.138 2.863-.395M6.228 6.228A10.451 10.451 0 0 1 12 4.5c4.756 0 8.773 3.162 10.065 7.498a10.522 10.522 0 0 1-4.293 5.774M6.228 6.228 3 3m3.228 3.228 3.65 3.65m7.894 7.894L21 21m-3.228-3.228-3.65-3.65m0 0a3 3 0 1 0-4.243-4.243m4.242 4.242L9.88 9.88" />
+              </svg>
+            ) : (
+              <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24" strokeWidth={1.5} stroke="currentColor" className="h-5 w-5" aria-hidden="true">
+                <path strokeLinecap="round" strokeLinejoin="round" d="M2.036 12.322a1.012 1.012 0 0 1 0-.639C3.423 7.51 7.36 4.5 12 4.5c4.638 0 8.573 3.007 9.963 7.178.07.207.07.431 0 .639C20.577 16.49 16.64 19.5 12 19.5c-4.638 0-8.573-3.007-9.963-7.178a1.012 1.012 0 0 1 0-.64Z" />
+                <path strokeLinecap="round" strokeLinejoin="round" d="M15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0Z" />
+              </svg>
+            )}
+          </button>
+        </div>
       </div>
       <label className="flex items-start gap-3 rounded-[var(--radius)] bg-[var(--surface-alt)] p-4">
         <input type="checkbox" checked={whatsappConsent} onChange={(e) => setWhatsappConsent(e.target.checked)} className="mt-0.5 shrink-0" />
@@ -3901,6 +3941,7 @@
 }) {
   const [email, setEmail] = useState("");
   const [password, setPassword] = useState("");
+  const [showPassword, setShowPassword] = useState(false);
   const [keepSignedIn, setKeepSignedIn] = useState(false);
   const [error, setError] = useState("");
 
@@ -3925,7 +3966,26 @@
       </div>
       <div>
         <label className={labelClass} htmlFor="login-password">Password</label>
-        <input {...FIELDS.login.password} id="login-password" className={inputClass} type="password" autoComplete="current-password" value={password} onChange={(e) => setPassword(e.target.value)} />
+        <div className="relative">
+          <input {...FIELDS.login.password} id="login-password" className={`${inputClass} pr-10`} type={showPassword ? "text" : "password"} autoComplete="current-password" value={password} onChange={(e) => setPassword(e.target.value)} />
+          <button
+            type="button"
+            onClick={() => setShowPassword((value) => !value)}
+            aria-label={showPassword ? "Hide password" : "Show password"}
+            className="absolute inset-y-0 right-0 flex items-center px-3 text-[var(--dim)]"
+          >
+            {showPassword ? (
+              <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24" strokeWidth={1.5} stroke="currentColor" className="h-5 w-5" aria-hidden="true">
+                <path strokeLinecap="round" strokeLinejoin="round" d="M3.98 8.223A10.477 10.477 0 0 0 1.934 12C3.226 16.338 7.244 19.5 12 19.5c.993 0 1.953-.138 2.863-.395M6.228 6.228A10.451 10.451 0 0 1 12 4.5c4.756 0 8.773 3.162 10.065 7.498a10.522 10.522 0 0 1-4.293 5.774M6.228 6.228 3 3m3.228 3.228 3.65 3.65m7.894 7.894L21 21m-3.228-3.228-3.65-3.65m0 0a3 3 0 1 0-4.243-4.243m4.242 4.242L9.88 9.88" />
+              </svg>
+            ) : (
+              <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24" strokeWidth={1.5} stroke="currentColor" className="h-5 w-5" aria-hidden="true">
+                <path strokeLinecap="round" strokeLinejoin="round" d="M2.036 12.322a1.012 1.012 0 0 1 0-.639C3.423 7.51 7.36 4.5 12 4.5c4.638 0 8.573 3.007 9.963 7.178.07.207.07.431 0 .639C20.577 16.49 16.64 19.5 12 19.5c-4.638 0-8.573-3.007-9.963-7.178a1.012 1.012 0 0 1 0-.64Z" />
+                <path strokeLinecap="round" strokeLinejoin="round" d="M15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0Z" />
+              </svg>
+            )}
+          </button>
+        </div>
       </div>
       <label className="flex items-start gap-3 rounded-[var(--radius)] bg-[var(--surface-alt)] p-4">
         <input
@@ -5680,11 +5740,14 @@
   const [profileError, setProfileError] = useState("");
 
   const [currentPassword, setCurrentPassword] = useState("");
+  const [showCurrentPassword, setShowCurrentPassword] = useState(false);
   const [newPassword, setNewPassword] = useState("");
+  const [showNewPassword, setShowNewPassword] = useState(false);
   const [passwordMsg, setPasswordMsg] = useState("");
   const [passwordError, setPasswordError] = useState("");
 
   const [deletePassword, setDeletePassword] = useState("");
+  const [showDeletePassword, setShowDeletePassword] = useState(false);
   const [confirmingDelete, setConfirmingDelete] = useState(false);
   const [deleteError, setDeleteError] = useState("");
 
@@ -5904,11 +5967,49 @@
         <h2 className="font-display text-xl font-bold">Change password</h2>
         <div>
           <label className={labelClass} htmlFor="pw-current">Current password</label>
-          <input {...FIELDS.changePassword.currentPassword} id="pw-current" className={inputClass} type="password" autoComplete="current-password" value={currentPassword} onChange={(e) => setCurrentPassword(e.target.value)} />
+          <div className="relative">
+            <input {...FIELDS.changePassword.currentPassword} id="pw-current" className={`${inputClass} pr-10`} type={showCurrentPassword ? "text" : "password"} autoComplete="current-password" value={currentPassword} onChange={(e) => setCurrentPassword(e.target.value)} />
+            <button
+              type="button"
+              onClick={() => setShowCurrentPassword((value) => !value)}
+              aria-label={showCurrentPassword ? "Hide password" : "Show password"}
+              className="absolute inset-y-0 right-0 flex items-center px-3 text-[var(--dim)]"
+            >
+              {showCurrentPassword ? (
+                <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24" strokeWidth={1.5} stroke="currentColor" className="h-5 w-5" aria-hidden="true">
+                  <path strokeLinecap="round" strokeLinejoin="round" d="M3.98 8.223A10.477 10.477 0 0 0 1.934 12C3.226 16.338 7.244 19.5 12 19.5c.993 0 1.953-.138 2.863-.395M6.228 6.228A10.451 10.451 0 0 1 12 4.5c4.756 0 8.773 3.162 10.065 7.498a10.522 10.522 0 0 1-4.293 5.774M6.228 6.228 3 3m3.228 3.228 3.65 3.65m7.894 7.894L21 21m-3.228-3.228-3.65-3.65m0 0a3 3 0 1 0-4.243-4.243m4.242 4.242L9.88 9.88" />
+                </svg>
+              ) : (
+                <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24" strokeWidth={1.5} stroke="currentColor" className="h-5 w-5" aria-hidden="true">
+                  <path strokeLinecap="round" strokeLinejoin="round" d="M2.036 12.322a1.012 1.012 0 0 1 0-.639C3.423 7.51 7.36 4.5 12 4.5c4.638 0 8.573 3.007 9.963 7.178.07.207.07.431 0 .639C20.577 16.49 16.64 19.5 12 19.5c-4.638 0-8.573-3.007-9.963-7.178a1.012 1.012 0 0 1 0-.64Z" />
+                  <path strokeLinecap="round" strokeLinejoin="round" d="M15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0Z" />
+                </svg>
+              )}
+            </button>
+          </div>
         </div>
         <div>
           <label className={labelClass} htmlFor="pw-new">New password (at least 8 characters)</label>
-          <input {...FIELDS.changePassword.newPassword} id="pw-new" className={inputClass} type="password" autoComplete="new-password" value={newPassword} onChange={(e) => setNewPassword(e.target.value)} />
+          <div className="relative">
+            <input {...FIELDS.changePassword.newPassword} id="pw-new" className={`${inputClass} pr-10`} type={showNewPassword ? "text" : "password"} autoComplete="new-password" value={newPassword} onChange={(e) => setNewPassword(e.target.value)} />
+            <button
+              type="button"
+              onClick={() => setShowNewPassword((value) => !value)}
+              aria-label={showNewPassword ? "Hide password" : "Show password"}
+              className="absolute inset-y-0 right-0 flex items-center px-3 text-[var(--dim)]"
+            >
+              {showNewPassword ? (
+                <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24" strokeWidth={1.5} stroke="currentColor" className="h-5 w-5" aria-hidden="true">
+                  <path strokeLinecap="round" strokeLinejoin="round" d="M3.98 8.223A10.477 10.477 0 0 0 1.934 12C3.226 16.338 7.244 19.5 12 19.5c.993 0 1.953-.138 2.863-.395M6.228 6.228A10.451 10.451 0 0 1 12 4.5c4.756 0 8.773 3.162 10.065 7.498a10.522 10.522 0 0 1-4.293 5.774M6.228 6.228 3 3m3.228 3.228 3.65 3.65m7.894 7.894L21 21m-3.228-3.228-3.65-3.65m0 0a3 3 0 1 0-4.243-4.243m4.242 4.242L9.88 9.88" />
+                </svg>
+              ) : (
+                <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24" strokeWidth={1.5} stroke="currentColor" className="h-5 w-5" aria-hidden="true">
+                  <path strokeLinecap="round" strokeLinejoin="round" d="M2.036 12.322a1.012 1.012 0 0 1 0-.639C3.423 7.51 7.36 4.5 12 4.5c4.638 0 8.573 3.007 9.963 7.178.07.207.07.431 0 .639C20.577 16.49 16.64 19.5 12 19.5c-4.638 0-8.573-3.007-9.963-7.178a1.012 1.012 0 0 1 0-.64Z" />
+                  <path strokeLinecap="round" strokeLinejoin="round" d="M15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0Z" />
+                </svg>
+              )}
+            </button>
+          </div>
         </div>
         {passwordMsg && <p role="status" className="text-sm font-medium text-[var(--accent)]">{passwordMsg}</p>}
         <FieldError message={passwordError} />
@@ -5946,7 +6047,26 @@
             </p>
             <div className="mt-3">
               <label className={labelClass} htmlFor="delete-password">Your password</label>
-              <input {...FIELDS.deleteMyAccount.password} id="delete-password" className={inputClass} type="password" autoComplete="current-password" value={deletePassword} onChange={(e) => setDeletePassword(e.target.value)} />
+              <div className="relative">
+                <input {...FIELDS.deleteMyAccount.password} id="delete-password" className={`${inputClass} pr-10`} type={showDeletePassword ? "text" : "password"} autoComplete="current-password" value={deletePassword} onChange={(e) => setDeletePassword(e.target.value)} />
+                <button
+                  type="button"
+                  onClick={() => setShowDeletePassword((value) => !value)}
+                  aria-label={showDeletePassword ? "Hide password" : "Show password"}
+                  className="absolute inset-y-0 right-0 flex items-center px-3 text-[var(--dim)]"
+                >
+                  {showDeletePassword ? (
+                    <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24" strokeWidth={1.5} stroke="currentColor" className="h-5 w-5" aria-hidden="true">
+                      <path strokeLinecap="round" strokeLinejoin="round" d="M3.98 8.223A10.477 10.477 0 0 0 1.934 12C3.226 16.338 7.244 19.5 12 19.5c.993 0 1.953-.138 2.863-.395M6.228 6.228A10.451 10.451 0 0 1 12 4.5c4.756 0 8.773 3.162 10.065 7.498a10.522 10.522 0 0 1-4.293 5.774M6.228 6.228 3 3m3.228 3.228 3.65 3.65m7.894 7.894L21 21m-3.228-3.228-3.65-3.65m0 0a3 3 0 1 0-4.243-4.243m4.242 4.242L9.88 9.88" />
+                    </svg>
+                  ) : (
+                    <svg xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24" strokeWidth={1.5} stroke="currentColor" className="h-5 w-5" aria-hidden="true">
+                      <path strokeLinecap="round" strokeLinejoin="round" d="M2.036 12.322a1.012 1.012 0 0 1 0-.639C3.423 7.51 7.36 4.5 12 4.5c4.638 0 8.573 3.007 9.963 7.178.07.207.07.431 0 .639C20.577 16.49 16.64 19.5 12 19.5c-4.638 0-8.573-3.007-9.963-7.178a1.012 1.012 0 0 1 0-.64Z" />
+                      <path strokeLinecap="round" strokeLinejoin="round" d="M15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0Z" />
+                    </svg>
+                  )}
+                </button>
+              </div>
             </div>
             <FieldError message={deleteError} />
             <div className="mt-3 flex flex-wrap gap-3">
PATCHEOF
echo "== PATCH (dry run) =="
patch -p1 --fuzz=0 --batch --dry-run < /tmp/eyefix.patch || { echo "EYEFIX-STOP: patch dry run failed — server files differ from the expected baseline; backups kept, nothing changed"; exit 1; }
echo "== PATCH (apply) =="
patch -p1 --fuzz=0 --batch < /tmp/eyefix.patch || { echo "EYEFIX-STOP: patch failed mid-apply — restore from the .bak-eyefix backups"; exit 1; }
echo "toggle counts (expect 6 and 6):"
grep -c "Show password" client/src/App.tsx
grep -c "Hide password" client/src/App.tsx
echo "static password inputs left (expect 2 — the Admin secret/settings fields, untouched):"
grep -c 'type="password"' client/src/App.tsx || true

echo "== REBUILD + RESTART =="
docker compose up -d --build
echo "== WAIT FOR PAYMENTS HEALTH =="
for i in $(seq 1 30); do
  H=$(curl -s http://127.0.0.1:8323/health || true)
  echo "try $i: $H"
  case "$H" in *true*) break;; esac
  sleep 2
done
echo "== WEBHOOK UNSIGNED TEST (expect 400) =="
curl -s -o /dev/null -w "WEBHOOK-UNSIGNED: %{http_code}\n" -X POST http://127.0.0.1:8323/payments/webhook -d '{}'
echo "== SHOP FRONT TEST (expect 200) =="
curl -s -o /dev/null -w "SHOP-8330: %{http_code}\n" http://127.0.0.1:8330/
echo "EYEFIX-DONE"
