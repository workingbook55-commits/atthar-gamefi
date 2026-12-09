# NatThar GameFi Mini App

Telegram Mini App foundation with a mobile-first frontend, Express API, Supabase PostgreSQL, server-side Telegram WebApp `initData` verification, virtual GCOIN ledger, referrals, tasks, a server-validated Tap Challenge, and a restricted admin console.

## Required setup

1. Create a Supabase project.
2. In the Supabase SQL Editor, apply these migrations **in order**:
   - `supabase/migrations/001_init.sql`
   - `supabase/migrations/002_referrals.sql`
   - `supabase/migrations/003_tap_game.sql`
   - `supabase/migrations/004_admin_review.sql`
   - `supabase/migrations/005_energy_leaderboards.sql`
   - `supabase/migrations/006_daily_checkin.sql`
   - `supabase/migrations/007_more_games.sql`
3. Configure these Vercel Environment Variables:
   - `TELEGRAM_BOT_TOKEN`: bot token from BotFather (server-side secret only).
   - `TELEGRAM_BOT_USERNAME`: bot username without the @ symbol.
   - `SUPABASE_URL`: project URL.
   - `SUPABASE_SERVICE_ROLE_KEY`: service-role secret; never expose it to the browser.
   - `ADMIN_TELEGRAM_IDS`: comma-separated Telegram numeric user IDs allowed to use the admin console.
   - `APP_ORIGIN`: deployed app URL.
4. Deploy the `natthar-production` branch to Vercel and set the Telegram bot's Main Mini App URL to the deployed URL in BotFather. The referral link uses Telegram's `?startapp=<telegram_id>` parameter and requires the Main Mini App to be configured.
5. Open the Mini App from Telegram and test sign-in, welcome task, wallet, leaderboard, referral, Tap Challenge and admin permissions.

## Current game and reward rules

- GCOIN is virtual in-app currency only. No cash deposit, withdrawal, paid staking or real-money gambling is enabled.
- Welcome task: one-time 10 GCOIN reward.
- Referral: a new invited player is registered from Telegram's verified `start_param`. The referral qualifies when that player claims the Welcome task; the inviter then receives 25 GCOIN once.
- Daily check-in: one claim per UTC day; rewards rise from 5 to 17 GCOIN over a seven-day streak.
- Energy: starts at 100, regenerates by 1 every five minutes up to 100; Tap Challenge costs 5 energy.
- Lucky Spin: costs 10 energy; server-selected rewards are 0, 2, 5, 10 or 25 GCOIN.
- Mines: costs 8 energy; one of three server-selected tiles is safe and awards 12 GCOIN.
- Rocket: costs 12 energy; server-selected rewards are 0, 3, 8 or 20 GCOIN.
- Tap Challenge: one 10-second round; the server checks the challenge ownership, expiry, elapsed time, tap-count bounds and one-time use. Reward is capped at 10 GCOIN.
- Tasks created by an admin require manual approval before GCOIN is credited. The admin console supports task review, task activation and balance adjustments.

## Important deployment status

A GitHub branch commit does not automatically prove the production site or database is deployed. Apply the migrations, set the environment variables, configure the Telegram Main Mini App, deploy the branch, and run the tests above before inviting real users. Keep the Supabase service-role key and Telegram bot token server-only.
