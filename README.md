# Tradewars: trading web app

Teams log in with their team name, see live prices, their cash and shares, and buy or sell during timed
rounds. The admin panel sets prices and headlines, runs the rounds and shows the rankings.

Tools: React (the screens), Supabase (database and logins), Vercel (hosting). All have free plans.

## Part 1: Set up and run it on your own computer

1. Install **Node.js (LTS)** from nodejs.org. Unzip this project and open the folder in **VS Code**
   (File > Open Folder), then open a terminal (Terminal > New Terminal).
2. Make a free **Supabase** account and create a New project. Wait until it finishes starting.
3. In Supabase open **SQL Editor > New query**, paste all of `supabase/schema.sql`, press **Run**.
   (If you ran an older version before, see "Upgrading" below instead.)
4. In Supabase turn off "Allow new users to sign up" (under Authentication settings), so only the logins you create can get in.
5. In Supabase open **Settings > API Keys** and copy three things: the **Project URL**, the **Publishable key**
   (`sb_publishable_...`) and the **Secret key** (`sb_secret_...`). If you only see legacy keys, use `anon` and `service_role`.
6. In the project folder, copy `.env.example` to `.env` and `.env.scripts.example` to `.env.scripts`
   (Windows: `copy .env.example .env`). Paste the URL and publishable key into `.env`, and the URL and secret key into
   `.env.scripts`. The secret key is a master key: never share it or put it online.
7. Run `npm install`.
8. Edit `teams.txt`: one team name per line. For a test, use 3 or 4 names.
9. Run `npm run create-teams`. It creates every login and writes `credentials.csv` with each team's name and password
   (and the `admin` password the first time). Keep this file private.
10. Run `npm run dev` and open the address it prints (usually http://localhost:5173).
11. Log in as `admin`. In the admin panel enter a price for every company and press **Apply changes**.
    Round 1 cannot start until every company has a price.

## Part 2: Let others test it

- **Same Wi-Fi (quickest):** run `npm run dev:lan`. It prints a "Network" address such as http://192.168.1.20:5173.
  Anyone on the same Wi-Fi can open it on their phone or laptop. Keep your computer on and the terminal open.
- **Anywhere (needed for the real event):** put it online with Vercel, below.

## Part 3: Put it online so teams can open a link

1. Make a free **GitHub** account, create a new repository, and upload this folder
   (`.env`, `.env.scripts` and `credentials.csv` are ignored automatically, so your keys stay private).
2. Make a free **Vercel** account and choose Add New > Project, then import the repository.
3. Under Environment Variables add `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY` with the same values as in `.env`.
4. Press Deploy. Vercel gives a link like `tradewars.vercel.app`. Share that link and each team's name and password.
5. After any code change, push to GitHub and Vercel redeploys by itself.

## Running a round (admin)

For each round: close the previous round, type and publish the headline, enter the new prices and press Apply changes,
then press Start round. Teams that do nothing keep the same portfolio automatically. After Round 6 closes the game shows
"Competition finished" and the admin rankings hold the final result.

## Reset, history and results

- **Reset whole game** (type RESET to confirm) deletes every team and its login, all trades, holdings, round history and
  headlines, and clears all prices. Only the companies (names and sectors) stay. The admin login is kept. To run again:
  enter a price for every company, put the new team names in `teams.txt` and run `npm run create-teams`. Every new team
  starts with 1,000,000 cash, so every portfolio value starts at 1,000,000.
- Click **Export results (CSV)** before a reset: it saves the final ranking and every team's value after each round.
- Each team's dashboard shows % change since the start and since the last round, plus a round-by-round table.
- There is a 5-second grace period after the timer reaches zero, so a slow connection does not cost a team its last order.

## Upgrading an older database

If you already ran an older `schema.sql`, also run these once, in this order, in the SQL Editor:
`supabase/migration_companies.sql`, `supabase/migration_history.sql`, `supabase/migration_grace_reset.sql`, `supabase/migration_prices.sql`.

## Before the real day

- Do a full mock event with several phones and laptops on the venue Wi-Fi. Keep mobile data as backup.
- Open the Supabase dashboard the day before (free projects pause after a week of inactivity).
- Use Reset after the mock event so the real event starts clean.
- Starting cash is in `schema.sql` (`starting_cash`, default 1,000,000). Company names and sectors are in the same file.
