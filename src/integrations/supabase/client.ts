// ─────────────────────────────────────────────────────────────────────────────
// FleetFlow – Local MySQL / localStorage Client
//
// This is a drop-in replacement for the Supabase cloud client.
// All data is stored in browser localStorage — no server, no API keys needed.
// The schema is identical to the original Supabase SQL migration.
//
// Import the client like this (unchanged from before):
//   import { supabase } from "@/integrations/supabase/client";
// ─────────────────────────────────────────────────────────────────────────────

import { createLocalClient } from '@/lib/db/client';

// Export as `supabase` — exact same name — zero changes needed elsewhere
export const supabase = createLocalClient();
