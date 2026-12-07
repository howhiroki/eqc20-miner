# EQC-20 QNTM CLI miner — EC2 install

One command on the EC2 (Ubuntu):

```
git clone https://github.com/howhiroki/eqc20-miner.git && cd eqc20-miner && bash install.sh
```

What it does: installs Node 24 if needed, clones the official eqc20-cli,
runs its self-test, generates a FRESH dedicated hot mining wallet (or accepts
one pasted blind), writes the key root-only to `/etc/eqc20-miner.env`, and
installs a systemd service (`eqc20-miner`) running `mine --loop`.

## Before it mines for real

1. Send **0.005–0.01 ETH gas money only** to the mining address the installer
   prints. At ~1 gwei a mint costs ~0.000026 ETH (25,840 gas), so 0.005 ETH
   covers ~190 mints. Never send more than ~0.01 ETH.
2. `sudo systemctl start eqc20-miner` — watch with `sudo journalctl -u eqc20-miner -f`.
3. Stop any time: `sudo systemctl stop eqc20-miner`.

## How fast is it?

- Browser miner: 1 sub-try every 1.8s (~0.55/s).
- CLI on a small VM (verified): ~300 eval/s — roughly **500x the browser**.
- README example on a beefy machine: ~9,700 eval/s (~30s per 1,000-QNTM proof
  at genesis difficulty). At current difficulty (θ ≈ 49,500 ppm, ~69% minted)
  a proof takes longer; expect several minutes per lot on a small EC2.
- Threads default to CPU count minus 1.

## Limits that matter

- **1,000 QNTM per mint, but NO per-wallet total cap** — a wallet can mine
  repeatedly. The protocol caps it at **1 mint per block per address**
  (~1 per 12s), so search time, not the wallet, is the real limit.
- Proof is only valid ~32 blocks (~6 min) after its anchor block; the CLI
  re-checks drift before broadcasting.
- The miner pauses if gas goes above `EQC20_MAX_GWEI` (default 10).
- QNTM is an inscription credited by the project's indexer, not an ERC-20.
  No audit/team; value is unproven — the site itself says it could go to zero.

## Verified (Dec 7, no money spent)

- `selftest`: PASSED (Appendix C/D, canonical vectors).
- Offline benchmark: ~290 eval/s, 3 threads, on this VM.
- Live `--dry-run` vs mainnet: connected to public RPC, live anchor,
  θ=49,459 ppm, ~298 eval/s, no tx sent, no key used.
