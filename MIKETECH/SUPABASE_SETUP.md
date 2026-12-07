# Supabase order dashboard setup

With a working Supabase connection, the storefront saves orders before opening WhatsApp for WhatsApp-payment orders. If Supabase is unavailable, WhatsApp payment saves a draft on the customer's device and opens WhatsApp; the customer must send the message, and that draft will not appear in the owner dashboard. Customers can see online order status using a private access token saved in their browser. The owner signs in on the separate `owner.html` page and can confirm or reject online orders. The customer storefront does not link to the owner dashboard.

## 1. Create the database

1. Create a Supabase project.
2. Open **SQL Editor**, paste the contents of `supabase_setup.sql`, and run it.
   If the project already has the orders table, run this script again to enable WhatsApp payment orders.
   In `supabase_config.js`, use the Project URL shown in that same active Supabase project. A DNS error for the project URL means it is incorrect or the project is no longer available.
3. In **Authentication → Providers**, enable Email sign-in.
4. In **Authentication → URL Configuration**, set the Site URL to `https://miketech-1.vercel.app/` and add `https://miketech-1.vercel.app/owner.html` to the Redirect URLs list.

The database only grants order-list access to the verified owner email `07OMARMALIK@gmail.com`. Customer order creation and status lookup use restricted database functions; customers cannot directly read other orders or update statuses.

## 2. Connect the storefront

Set these values in `supabase_config.js` from **Project Settings → API**:

```js
url: "https://YOUR_PROJECT_ID.supabase.co",
anonKey: "YOUR_SUPABASE_PUBLISHABLE_OR_ANON_KEY",
ownerEmail: "07OMARMALIK@GMAIL.COM",
ownerUrl: "https://miketech-1.vercel.app/owner.html",
storefrontUrl: "https://miketech-1.vercel.app/"
```

The publishable/anon key is intended for browser use. **Never put a `service_role` or secret key in this HTML file.**

Upload `malik_omar_technology_black_green.html`, `owner.html`, `supabase_config.js`, and the `images` folder to the Vercel site. Then visit `https://miketech-1.vercel.app/owner.html` and send the sign-in link to `07OMARMALIK@gmail.com`. Open the link in the same browser to sign in. The owner page is a separate URL; Supabase email verification and row-level policies protect its order controls.

## Order notifications

New orders appear in the shared owner dashboard as soon as the customer submits them. The storefront also provides prefilled WhatsApp and email messages; those apps still require the customer to press **Send**. Automatic email/WhatsApp alerts require a separate email provider or WhatsApp Business API integration and credentials.
