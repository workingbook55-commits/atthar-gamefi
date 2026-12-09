# NatThar GameFi Mini App

Telegram Mini App foundation: mobile-first frontend, Express API, Supabase PostgreSQL, server-side Telegram WebApp initData verification, virtual GCOIN ledger, referrals, tasks and game session schema.

## Setup
1. Run `supabase/migrations/001_init.sql` in the Supabase SQL Editor.
2. Configure `TELEGRAM_BOT_TOKEN`, `SUPABASE_URL`, and `SUPABASE_SERVICE_ROLE_KEY` in Vercel Environment Variables. Never commit real secrets.
3. Deploy this branch to Vercel and set the Telegram bot Web App URL.
4. Test API health, Telegram authentication, profiles, wallet and leaderboard before enabling rewards.

GCOIN is virtual in-app currency only. No cash deposit, withdrawal, paid staking or real-money gambling is enabled. Rewards must be validated server-side. Keep the Supabase service-role key server-only.