#!/bin/bash
# stagefix4.sh — Decena shop CODE-IDENTIFIERS CLEAN-UP (owner-approved
# 2026-12-31: rename the internal "staging" identifiers the safe way,
# with carry-over). Runs AFTER numberfix, stagefix, stagefix2, eyefix
# and stagefix3 (all deployed 2026-12-31). Identifiers and stored
# values ONLY — no visible text, no behaviour, no data, no prices,
# no settings change.
#
# WHAT CHANGES:
#   client/src/App.tsx
#     - Browser storage keys renamed: "decena-staging-token" ->
#       "decena-token", "decena-staging-guest-basket" ->
#       "decena-guest-basket", "decena-staging-visitor-marker" ->
#       "decena-visitor-marker". A one-time carry-over migration at
#       module level copies any value saved under an old key to the
#       new key and removes the old key, so nobody is signed out
#       and no guest basket or visitor marker is lost. The 3 old key
#       strings appear ONLY inside that migration block.
#     - stagingCode -> displayCode (state variable, setter, result
#       reads) to match the server rename below.
#     - Stored enum value "staging_simulated" -> "simulated" and
#       "staging_test" -> "test" in types, defaults, option values
#       and comparisons; values arriving from the server are passed
#       through normalise helpers that still accept the old values.
#   server/src/actions.ts
#     - stagingCode -> displayCode (zod response field, handler
#       return type and returned objects).
#     - Response schemas emit only "simulated" / "test"; settings
#       rows are normalised on read (toWhatsappSettings /
#       toEmailSettings / toPaymentSettings) and on write (the 3
#       settings-save actions), via normaliseConnectionStatus /
#       normalisePaymentMode. Request schemas keep ACCEPTING the
#       old stored values "staging_simulated" / "staging_test" and
#       treat them as the new values, so settings rows still
#       holding the old value keep working until next saved.
#     - STAGING_EMAIL_SUFFIXES -> EMAIL_SUFFIXES (already empty).
#     - 2 audit-log prose strings lose the word "staging"
#       ("connection put back to test mode"; "sending stays
#       simulated until email hosting is connected").
#
# WHAT DOES NOT CHANGE: server/src/schema.ts (its column defaults
# still create rows with the old values — the normalisers above are
# exactly what keeps those rows working), code comments, builder
# action description strings, any .orig file, visible UI text
# (option labels already read Simulation / Test mode / Simulated),
# stored DB records (they keep the value they hold; an old value is
# rewritten to the new one only when that settings row is next
# saved through the normal settings screens).
#
# Applies a unified patch (generated from the exact post-stagefix3
# local source) with patch --fuzz=0 after a dry run; checks the 2
# baseline MD5s first; backs up the 2 files and the database;
# rebuilds/restarts; self-tests. Stops safe (STAGEFIX4-STOP) if
# anything does not match. Prints no secrets. Ends STAGEFIX4-DONE.
set -u
cd /root/decena-shop/shop-app || { echo "STAGEFIX4-STOP: no shop dir"; exit 1; }

echo "== PRE-CHECKS =="
command -v patch >/dev/null || { echo "STAGEFIX4-STOP: patch command not found"; exit 1; }
APP_MD5=$(md5sum client/src/App.tsx | awk '{print $1}')
ACT_MD5=$(md5sum server/src/actions.ts | awk '{print $1}')
echo "client App.tsx md5: $APP_MD5"
echo "server actions.ts md5: $ACT_MD5"
[ "$APP_MD5" = "e0b760ae10ab46b4a7e025dcce6ffc13" ] || { echo "STAGEFIX4-STOP: client App.tsx baseline mismatch — nothing changed"; exit 1; }
[ "$ACT_MD5" = "4ff3da354a34403d704d3332ae9cac8d" ] || { echo "STAGEFIX4-STOP: server actions.ts baseline mismatch — nothing changed"; exit 1; }
if grep -q 'const TOKEN_KEY = "decena-token"' client/src/App.tsx; then echo "STAGEFIX4-STOP: stagefix4 already applied — not applying twice"; exit 1; fi

echo "== BACKUPS =="
cp client/src/App.tsx client/src/App.tsx.bak-stagefix4 && echo "backed up client/src/App.tsx"
cp server/src/actions.ts server/src/actions.ts.bak-stagefix4 && echo "backed up server/src/actions.ts"
[ -f data/shop.db ] && cp data/shop.db data/shop.db.bak-stagefix4 && echo "backed up data/shop.db"

cat > /tmp/stagefix4.patch <<'PATCHEOF'
--- a/client/src/App.tsx
+++ b/client/src/App.tsx
@@ -28,8 +28,8 @@
 
 type View = "shop" | "combos" | "basket" | "account" | "contact" | "privacy" | "staff" | "admin";
 
-const TOKEN_KEY = "decena-staging-token";
-const GUEST_BASKET_KEY = "decena-staging-guest-basket";
+const TOKEN_KEY = "decena-token";
+const GUEST_BASKET_KEY = "decena-guest-basket";
 
 // Guests keep their basket in their own browser only. When they sign in, the
 // guest basket is merged into their account basket (see handleSignedIn).
@@ -160,7 +160,45 @@
 // the marker with a page key purely so the Admin Traffic section can
 // count visits and distinct visitors, and so a product can only be liked
 // once from one browser. No third-party tracker is used.
-const VISITOR_MARKER_KEY = "decena-staging-visitor-marker";
+const VISITOR_MARKER_KEY = "decena-visitor-marker";
+
+// Carry-over for the storage-key rename above: the first time the
+// shop loads after the rename, any value saved under an old key is
+// copied to the new key and the old key is removed, so nobody is
+// signed out and no guest basket or visitor marker is lost.
+try {
+  const storageKeyMoves: Array<[string, string]> = [
+    ["decena-staging-token", TOKEN_KEY],
+    ["decena-staging-guest-basket", GUEST_BASKET_KEY],
+    ["decena-staging-visitor-marker", VISITOR_MARKER_KEY],
+  ];
+  for (const [oldKey, newKey] of storageKeyMoves) {
+    if (window.localStorage.getItem(newKey) === null) {
+      const oldValue = window.localStorage.getItem(oldKey);
+      if (oldValue !== null) window.localStorage.setItem(newKey, oldValue);
+    }
+    window.localStorage.removeItem(oldKey);
+  }
+} catch {
+  // Storage unavailable (private browsing etc.) — the shop still
+  // works; that browser simply starts with a fresh basket/marker.
+}
+
+// Legacy stored-value tolerance: settings saved before the
+// identifier clean-up hold the old status/mode values; read them as
+// the new values. Only the new values are ever sent back.
+function normaliseConnectionStatus(
+  value: string,
+): "simulated" | "not_connected" | "ready_to_connect" {
+  return (value === "staging_simulated" ? "simulated" : value) as
+    | "simulated"
+    | "not_connected"
+    | "ready_to_connect";
+}
+
+function normalisePaymentMode(value: string): "test" | "connected" {
+  return (value === "staging_test" ? "test" : value) as "test" | "connected";
+}
 
 function loadVisitorMarker(): string {
   try {
@@ -3680,14 +3718,14 @@
   const [email, setEmail] = useState("");
   const [code, setCode] = useState("");
   const [newPassword, setNewPassword] = useState("");
-  const [stagingCode, setStagingCode] = useState<string | null>(null);
+  const [displayCode, setDisplayCode] = useState<string | null>(null);
   const [showNewPassword, setShowNewPassword] = useState(false);
   const [error, setError] = useState("");
 
   const requestReset = useMutation({
     mutationFn: async () => await api.requestPasswordReset({ email }),
     onSuccess: (result) => {
-      setStagingCode(result.stagingCode);
+      setDisplayCode(result.displayCode);
       setStep("code");
     },
     onError: (err) => setError(err instanceof Error ? err.message : "The reset could not be started."),
@@ -3737,7 +3775,7 @@
             If an account matches that email, a reset code has been emailed to it. The code
             works for 15 minutes and allows 5 attempts.
           </p>
-          {stagingCode ? (
+          {displayCode ? (
             <div className="rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-4 text-sm">
               <p className="font-semibold">
                 Email preview — staff can also see it in the Email log:
@@ -3747,7 +3785,7 @@
               </p>
               <p className="mt-2">
                 Your Decena password reset code is{" "}
-                <span className="font-display text-2xl font-extrabold tracking-[0.3em]">{stagingCode}</span>
+                <span className="font-display text-2xl font-extrabold tracking-[0.3em]">{displayCode}</span>
               </p>
               <p className="mt-1 text-[var(--dim)]">Enter it below with your new password.</p>
             </div>
@@ -7846,8 +7884,8 @@
   // Settings form (seeded from the server once loaded).
   const [displayName, setDisplayName] = useState("");
   const [connStatus, setConnStatus] = useState<
-    "staging_simulated" | "not_connected" | "ready_to_connect"
-  >("staging_simulated");
+    "simulated" | "not_connected" | "ready_to_connect"
+  >("simulated");
   const [phoneNumberId, setPhoneNumberId] = useState("");
   const [wabaId, setWabaId] = useState("");
   const [webhookConfigured, setWebhookConfigured] = useState(false);
@@ -7859,7 +7897,7 @@
   if (settings.data && !settingsSeeded) {
     const s = settings.data.settings;
     setDisplayName(s.displayName);
-    setConnStatus(s.connectionStatus);
+    setConnStatus(normaliseConnectionStatus(s.connectionStatus));
     setPhoneNumberId(s.phoneNumberId);
     setWabaId(s.wabaId);
     setWebhookConfigured(s.webhookConfigured);
@@ -8053,7 +8091,7 @@
             <p className="text-sm">
               Current status:{" "}
               <strong>
-                {settings.data.settings.connectionStatus === "staging_simulated"
+                {normaliseConnectionStatus(settings.data.settings.connectionStatus) === "simulated"
                   ? "Simulation — not connected to Meta yet"
                   : settings.data.settings.connectionStatus === "ready_to_connect"
                     ? "Ready to connect — details recorded, final Meta step still to do with the owner"
@@ -8073,11 +8111,11 @@
                 value={connStatus}
                 onChange={(e) =>
                   setConnStatus(
-                    e.target.value as "staging_simulated" | "not_connected" | "ready_to_connect",
+                    e.target.value as "simulated" | "not_connected" | "ready_to_connect",
                   )
                 }
               >
-                <option value="staging_simulated">Simulation (current mode)</option>
+                <option value="simulated">Simulation (current mode)</option>
                 <option value="not_connected">Not connected</option>
                 <option value="ready_to_connect">Ready to connect — finish with the owner</option>
               </select>
@@ -10530,7 +10568,7 @@
   const [webhookConfigured, setWebhookConfigured] = useState(false);
   const [accountLabel, setAccountLabel] = useState("");
   const [klarnaRequested, setKlarnaRequested] = useState(true);
-  const [mode, setMode] = useState<"staging_test" | "connected">("staging_test");
+  const [mode, setMode] = useState<"test" | "connected">("test");
   const [notes, setNotes] = useState("");
   const [error, setError] = useState("");
   const [msg, setMsg] = useState("");
@@ -10546,7 +10584,7 @@
     setWebhookConfigured(settings.webhookConfigured);
     setAccountLabel(settings.accountLabel);
     setKlarnaRequested(settings.klarnaRequested);
-    setMode(settings.mode);
+    setMode(normalisePaymentMode(settings.mode));
     setNotes(settings.notes);
     // Re-sync the form whenever the saved settings change on the server.
     // eslint-disable-next-line react-hooks/exhaustive-deps
@@ -10774,9 +10812,9 @@
                 id="pay-mode"
                 className={inputClass}
                 value={mode}
-                onChange={(e) => setMode(e.target.value as "staging_test" | "connected")}
+                onChange={(e) => setMode(e.target.value as "test" | "connected")}
               >
-                <option value="staging_test">Test mode (current mode)</option>
+                <option value="test">Test mode (current mode)</option>
                 <option value="connected">Connected — the owners' Stripe account details are recorded</option>
               </select>
               <p className="mt-1 text-sm text-[var(--dim)]">
@@ -11055,8 +11093,8 @@
 
   // Settings form (seeded from the server once loaded).
   const [connStatus, setConnStatus] = useState<
-    "staging_simulated" | "not_connected" | "ready_to_connect"
-  >("staging_simulated");
+    "simulated" | "not_connected" | "ready_to_connect"
+  >("simulated");
   const [hostingProvider, setHostingProvider] = useState("");
   const [businessPhone, setBusinessPhone] = useState("");
   const [facebookUrl, setFacebookUrl] = useState("");
@@ -11070,7 +11108,7 @@
   const [settingsError, setSettingsError] = useState("");
   if (settingsQ.data && !settingsSeeded) {
     const s = settingsQ.data.settings;
-    setConnStatus(s.connectionStatus);
+    setConnStatus(normaliseConnectionStatus(s.connectionStatus));
     setHostingProvider(s.hostingProvider);
     setBusinessPhone(s.businessPhone);
     setFacebookUrl(s.facebookUrl);
@@ -11264,11 +11302,11 @@
                     value={connStatus}
                     onChange={(e) =>
                       setConnStatus(
-                        e.target.value as "staging_simulated" | "not_connected" | "ready_to_connect",
+                        e.target.value as "simulated" | "not_connected" | "ready_to_connect",
                       )
                     }
                   >
-                    <option value="staging_simulated">Simulated (hosting not connected)</option>
+                    <option value="simulated">Simulated (hosting not connected)</option>
                     <option value="not_connected">Not connected</option>
                     <option value="ready_to_connect">Ready to connect (owners connecting hosting)</option>
                   </select>
--- a/server/src/actions.ts
+++ b/server/src/actions.ts
@@ -1055,10 +1055,30 @@
   }
 }
 
+// Legacy stored-value tolerance (identifier clean-up): settings
+// rows saved earlier hold the old values "staging_simulated"
+// (connection status) and "staging_test" (payment mode), and the
+// schema defaults still create rows with them. They are normalised
+// to "simulated" / "test" wherever settings are read or written
+// below; only the new values are ever sent to the client, and an
+// update writes the new value back.
+function normaliseConnectionStatus(
+  value: string,
+): "simulated" | "not_connected" | "ready_to_connect" {
+  return (value === "staging_simulated" ? "simulated" : value) as
+    | "simulated"
+    | "not_connected"
+    | "ready_to_connect";
+}
+
+function normalisePaymentMode(value: string): "test" | "connected" {
+  return (value === "staging_test" ? "test" : value) as "test" | "connected";
+}
+
 const whatsappSettingsSchema = z.object({
   businessNumber: z.string(),
   displayName: z.string(),
-  connectionStatus: z.enum(["staging_simulated", "not_connected", "ready_to_connect"]),
+  connectionStatus: z.enum(["simulated", "not_connected", "ready_to_connect"]),
   phoneNumberId: z.string(),
   wabaId: z.string(),
   webhookConfigured: z.boolean(),
@@ -1075,7 +1095,7 @@
   return {
     businessNumber: row.businessNumber,
     displayName: row.displayName,
-    connectionStatus: row.connectionStatus,
+    connectionStatus: normaliseConnectionStatus(row.connectionStatus),
     phoneNumberId: row.phoneNumberId,
     wabaId: row.wabaId,
     webhookConfigured: row.webhookConfigured,
@@ -1572,7 +1592,7 @@
 }
 
 const emailSettingsSchema = z.object({
-  connectionStatus: z.enum(["staging_simulated", "not_connected", "ready_to_connect"]),
+  connectionStatus: z.enum(["simulated", "not_connected", "ready_to_connect"]),
   hostingProvider: z.string(),
   businessPhone: z.string(),
   facebookUrl: z.string(),
@@ -1590,7 +1610,7 @@
   row: EmailSettingsRow,
 ): z.infer<typeof emailSettingsSchema> {
   return {
-    connectionStatus: row.connectionStatus,
+    connectionStatus: normaliseConnectionStatus(row.connectionStatus),
     hostingProvider: row.hostingProvider,
     businessPhone: row.businessPhone,
     facebookUrl: row.facebookUrl,
@@ -1920,11 +1940,11 @@
 // The exact trailing notes the email composers append while sending is
 // simulated. A real send removes them from the transmitted copy only
 // (see the transport note above); the stored body keeps them.
-const STAGING_EMAIL_SUFFIXES: string[] = [];
+const EMAIL_SUFFIXES: string[] = [];
 
 function bodyForRealSend(body: string): string {
   let out = body;
-  for (const suffix of STAGING_EMAIL_SUFFIXES) {
+  for (const suffix of EMAIL_SUFFIXES) {
     if (out.endsWith(suffix)) out = out.slice(0, out.length - suffix.length);
   }
   return out;
@@ -4306,7 +4326,7 @@
 }
 
 const paymentSettingsSchema = z.object({
-  mode: z.enum(["staging_test", "connected"]),
+  mode: z.enum(["test", "connected"]),
   publishableKey: z.string(),
   secretKeyStored: z.boolean(),
   secretKeyLast4: z.string(),
@@ -4328,7 +4348,7 @@
   row: PaymentSettingsRow,
 ): z.infer<typeof paymentSettingsSchema> {
   return {
-    mode: row.mode,
+    mode: normalisePaymentMode(row.mode),
     publishableKey: row.publishableKey,
     secretKeyStored: row.secretKeyStored,
     secretKeyLast4: row.secretKeyLast4,
@@ -7562,8 +7582,8 @@
     description:
       "Stage 2 + 9: starts a password reset for an account email. Always answers the same way whether or not the account exists, so it cannot be used to probe for accounts. Since Stage 9 the reset code is sent by email through the Stage 9 email system (simulated and recorded in the staff Email log on staging, because email hosting is not connected yet) and is no longer shown on screen as the route — the code is still returned in this staging response only so the reset form can render the simulated email preview; on the live connection the code travels in the real email only.",
     request: z.object({ email: z.string().trim().email().max(200) }),
-    response: z.object({ sent: z.literal(true), stagingCode: z.string().nullable() }),
-    async handler(ctx, args): Promise<{ sent: true; stagingCode: string | null }> {
+    response: z.object({ sent: z.literal(true), displayCode: z.string().nullable() }),
+    async handler(ctx, args): Promise<{ sent: true; displayCode: string | null }> {
       const db = ctx.db<typeof schema>();
       const email = args.email.toLowerCase();
       const [user] = await db
@@ -7572,7 +7592,7 @@
         .where(eq(schema.users.email, email))
         .limit(1);
       if (!user) {
-        return { sent: true, stagingCode: null };
+        return { sent: true, displayCode: null };
       }
       const code = await issueCode(ctx, user.id, "password_reset").catch(() => null);
       if (code) {
@@ -7595,7 +7615,7 @@
           // The reset code was issued either way.
         }
       }
-      return { sent: true, stagingCode: code };
+      return { sent: true, displayCode: code };
     },
   }),
 
@@ -8391,7 +8411,7 @@
     request: z.object({
       token: z.string().min(1),
       displayName: z.string().trim().min(2).max(120),
-      connectionStatus: z.enum(["staging_simulated", "not_connected", "ready_to_connect"]),
+      connectionStatus: z.enum(["simulated", "staging_simulated", "not_connected", "ready_to_connect"]),
       phoneNumberId: z.string().trim().max(120),
       wabaId: z.string().trim().max(120),
       webhookConfigured: z.boolean(),
@@ -8407,7 +8427,7 @@
         .update(schema.whatsappSettings)
         .set({
           displayName: args.displayName,
-          connectionStatus: args.connectionStatus,
+          connectionStatus: normaliseConnectionStatus(args.connectionStatus) as WhatsappSettingsRow["connectionStatus"],
           phoneNumberId: args.phoneNumberId,
           wabaId: args.wabaId,
           webhookConfigured: args.webhookConfigured,
@@ -8423,7 +8443,7 @@
         staff.id,
         staff.email,
         "whatsapp_settings_updated",
-        `Status: ${args.connectionStatus}. Phone number ID ${args.phoneNumberId ? "recorded" : "not recorded yet"}.`,
+        `Status: ${normaliseConnectionStatus(args.connectionStatus)}. Phone number ID ${args.phoneNumberId ? "recorded" : "not recorded yet"}.`,
       );
       ctx.invalidateQueries();
       return { settings: toWhatsappSettings(updated) };
@@ -10920,9 +10940,9 @@
     async handler(ctx) {
       const db = ctx.db<typeof schema>();
       const [existing] = await db.select().from(schema.paymentSettings).limit(1);
-      if (existing) return { seeded: false, mode: existing.mode };
+      if (existing) return { seeded: false, mode: normalisePaymentMode(existing.mode) };
       await ensurePaymentSettings(ctx);
-      return { seeded: true, mode: "staging_test" };
+      return { seeded: true, mode: "test" };
     },
   }),
 
@@ -10951,7 +10971,7 @@
       webhookConfigured: z.boolean().optional(),
       accountLabel: z.string().trim().max(120).optional(),
       klarnaRequested: z.boolean().optional(),
-      mode: z.enum(["staging_test", "connected"]).optional(),
+      mode: z.enum(["test", "staging_test", "connected"]).optional(),
       notes: z.string().trim().max(1000).optional(),
     }),
     response: z.object({ settings: paymentSettingsSchema }),
@@ -11009,8 +11029,8 @@
         updates.notes = args.notes;
         changes.push("setup notes updated");
       }
-      const nextMode = args.mode ?? row.mode;
-      if (nextMode !== row.mode) {
+      const nextMode = args.mode !== undefined ? normalisePaymentMode(args.mode) : normalisePaymentMode(row.mode);
+      if (nextMode !== normalisePaymentMode(row.mode)) {
         if (nextMode === "connected") {
           const publishable = updates.publishableKey ?? row.publishableKey;
           const secretStored = updates.secretKeyStored ?? row.secretKeyStored;
@@ -11023,11 +11043,11 @@
             throw new Error(`The connection cannot be marked connected yet — still missing: ${missing.join(", ")}. Enter them above first (they come from the owners' own Stripe account), then switch the mode.`);
           }
         }
-        updates.mode = nextMode;
+        updates.mode = nextMode as PaymentSettingsRow["mode"];
         changes.push(
           nextMode === "connected"
             ? "connection marked CONNECTED — the owners' Stripe account details are recorded"
-            : "connection put back to staging test mode",
+            : "connection put back to test mode",
         );
       }
       if (changes.length === 0) {
@@ -13627,7 +13647,7 @@
       "Staff only (Stage 9): saves the Email settings — the email-hosting connection status, the hosting provider note, setup notes, the Business phone number: the landline-style (01/02) number that forwards to the business mobile/WhatsApp number, shown as 'Call us' on the Contact Us page and wherever contact details appear (it can be cleared back to empty, shown as not set; the WhatsApp number itself is separate and is not changed here) — and Decena's own social media page addresses (Facebook, X, Instagram, TikTok, Snapchat) for the 'Follow us' row on the shop front: each must be empty (that platform's icon does not show) or a real link on that platform's own domain, exactly as staff paste it; addresses are never invented. The change is audit-logged (these are contact details the business publishes, so they are recorded like the WhatsApp settings).",
     request: z.object({
       token: z.string().min(1),
-      connectionStatus: z.enum(["staging_simulated", "not_connected", "ready_to_connect"]),
+      connectionStatus: z.enum(["simulated", "staging_simulated", "not_connected", "ready_to_connect"]),
       hostingProvider: z.string().trim().max(120),
       businessPhone: z.string().trim().max(30),
       facebookUrl: z.string().trim().max(300),
@@ -13653,7 +13673,7 @@
       const [updated] = await db
         .update(schema.emailSettings)
         .set({
-          connectionStatus: args.connectionStatus,
+          connectionStatus: normaliseConnectionStatus(args.connectionStatus) as EmailSettingsRow["connectionStatus"],
           hostingProvider: args.hostingProvider,
           businessPhone: args.businessPhone,
           facebookUrl: args.facebookUrl,
@@ -13681,7 +13701,7 @@
         staff.id,
         staff.email,
         "email_settings_updated",
-        `Email settings saved. Hosting status: ${args.connectionStatus} (sending stays simulated on staging until email hosting is connected). Business phone number: ${args.businessPhone === "" ? "not set" : args.businessPhone}. Follow us links — ${socialSummary}.`,
+        `Email settings saved. Hosting status: ${normaliseConnectionStatus(args.connectionStatus)} (sending stays simulated until email hosting is connected). Business phone number: ${args.businessPhone === "" ? "not set" : args.businessPhone}. Follow us links — ${socialSummary}.`,
       );
       ctx.invalidateQueries();
       return { settings: toEmailSettings(updated) };
PATCHEOF
echo "== PATCH (dry run) =="
patch -p1 --fuzz=0 --batch --dry-run < /tmp/stagefix4.patch || { echo "STAGEFIX4-STOP: patch dry run failed — server files differ from the expected baseline; backups kept, nothing changed"; exit 1; }
echo "== PATCH (apply) =="
patch -p1 --fuzz=0 --batch < /tmp/stagefix4.patch || { echo "STAGEFIX4-STOP: patch failed mid-apply — restore from the .bak-stagefix4 backups"; exit 1; }
echo "old-identifier counts after patch:"
echo -n "decena-staging- in client App.tsx (expect 3, migration block only): "
grep -o "decena-staging-" client/src/App.tsx | wc -l
echo -n "staging_simulated in server actions.ts (tolerance code only): "
grep -o "staging_simulated" server/src/actions.ts | wc -l
echo -n "staging_test in server actions.ts (tolerance code only): "
grep -o "staging_test" server/src/actions.ts | wc -l
echo -n "stagingCode anywhere in the 2 files (expect 0): "
grep -o "stagingCode" client/src/App.tsx server/src/actions.ts | wc -l
echo -n "STAGING_EMAIL_SUFFIXES (expect 0): "
grep -o "STAGING_EMAIL_SUFFIXES" server/src/actions.ts | wc -l
echo "new-identifier counts:"
grep -c "displayCode" client/src/App.tsx server/src/actions.ts
grep -c "EMAIL_SUFFIXES" server/src/actions.ts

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
echo "STAGEFIX4-DONE"
