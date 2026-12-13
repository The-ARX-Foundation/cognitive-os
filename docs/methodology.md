# Cognitive OS — Provisioning Methodology

Standard operating procedure for batch device provisioning. Goal: 15 minutes per device at volume.

## Pre-requisites
- Pensieve with ADB: `/home/elryan/tools/platform-tools-r35.0.2-dl/platform-tools/adb`
- cognitive-os repo cloned/present at `Projects/cognitive-os/`
- F-Droid APK in `assets/F-Droid.apk`
- Any pre-downloaded APKs in `assets/apks/`

## Per-Device Flow

### Phase 0: Intake (~2 min)
1. Plug in device via USB
2. If first time: authorize ADB on phone screen
3. Pull device profile:
   ```bash
   ADB=/home/elryan/tools/platform-tools-r35.0.2-dl/platform-tools/adb
   $ADB shell getprop ro.product.model
   $ADB shell getprop ro.build.version.release
   $ADB shell getprop ro.build.display.id
   ```
4. Check if device profile doc exists in `docs/device-profile-*.md`
5. If new device model: pull full profile, create doc (see device-profile-SM-G970U1.md as template)

### Phase 1: Backup (~5–60 min depending on data)
```bash
./scripts/backup-phone.sh
```
- Pulls /sdcard/ to `backups/`
- Skip if device is already wiped or confirmed backed up elsewhere

### Phase 2: Factory Reset (~2 min)
**Cannot be done via ADB broadcast on Samsung OneUI.** Use recovery mode:
```bash
$ADB reboot recovery
```
On phone:
1. Volume Down → "Wipe data/factory reset" → Power
2. Volume Down → "Factory data reset" → Power
3. Wait for wipe
4. "Reboot system now" → Power

**FRP WARNING — CRITICAL INTAKE STEP:**
FRP (Factory Reset Protection) will LOCK the device after wipe if a Google account was signed in. This is the #1 blocker for donated devices.

Before wiping, ALWAYS do one of:
1. **Best:** Have the donor remove their Google account (Settings → Accounts → Google → Remove Account) BEFORE the wipe
2. **Fallback:** Get the donor's Google credentials to clear FRP during post-wipe setup
3. **Last resort:** Samsung OEM FRP unlock tool (needs original Samsung account, or service center)

Add to intake checklist: "Google account removed? [ ]"

### Phase 3: Initial Setup (~5 min, manual)
Walk through Samsung OOBE:
1. Language → English
2. Wi-Fi → connect (needed for F-Droid repos) or skip
3. Google account → **SKIP** (do not sign in)
4. Samsung account → **SKIP**
5. Biometrics → skip for now (recipient sets up later)
6. Finish setup
7. Enable Developer Options:
   - Settings → About Phone → Software Information
   - Tap "Build Number" 7 times
8. Enable USB Debugging:
   - Settings → Developer Options → USB Debugging → ON
9. Authorize Pensieve's ADB key on phone screen

### Phase 4: Provision (~5 min)
```bash
./scripts/provision-phone.sh --locale us
```
Script does:
- Removes bloatware (social media, Samsung extras, Google extras)
- Configures focus settings (screen timeout, night light, DND)
- Pushes resource bookmarks (HTML + text) to /sdcard/
- Pushes welcome note
- Triggers media scan

### Phase 5: Manual Finishing (~3 min)
1. Open F-Droid → update repos → install whitelist apps
2. Set wallpaper (if asset exists)
3. Open browser → verify Resources.html loads
4. Set browser homepage to Resources.html
5. Configure DND schedule in Settings → Sound → Do Not Disturb
6. Download offline maps for region (OsmAnd/Organic Maps)

### Phase 6: Verify
- [ ] Bloatware removed (no YouTube, Facebook, Bixby)
- [ ] Browser opens to Resources page
- [ ] Night light / blue light filter scheduled
- [ ] DND schedule active
- [ ] Welcome.txt on home screen / in files
- [ ] Focus timer app installed
- [ ] Maps app with offline data

## Batch Mode
For multiple identical devices (same model/build):
```bash
./scripts/batch-phones.sh --locale us
```
Plug-unplug-repeat flow. Script prompts between each device.

For simultaneous (USB hub):
```bash
./scripts/batch-phones.sh --locale us --all
```

## Device Model Matrix

| Model | Codename | Android | OneUI | Reset Method | Bootloader | Profile Doc |
|-------|----------|---------|-------|-------------|------------|-------------|
| SM-G970U1 (S10e) | beyond0q | 12 | 4.1 | Recovery | Locked | device-profile-SM-G970U1.md |

Add rows as new models come in. Each model gets its own profile doc with:
- Hardware specs
- ROM feasibility
- ADB settings that work/don't work on that OneUI version
- Known bloat packages
- Any quirks

## Timing Targets
| Phase | First device | Subsequent (same model) |
|-------|-------------|------------------------|
| Intake | 5 min | 1 min |
| Backup | 5–60 min | skip if wiped |
| Reset | 2 min | 2 min |
| Setup | 5 min | 5 min |
| Provision | 5 min | 3 min |
| Finishing | 3 min | 2 min |
| **Total** | **25–75 min** | **~13 min** |

## Future: Knox MDM
Once Knox enrollment is set up:
- Devices phone home to management server
- Can't be factory reset without admin password
- Remote wipe capability
- Push app/policy updates fleet-wide
- Prevents pawning/resale
