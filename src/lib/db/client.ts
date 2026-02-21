// ─────────────────────────────────────────────────────────────────────────────
// FleetFlow – LocalStorage "MySQL" Client
//
// A drop-in replacement for the Supabase JS client.
// Exports `createLocalClient()` which returns an object with the exact same
// API surface used throughout the app:
//
//   client.from("table")...      — chainable query builder
//   client.auth.signIn(...)      — auth operations
//   client.channel("name")...   — realtime subscriptions
//   client.removeChannel(ch)     — cleanup
//
// USAGE: import { supabase } from "@/integrations/supabase/client"
// (the import path and export name never change — zero app code changes needed)
// ─────────────────────────────────────────────────────────────────────────────

import { from } from './localStorage';
import { localAuth } from './auth';
import { createChannel, removeChannel } from './realtime';

export function createLocalClient() {
    return {
        /** Query builder — mirrors supabase.from() */
        from: (table: string) => from(table),

        /** Auth — mirrors supabase.auth.* */
        auth: localAuth,

        /** Realtime channel — mirrors supabase.channel() */
        channel: (name: string) => createChannel(name),

        /** Remove channel — mirrors supabase.removeChannel() */
        removeChannel: (ch: ReturnType<typeof createChannel>) => removeChannel(ch),
    };
}

export type LocalClient = ReturnType<typeof createLocalClient>;
