// ============================================================
// FightIQ — Supabase client (shared across all pages)
// Loaded after the Supabase CDN script in each HTML file.
// ============================================================

const SUPABASE_URL = 'https://gcxfyxfymdoezophozkv.supabase.co';
const SUPABASE_KEY = 'sb_publishable_nNSzurkW3hE73VkcFfHXFw_Cf4jVJbY';

const supabaseClient = window.supabase.createClient(SUPABASE_URL, SUPABASE_KEY);

// ------------------------------------------------------------
// Auth helpers used across pages
// ------------------------------------------------------------

async function fiqSignUp(email, password) {
  return supabaseClient.auth.signUp({ email, password });
}

async function fiqSignIn(email, password) {
  return supabaseClient.auth.signInWithPassword({ email, password });
}

async function fiqSignInWithGoogle() {
  return supabaseClient.auth.signInWithOAuth({
    provider: 'google',
    options: { redirectTo: window.location.origin + '/dashboard.html' }
  });
}

async function fiqSendPasswordReset(email) {
  return supabaseClient.auth.resetPasswordForEmail(email, {
    redirectTo: window.location.origin + '/reset-password.html'
  });
}

async function fiqSignOut() {
  return supabaseClient.auth.signOut();
}

async function fiqGetSession() {
  const { data } = await supabaseClient.auth.getSession();
  return data.session;
}

// Redirects to login if no active session. Call at the top of any protected page.
async function fiqRequireAuth() {
  const session = await fiqGetSession();
  if (!session) {
    window.location.href = '/login.html';
    return null;
  }
  return session;
}
