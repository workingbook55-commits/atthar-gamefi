import express from "express";
import { createClient } from "@supabase/supabase-js";
import crypto from "node:crypto";

const app = express();
app.use(express.json({ limit: "32kb" }));
app.use((req, res, next) => {
  res.setHeader("X-Content-Type-Options", "nosniff");
  res.setHeader("Referrer-Policy", "no-referrer");
  res.setHeader("Cache-Control", "no-store");
  next();
});

const env = (key) => process.env[key];
const supabase = () => {
  if (!env("SUPABASE_URL") || !env("SUPABASE_SERVICE_ROLE_KEY")) throw new Error("Server database is not configured");
  return createClient(env("SUPABASE_URL"), env("SUPABASE_SERVICE_ROLE_KEY"), { auth: { persistSession: false } });
};

function verifyTelegram(initData) {
  const token = env("TELEGRAM_BOT_TOKEN");
  if (!token || !initData || typeof initData !== "string" || initData.length > 12000) return null;
  const params = new URLSearchParams(initData);
  const hash = params.get("hash");
  const authDate = Number(params.get("auth_date"));
  if (!hash || !Number.isFinite(authDate)) return null;
  const now = Math.floor(Date.now() / 1000);
  if (authDate > now + 30 || now - authDate > 86400) return null;
  params.delete("hash");
  const dataCheck = [...params.entries()].sort(([a], [b]) => a.localeCompare(b)).map(([k,v]) => k + "=" + v).join("\n");
  const secret = crypto.createHmac("sha256", "WebAppData").update(token).digest();
  const calculated = crypto.createHmac("sha256", secret).update(dataCheck).digest("hex");
  const a = Buffer.from(calculated, "hex"), b = Buffer.from(hash, "hex");
  if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) return null;
  try {
    const user = JSON.parse(params.get("user") || "null");
    if (!user || !Number.isSafeInteger(Number(user.id))) return null;
    return { id: String(user.id), username: user.username || null, first_name: user.first_name || "Player", last_name: user.last_name || null, photo_url: user.photo_url || null };
  } catch { return null; }
}

async function requireUser(req, res, next) {
  const initData = req.get("x-telegram-init-data") || "";
  const user = verifyTelegram(initData);
  if (!user) return res.status(401).json({ error: "TELEGRAM_AUTH_REQUIRED" });
  req.telegramUser = user;
  next();
}

app.get("/api/health", (_req, res) => res.json({ ok: true, app: "NatThar", status: "api-ready" }));

app.get("/api/me", requireUser, async (req, res) => {
  try {
    const db = supabase();
    const u = req.telegramUser;
    const { data, error } = await db.from("profiles").upsert({
      telegram_id: u.id, username: u.username, first_name: u.first_name,
      last_name: u.last_name, photo_url: u.photo_url, last_seen_at: new Date().toISOString()
    }, { onConflict: "telegram_id" }).select("telegram_id,username,first_name,last_name,photo_url,gcoin_balance,created_at").single();
    if (error) throw error;
    res.json({ user: data });
  } catch (e) { console.error("me:", e.message); res.status(503).json({ error: "DATABASE_UNAVAILABLE" }); }
});

app.get("/api/leaderboard", async (_req, res) => {
  try {
    const { data, error } = await supabase().from("profiles").select("telegram_id,username,first_name,gcoin_balance").order("gcoin_balance", { ascending: false }).limit(50);
    if (error) throw error;
    res.json({ players: data || [] });
  } catch (e) { console.error("leaderboard:", e.message); res.status(503).json({ error: "DATABASE_UNAVAILABLE" }); }
});

app.get("/api/wallet", requireUser, async (req, res) => {
  try {
    const db = supabase();
    const { data, error } = await db.from("coin_ledger").select("id,amount,entry_type,description,created_at").eq("telegram_id", req.telegramUser.id).order("created_at", { ascending: false }).limit(30);
    if (error) throw error;
    res.json({ transactions: data || [] });
  } catch (e) { console.error("wallet:", e.message); res.status(503).json({ error: "DATABASE_UNAVAILABLE" }); }
});

app.get("/api/referrals", requireUser, async (req, res) => {
  try {
    const db = supabase();
    const { count, error } = await db.from("referrals").select("id", { count: "exact", head: true }).eq("referrer_telegram_id", req.telegramUser.id).eq("status", "qualified");
    if (error) throw error;
    res.json({ qualified_referrals: count || 0, invite_code: req.telegramUser.id });
  } catch (e) { console.error("referrals:", e.message); res.status(503).json({ error: "DATABASE_UNAVAILABLE" }); }
});

app.use("/api", (_req, res) => res.status(404).json({ error: "NOT_FOUND" }));
export default app;
