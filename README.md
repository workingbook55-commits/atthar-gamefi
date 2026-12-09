# NatThar GameFi Mini App

Telegram Mini App foundation: mobile-first frontend, Express API, Supabase PostgreSQL, server-side Telegram WebApp initData verification, virtual GCOIN ledger, referrals, tasks and game session schema.

## Setup
1. Run `supabase/migrations/001_init.sql` in the Supabase SQL Editor.
2. Configure `TELEGRAM_BOT_TOKEN`, `SUPABASE_URL`, and `SUPABASE_SERVICE_ROLE_KEY` in Vercel Environment Variables. Never commit real secrets.
3. Deploy this branch to Vercel and set the Telegram bot Web App URL.
4. Test API health, Telegram authentication, profiles, wallet and leaderboard before enabling rewards.

GCOIN is virtual in-app currency only. No cash deposit, withdrawal, paid staking or real-money gambling is enabled. Rewards must be validated server-side. Keep the Supabase service-role key server-only.
## Referral setup
5. Set `TELEGRAM_BOT_USERNAME` (without @) to your actual bot username. Invite links use Telegram's `?start=<telegram_id>` deep link.
6. Apply `supabase/migrations/002_referrals.sql` after the initial migration. A referral is registered from the authenticated Telegram start parameter. It qualifies only when the invited player claims the Welcome task; the inviter receives 25 virtual GCOIN once.
7. Wallet history is read from the server-side ledger. Never expose the service-role key to the browser.
