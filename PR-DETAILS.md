# Community Garden: Contracts and Development Notes

This pull request introduces four independent Clarity contracts that power the CommunityGarden-PlotManagement system.

## Summary

- garden-plot-registry: Plot creation, assignment, renewal, maintenance flags, and waitlist management.
- resource-sharing-system: Tool library with check-in/out, water schedules, compost bin access, and seed exchange listings.
- harvest-donation-tracker: Donation lifecycle (pending -> confirmed -> picked-up -> delivered), food bank registry and distribution events.
- gardening-community-rewards: Points, tiers, volunteer hours, rewards catalog, redemptions, and seasonal bonuses.

## Details

- No cross-contract calls; each module is self-contained.
- Uses stacks-block-height for timestamps and renewal windows.
- Input validation and basic authorization (owner-only or actor-based checks).
- Read-only getters for key entities and counters.
- Clarinet.toml updated with all contracts.

## Testing and Validation

- Compiles and passes `clarinet check` locally.
- Warnings about potentially unchecked data are expected for mutable inputs; guards are in place where necessary.

## Deployment

- Contracts are ready for deployment via Clarinet to Devnet/Testnet/Mainnet as needed.

## Notes

- Keep README on main as the canonical overview; development branch carries contract code.
