# Cognitive OS — Remote Updates & Knox MDM Architecture

## Problem

Phones provisioned and handed out can't be recalled for every update. Need:
1. Push launcher APK updates without wiping user data
2. Update whitelist, resources, wallpaper remotely
3. Lock/wipe/locate stolen devices
4. Restrict app installs and settings changes
5. Monitor device health (battery, storage, connectivity)

## Constraints

- SM-G970U1 (US): Knox-locked bootloader, no custom ROM
- No root access
- Devices on consumer Wi-Fi (shelters, coffee shops, libraries)
- Recipients may not be tech-literate
- Budget: minimal (non-profit context)

---

## Layer 1: Remote APK Updates (Self-Hosted F-Droid Repo)

### Why F-Droid Repo
- Already installed on every device
- Devices poll for updates automatically
- `install -r` preserves SharedPreferences (user data intact)
- No Play Store dependency
- Zero-touch after initial setup

### Setup
1. **Host a custom F-Droid repo** on thearxfoundation.org (Cloudflare Worker serves static files)
   - `fdroid init` creates repo structure
   - Sign with a dedicated repo signing key
   - Add repo URL to F-Droid on each device during provisioning

2. **Publish flow:**
   ```
   # Build release APK
   ./gradlew assembleCognitiveOsRelease
   
   # Copy to repo
   cp app/build/outputs/apk/cognitiveOs/release/*.apk /path/to/repo/repo/
   
   # Update repo index
   fdroid update
   
   # Deploy (push to git → Cloudflare Worker auto-deploys)
   git add . && git commit -m "Update launcher" && git push
   ```

3. **On device:** F-Droid checks for updates periodically (configurable, default 24h). User gets a notification. Can be set to auto-install.

### Data Preservation
- `adb install -r` and F-Droid updates both preserve SharedPreferences
- `COGNITIVE_OS_SEEDED` flag prevents re-seeding on update
- `enforceAppWhitelist()` runs every launch, so whitelist changes take effect on next APK update
- Lock screen wallpaper only sets once (guarded by SEEDED flag) — to update it, bump a version counter

### Updating Non-APK Resources
- Resources.html, whitelist JSON, wallpaper are baked into the APK
- To update: rebuild APK → push to F-Droid repo → devices pull update
- For urgent resource changes without APK rebuild: push files to a known URL, add a background check in the launcher that fetches updates on Wi-Fi

---

## Layer 2: Knox Mobile Enrollment (KME) — Free Tier

### What It Does
- Automatically enrolls devices into an MDM when they're factory-reset or first set up
- Prevents users from removing the MDM profile
- Zero-touch provisioning for new devices

### Requirements
- Samsung account (business)
- Devices registered via IMEI/serial in Knox portal
- An MDM server to receive the enrollment

### Limitations for U1 Variant
- KME works on ANY Samsung device, even carrier-locked U1
- It's about software management, not bootloader access
- Free to enroll devices, but needs an MDM server (see Layer 3)

### Cost
- **Knox Mobile Enrollment: FREE**
- Registration: upload device IMEIs to portal.samsungknox.com

---

## Layer 3: MDM Server Options

### Option A: Self-Hosted (Headwind MDM) — $0
- Open-source Android MDM server
- Self-host on Pensieve or a VPS
- Features: app management, remote config, device info, remote wipe
- Knox integration via Knox SDK
- **Pros:** Free, full control, no vendor lock-in
- **Cons:** Maintenance burden, need to keep server running

### Option B: Samsung Knox Configure — $12/device/year
- Samsung's own cloud MDM
- Deep integration with Knox hardware features
- Kiosk mode, app whitelisting, remote lock/wipe
- **Pros:** Best Samsung integration, no server to maintain
- **Cons:** Per-device cost, vendor lock-in

### Option C: Samsung Knox Manage — $36/device/3yr
- Full EMM (Enterprise Mobility Management)
- Real-time location tracking, geofencing
- App distribution, remote support
- **Pros:** Enterprise-grade, location tracking built-in
- **Cons:** Higher cost, may be overkill initially

### Recommendation
**Start with Headwind MDM (self-hosted, free) + Knox Mobile Enrollment (free).**
Upgrade to Knox Configure if the fleet grows past ~20 devices or if kiosk mode becomes critical.

---

## Layer 4: Device Lockdown (Progressive)

### Level 1: Current (Done)
- Cognitive OS launcher as default home
- HOME_LOCKED prevents home app reassignment
- App drawer filtered to whitelist only
- Lock screen wallpaper with return-to info
- PIN set

### Level 2: Next (No MDM Needed)
- **Settings lock:** Enable `settingsLocked` in launcher (requires biometric to access settings)
- **Disable Samsung launcher:** `pm disable-user --user 0 com.sec.android.app.launcher`
- **Disable Play Store:** Already done (`pm disable-user`)
- **Disable developer options:** `settings put global development_settings_enabled 0`
- **Hide app from recents:** Set launcher's `excludeFromRecents` flag

### Level 3: MDM-Powered
- **Kiosk mode:** Lock device to specific apps only (no app drawer at all)
- **App install restriction:** Block sideloading, restrict to F-Droid repo only
- **Settings restriction:** Block access to Developer Options, Accounts, etc.
- **Remote wipe:** If device reported stolen
- **Remote lock:** Temporarily disable device
- **Location tracking:** Periodic GPS pings to MDM server
- **Geofencing:** Alert if device leaves defined area (flight risk monitoring)

---

## Layer 5: Tailscale for Remote ADB (Emergency Access)

### Use Case
Emergency remote access when MDM isn't set up or for debugging.

### Setup
1. Install Tailscale on each device during provisioning
2. Device joins the `hopefullyabysmal` tailnet
3. Enable ADB over TCP: `setprop service.adb.tcp.port 5555`
4. From Pensieve: `adb connect <device-tailscale-ip>:5555`

### Security Considerations
- Tailscale provides encrypted P2P connection
- ADB access is powerful — treat like root
- Only enable ADB over TCP temporarily, disable after use
- Use Tailscale ACLs to restrict which devices can connect

---

## Implementation Priority

| Phase | What | Effort | Depends On |
|-------|------|--------|------------|
| 1 | Level 2 lockdown (settings lock, disable Samsung launcher) | 1 hour | Phone plugged in |
| 2 | Self-hosted F-Droid repo for OTA updates | 2-3 hours | Cloudflare Worker or VPS |
| 3 | Headwind MDM server setup | 3-4 hours | Docker on Pensieve or VPS |
| 4 | Knox Mobile Enrollment registration | 1 hour | Samsung business account |
| 5 | Tailscale on devices | 30 min/device | Tailscale APK in assets |
| 6 | Level 3 MDM-powered lockdown | 2-3 hours | Headwind MDM running |
| 7 | Location tracking + geofencing | 2-3 hours | Knox Manage or Headwind |

---

## Remote Update Flow (Target State)

```
Developer pushes code
       ↓
GitHub Actions builds APK
       ↓
APK uploaded to self-hosted F-Droid repo
       ↓
Cloudflare Worker serves repo
       ↓
F-Droid on device polls and finds update
       ↓
Auto-install (or notify user)
       ↓
Launcher starts → enforceAppWhitelist() runs
       ↓
New whitelist/resources/wallpaper in effect
```

No device recall. No ADB needed. User data preserved.
