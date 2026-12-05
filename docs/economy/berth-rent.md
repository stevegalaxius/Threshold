# Berth rent

Backlog: B-034. The rent mechanic itself is built (`src/berth_rent.lua`); this
doc covers making it faction-aware, which is not built yet.

## What berth rent is

Every ship you leave parked at a station pays for the space it takes, by the
hour, on the universe clock. The ship you are flying pays nothing. A parked
hull carries its tenancy in `rec.lease`: the landlord (the station key), the
rate, what it is paid up to, and what it owes. When you cannot pay, the bill
runs up; a ship in arrears cannot leave until it is paid (`src/berths.lua`,
`src/world.lua`). Once the debt reaches the grace period the station impounds
the ship and puts it on its dealer lot, and whatever the sale clears beyond the
debt is paid back to you (`berth_rent.lua` `impound`). NPC tenants pay out of
their owner's wallet and forfeit the same way.

The money is not lost to the system: `Rent.tick` banks rent with
`accounts.receive`, and `src/accounts.lua` taxes faction-run stations (customs
houses, logistics hubs, military yards) up to their faction. So rent paid at a
Jovian berth already reaches `faction:jove`. No payment-routing change is
needed for Jove to collect it.

## The flat baseline (current, built)

Rent is deliberately uniform today. That is the anti-free-lunch design: a
player cannot park a fleet of hulls for nothing. The numbers are hardcoded at
the top of `src/berth_rent.lua`, not in `src/tuning.lua`:

- `Rent.perCellInside, Rent.perCellOutside, Rent.minimum = 4, 2, 10`
- `Rent.graceHours = 48`

`Rent.rate(hullId, inside)` takes no station argument, so the rate cannot
currently vary by berth. `Rent.graceHours` is read in three places: the
debt-accrual cap, the impound trigger, and the NPC tenant path. Impound is
gated on the station having a dealer (`dealers.def`); a station with no dealer
just scraps the ship. The only direct `Rent.rate` caller outside the lease is
the display in `src/ui/hangar.lua`.

## The change: a faction dial for Jove

Jove is written as the credit-and-repossession power (the Callisto Registry and
Bonded: rent as debt, arrears as default, impound as repossession). The other
powers treat rent as a fee; Jove treats arrears as a crime. This adds two dials
so Jove can charge more and impound sooner, without disturbing the flat
baseline everywhere else.

### 1. Move the constants into tuning

`CLAUDE.md` keeps tuning numbers in `src/tuning.lua` or data files. Move the
four hardcoded values there and read them from `T` in `berth_rent.lua`:
`rentPerCellInside = 4`, `rentPerCellOutside = 2`, `rentMinimum = 10`,
`rentGraceHours = 48`. Behaviour is unchanged; this is a convention fix.

### 2. Per-faction rate and grace

Add to `src/tuning.lua` (starting points, tune by observation):

- `rentFactionMult = { jove = 1.5 }` — multiplier on the hourly rate; default 1.
- `rentFactionGrace = { jove = 12 }` — hours of grace before impound; default
  `rentGraceHours`.

Resolve a berth's faction with the existing lookup `Rep.ofNode(L.canonical(key))`
(`src/reputation.lua`); `berth_rent.lua` already requires `src.locations`, so add
`require("src.reputation")`.

### 3. Apply it in `Rent.rate` and `Rent.lease`

Give `Rent.rate` an optional station-key argument and scale by the berth's
faction multiplier when one is set. `Rent.lease` passes its `key`. Update the
display caller in `src/ui/hangar.lua` to pass the station key in scope so the
shown rate matches the billed rate (it already prefers `lease.rate` when a lease
exists; the no-lease branch needs the key).

Note the two dials compound: the debt cap and impound trigger are
`rate * grace`, so a Jovian berth both bills faster and holds the fuse shorter.

### 4. Per-faction grace

Replace the three `Rent.graceHours` reads with a `Rent.grace(u, key)` helper
returning the faction's grace or the default. The NPC tenant path has the key
too, so it uses the same helper.

## Out of scope

- No loan or debt system. Rent already is debt; this only adds dials.
- No payment-routing change (Jove already collects via `accounts.lua`).
- No change to the "can't leave until it's paid" rule.

## Optional follow-ups (not this brief)

- Impound policy: Jove could impound and route to the Registry even at stations
  with no dealer, where other powers let the ship go.
- The Ledger (`data/outlets.lua`) printing impoundments and credit downgrades as
  a story kind.
- A Jovian notable (customs commissioner or underwriter) to complete the cast.

## Testing

`love . --test` (fixed seed). This is a credit-sink tuning change; per repo
convention run the economy check before and after. Verify a Jovian berth bills
the multiplied rate and impounds after the shorter grace, and that a non-Jovian
berth behaves exactly as before.
