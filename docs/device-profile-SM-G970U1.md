# Device Profile: Samsung Galaxy S10e (SM-G970U1)

## Hardware
| Spec | Value |
|------|-------|
| Model | SM-G970U1 (US factory unlocked) |
| Codename | beyond0q / beyond0qlteue |
| SoC | Qualcomm Snapdragon 855 (msmnile) |
| CPU | arm64-v8a |
| RAM | 5.3 GB (5,597,728 kB) |
| Storage | 128 GB internal (114 GB usable) |
| Screen | 1080x2280, 480 DPI |

## Software (stock, pre-wipe)
| Spec | Value |
|------|-------|
| Android | 12 (SDK 31) |
| OneUI | 4.1 (40100) |
| Build | SP1A.210812.016.G970U1UEU9IXE1 |
| Security Patch | 2023-03-01 |
| Bootloader | G970U1UEU9IXE1 |
| Baseband | G970U1UEU9IXE1 |
| Installed packages | 527 |

## Security State
| Property | Value | Note |
|----------|-------|------|
| OEM unlock | 0 (disabled) | Bootloader cannot be unlocked without toggling in Dev Options — may be permanently fused on this variant |
| Verified boot | green | Stock, unmodified |
| Knox warranty | 0 | Not tripped |
| Encryption | encrypted | FDE/FBE active |
| FRP | /dev/block/persistent | Factory Reset Protection active — **must remove Google account before wipe or FRP will lock the device** |

## ROM Options
| ROM | Feasible? | Notes |
|-----|-----------|-------|
| Stock Samsung (OneUI 4.1) | **Yes** | Current state. No bootloader unlock needed. Best for managed device model. |
| LineageOS | **No** | Requires unlocked bootloader. SM-G970U1 Snapdragon variant — OEM unlock disabled. Official LineageOS only supports Exynos (beyond0lte). |
| postmarketOS | **No** | Same bootloader constraint. Limited Samsung support in general. |
| GrapheneOS | **No** | Pixel-only. |

## Provisioning Method (stock Samsung)
Since we're locked to stock Samsung, the provisioning approach is:

1. **Factory reset** via recovery mode (Volume Up + Power on boot, or `adb reboot recovery`)
2. **Initial setup** — skip everything (Wi-Fi optional, skip Google account, skip Samsung account)
3. **Enable Developer Options** — Settings → About Phone → Software Information → tap Build Number 7 times
4. **Enable USB Debugging** — Developer Options → USB Debugging → allow Pensieve's RSA key
5. **Run provision script** — `./scripts/provision-phone.sh --locale us`

## Factory Reset Procedure
The `adb shell am broadcast -a android.intent.action.MASTER_CLEAR` method does NOT work without system-level permissions on OneUI 4.1. Use recovery mode instead:

### Recovery Mode Reset
```
adb reboot recovery
```
Then on the phone:
1. Volume Down to "Wipe data/factory reset"
2. Power to select
3. Volume Down to "Factory data reset"
4. Power to confirm
5. Wait for wipe (~30 seconds)
6. "Reboot system now" is auto-selected, press Power

### FRP Warning
If a Google account was signed in before reset, Factory Reset Protection will lock the device on first boot. **Remove all Google accounts before wiping** (Settings → Accounts → Google → Remove Account) or be prepared to sign into that Google account during setup.

## ADB Notes (Pensieve-specific)
- ADB binary: `/home/elryan/tools/platform-tools-r35.0.2-dl/platform-tools/adb`
- Pensieve's RSA key is already authorized on this device serial (R38M60G4QDK)
- After factory reset, you'll need to re-authorize the RSA key on the phone screen

## OneUI 4.1 ADB Settings Reference
Settings that work via `adb shell settings put`:
```bash
# Screen timeout (ms)
settings put system screen_off_timeout 60000

# Auto brightness
settings put system screen_brightness_mode 1

# Night display (AOSP keys — may not work on OneUI, use below instead)
settings put secure night_display_activated 1

# Samsung blue light filter (OneUI-specific) — VERIFY ON DEVICE
# Samsung may use: blue_light_filter / blue_light_filter_scheduled
settings put secure blue_light_filter 1
```

**INFERRED — NOT VERIFIED:** Samsung OneUI may ignore AOSP `night_display_*` keys. Check:
```bash
adb shell settings list secure | grep -i "night\|blue"
```

## Samsung Bloat (527 packages on this unit)
See full package list in `backups/SM-G970U1_R38M60G4QDK_20261212-230346/device-info.txt`.

Key categories for removal:
- Social/entertainment: Facebook, Netflix stubs
- Samsung extras: Bixby, Samsung Pay, AR Zone, Game Launcher
- Google extras: YouTube, Google Play Movies, Google News

## Batch Processing Notes
For volume provisioning of SM-G970U1 units:
- Same build (G970U1UEU9IXE1) means same package list, same ADB settings
- Different builds may have different bloat — always pull `pm list packages` before first provision of a new build
- Recovery wipe is the only reliable reset method on this variant
- Budget ~15 minutes per device (reset 2min + setup 5min + provision 5min + verify 3min)
