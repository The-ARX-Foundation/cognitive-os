# Cognitive OS

Opinionated provisioning for donated hardware. Anti-distraction, resource-routed, focus-first.

**Nielson Zoltan (NZ) initiative** — collect old tech, flash it with something that helps people instead of harvesting their attention, donate it.

## What this is

A set of provisioning scripts that turn wiped phones and laptops into intentional machines:

- **App whitelist** — only what helps. No doomscroll vectors.
- **Resource routing** — pre-loaded bookmarks and shortcuts to jobs, services, budgeting, education.
- **Focus guardrails** — digital wellbeing config baked in, not opt-in.
- **Offline-capable** — works without reliable internet. Local-first where possible.

## Targets

| Device | Base OS | Script |
|--------|---------|--------|
| Galaxy S10e (batch) | LineageOS / Stock Android | `scripts/provision-phone.sh` |
| ThinkPad / donated laptop | Debian / Linux Mint | `scripts/provision-laptop.sh` |

## Usage

### Phones (S10e)

```bash
# Plug in phone, enable USB debugging
# Back up first! Script does NOT back up.
./scripts/provision-phone.sh [--stock | --lineage] [--locale nz]
```

### Laptops

```bash
# Run on a fresh Debian/Mint install
sudo ./scripts/provision-laptop.sh [--locale nz]
```

## Config

All configuration lives in `config/`:

- `apps-phone.json` — phone app whitelist (F-Droid package IDs)
- `apps-laptop.json` — laptop package list
- `resources.json` — region-specific resource links (jobs, services, education)
- `focus.json` — digital wellbeing / focus mode settings
- `branding.json` — wallpaper, welcome message, attribution

## Lineage

Descended from the "Cognitive OS" concept (ARX Virtual Monastery, March 2026) — intentional computing with app whitelists, canonical hours, digital asceticism. Adapted from personal ascetic tool → community donation tool.

Connected projects:
- Switchpoint Digital Reentry Initiative (St. George, UT — the community model)
- ARX Library OS (NixOS fleet management — the long-term technical base)
- Trap Phone Benchmark (offline AI efficiency — feeds the mesh/compute thread)
- Julian's cognitive load bearing structure (distributed specialist swarms — the mesh architecture)

## Future

- NixOS-based reproducible builds (ARX Library OS)
- LoRa/mesh firmware for old phones
- Distributed compute network from donated hardware
- Switchpoint partnership (St. George, UT)
- NZ channels for collecting donated tech
