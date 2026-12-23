# Wishdrop

A wishlist board with an iPhone-style interface. People post a wishlist with what they need and their payment QR code; anyone feeling generous browses the board, scans a code and sends the gift directly.

Live: https://phoebegrace.github.io/wishdrop/

## Backend

The page is a single static file (`index.html`). Without a backend it runs in demo mode and nothing is saved. To make the board live and shared:

1. Create a free project at supabase.com.
2. In **SQL Editor**, paste all of `supabase/setup.sql` and press Run.
3. In **Authentication > Sign In / Providers**, turn on **Anonymous sign-ins**.
4. In **Project Settings > API**, copy the **Project URL** and the **publishable (anon) key** into `CONFIG` near the top of the script in `index.html`. Never use the `service_role` key.

Moderation: a wishlist reported by 3 visitors (2 for Health) is hidden from the board; run `supabase/hide-reported.sql` once on an existing project to turn this on. To restore one, delete its rows from `reports`. Reported tickets are listed in the `reported_tickets` view in the Supabase Table Editor. Delete a row from `wishlists` to remove a ticket.
