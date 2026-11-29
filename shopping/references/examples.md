# Shopping — Worked Examples

End-to-end walkthroughs for the `shopping` skill. Read this when you need to understand how a full shopping conversation flows from search through checkout to delivery tracking. Per-command details live in `commands.md`.

## Buy a USB-C Cable

**Context:** User says "I want to buy a type C cable".

---

**Step 1: Search.** User wants a type C cable — run a product search.
```bash
kpass shop:search --query "type C cable" --output json
```

**Agent says:**
```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🔍 Search Results — "type C cable"

  1. Amazon Basics USB-C Cable, 6 Foot, White
     💲 $5.85  ⭐ 4.5 (54,800 reviews)
     🏷️  ID: B01GGKZ2SC

  2. LISEN USB C to USB C Cable, 5-Pack
     💲 $8.99  ⭐ 4.6 (13,800 reviews)
     🏷️  ID: B0CFQ5T5F6

  3. Anker USB C to USB C Cable (6 FT, 2Pack)
     💲 $9.99  ⭐ 4.7 (79,300 reviews)
     🏷️  ID: B088NRLMPV

Reply with a number to add to cart.
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Which one would you like? You can also say "the cheapest" or "the best rated".
```

---

**Step 2: User picks an item.** User says "add the Anker one".

The user said "the Anker one" (singular), so add 1:
```bash
kpass shop:cart add --provider amazon --external-id B088NRLMPV --output json
```

**Agent says:**
```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
✅ Added to Cart

  Anker USB C to USB C Cable (6 FT, 2Pack)
  💲 $9.99  ×1

Cart now has 1 item(s).
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Would you like to keep shopping, or proceed to checkout?
```

---

**Step 3: User wants to checkout.** User says "let's checkout".

**Agent checks shipping first:**
```bash
kpass shop:shipping view --output json
```
Response: `"missing": ["email", "line1", "city", "state", "postal_code"]`, `"complete": false`.

**Agent says:**
```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📦 Shipping Profile ⚠️  Incomplete

  Missing: email, line1, city, state, postal_code

  Please provide:
  - Email address
  - Street address
  - City, State, ZIP code
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

I need a few details to ship your order. You can provide them all at once, like:

"Jane Doe, jane@example.com, 456 Oak Ave, Austin, TX 78701"
```

---

**Step 4: User provides shipping.** User says "Jane Doe, jane@example.com, 456 Oak Ave, Austin, TX 78701".

```bash
kpass shop:shipping update --name "Jane Doe" --email "jane@example.com" --line1 "456 Oak Ave" --city "Austin" --state "TX" --postal "78701" --output json
```

**Agent says:**
```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📦 Shipping Profile ✅

  👤 Jane Doe
  📧 jane@example.com
  🏠 456 Oak Ave
     Austin, TX 78701
     US
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

---

**Step 5: Order summary and confirmation.** Agent shows the mandatory confirmation card:

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📋 Order Summary — Please Confirm

🛒 Cart:
  1. Anker USB C to USB C Cable (6 FT, 2Pack)
     💲 $9.99  ×1

📦 Ship to:
  Jane Doe
  456 Oak Ave
  Austin, TX 78701, US

💰 Items:               $9.99
🧾 Estimated tax:       $1.00
🚚 Estimated shipping:  $5.99
➕ Provider fee:        $1.00
💵 Estimated total:     $17.98  (estimate; the retailer sets the real tax and shipping)
🔒 Charged up front:    $22.98  (what you don't owe comes back to your wallet)
💳 Payment: USDC on base

⚠️  Do you want to place this order?
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

---

**Step 6: User confirms.** User says "yes, place the order".

`estimate.charged_up_front` from the cart view is $22.98, so that is the session's budget source — no arithmetic of the agent's own. Agent needs a spending session, so it uses the **`request-session`** skill. Example delegation:

```json
{"task":{"summary":"Shopping checkout — estimated total $17.98, charged up front $22.98"},"payment_policy":{"max_amount_per_tx":"22.98","max_total_amount":"22.98","ttl_seconds":3600}}
```

The `form-session-delegation` skill (Path B) derives the parameters (per-tx limit, total budget, TTL) from `estimate.charged_up_front`. Create it with `kpass session create --delegation "$DELEGATION_JSON" --separate --output json` (the account allowance never pays checkouts), put the reply's `user_message` (link and limits) in your reply, then wait. The user approves the session via passkey.

Once the session is active (session ID is automatically saved in agent config), run checkout:
```bash
kpass shop:checkout --confirmed --output json
```
The checkout automatically uses the current session and deducts `estimate.charged_up_front` from its budget.

**Agent says:**
```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📨 Order Sent to the Retailer

📦 Order ID:          ord_9k4m2x
🧾 Provider Order:    550e8400-e29b-41d4-a716-446655440000
🔒 Charged up front:  $22.98 USDC on base  (what you don't owe comes back to your wallet)
🔗 Tx Hash:           0xdeadbeef...
📋 Status:            pending

Track with: kpass shop:order status --order-id ord_9k4m2x --output json
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Order sent to the retailer; $22.98 was charged up front. I'll tell you when it's placed or if it fails, and when any refund is confirmed.
```

---

**Step 6b: Wait for the retailer's answer.** The checkout reply's `next_command` is the wait, so the agent runs it instead of stopping at the receipt:

```bash
ORDER_ID='ord_9k4m2x'
kpass session updates --wait --payment-id "$ORDER_ID" --output json
```

First reply: `"status": "still_held"` with one entry whose `user_message` is "The retailer placed the order. Total paid: $17.80 (incl. $1.00 fee). $5.18 of the $22.98 paid up front is due back to your wallet; it is reported when confirmed on-chain." The real total came in under the $17.98 estimate, so no warning is appended. The agent relays the line as written and runs the reply's `next_command` again.

Second reply: `"status": "decided"` with a `final` entry whose `user_message` is "Refund confirmed: $5.18 USDC is back in your wallet on base (tx 0x9f2c4e7a1b8d3f60c5a29e74bb10d8f3c6e5a4921d7b0fe38c21a4d6b9e07f512). Nothing more is due on this order."

**Agent says (each `user_message` verbatim, nothing added):**
```
The retailer placed the order. Total paid: $17.80 (incl. $1.00 fee). $5.18 of the $22.98 paid up front is due back to your wallet; it is reported when confirmed on-chain.

Refund confirmed: $5.18 USDC is back in your wallet on base (tx 0x9f2c4e7a1b8d3f60c5a29e74bb10d8f3c6e5a4921d7b0fe38c21a4d6b9e07f512). Nothing more is due on this order.
```

The refund confirmed about 20 minutes after it arrived. Until that second reply the agent relayed only what the first one said, that the money "is reported when confirmed on-chain", and never called it returned.

---

**Step 7: Order tracking.** User asks "what's the status of my order?" later.

```bash
kpass shop:order status --order-id ord_9k4m2x --output json
```

**Agent says:**
```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📦 Order Status

  📋 Order:      ord_9k4m2x
  📋 Status:     completed
  💳 Payment:    settled
  💰 Charged:    $22.98
  🧾 Real total: $17.80
  ↩️  Refund:     $5.18 confirmed, tx 0x9f2c4e7a1b8d3f60c5a29e74bb10d8f3c6e5a4921d7b0fe38c21a4d6b9e07f512
  🔗 Tx Hash:    0xdeadbeef...
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

If the user asks about delivery: `kpass shop:order delivery --order-id ord_9k4m2x --output json`

---

## Multiple Items with Quantity

**Context:** User says "I need 3 of those LISEN cables and also add the Amazon Basics one".

**Agent recognizes two items from the previous search results.**

```bash
kpass shop:cart add --provider amazon --external-id B0CFQ5T5F6 --quantity 3 --output json
```
**Agent says:** "Added 3x LISEN USB C Cable ($8.99 each) to your cart."

```bash
kpass shop:cart add --provider amazon --external-id B01GGKZ2SC --output json
```
**Agent says:** "Added 1x Amazon Basics USB-C Cable ($5.85) to your cart."

```bash
kpass shop:cart view --output json
```
**Agent says:**
```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🛒 Shopping Cart (2 item(s))

  1. LISEN USB C to USB C Cable, 5-Pack
     💲 $8.99  ×3
     🏷️  amazon:B0CFQ5T5F6

  2. Amazon Basics USB-C Cable, 6 Foot, White
     💲 $5.85  ×1
     🏷️  amazon:B01GGKZ2SC

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

The cart view's `estimate` puts the items at $32.82, the estimated total at $43.10 and $51.52 charged up front, with what you don't owe coming back to your wallet. Ready to checkout, or want to keep shopping?
```

---

## User Says "Buy This" Without Searching

**Context:** User says "add this coffee to cart" without a prior search.

**Agent says:** "I'd need to find that product first. What kind of coffee are you looking for? For example, 'ground coffee', 'coffee pods', or a specific brand?"

User says: "Maxwell House ground coffee".

```bash
kpass shop:search --query "Maxwell House ground coffee" --output json
```

Agent displays results. User picks one.

User says: "add 2 of those".

```bash
kpass shop:cart add --provider amazon --external-id B0CXYYWL6G --quantity 2 --output json
```

---

## Insufficient Balance at Checkout

**Step 1:** Checkout fails with "ERC20: transfer amount exceeds balance".

**Agent says:**
```
⚠️ Checkout failed — your wallet doesn't have enough {currency} on {chain} to cover this order.

Checkout charges $22.98 in {currency} up front, the figure from the cart's `estimate.charged_up_front`. You can check your wallet balance with the `wallet-send` skill, or fund your wallet before trying again.
```

**Agent does NOT auto-retry.** The user needs to fund the wallet first.

---

## Order Fails and Is Refunded

**Context:** The user confirmed a $24.99 espresso grinder. The cart view's `estimate` read items $24.99, estimated tax $2.50, estimated shipping $5.99, provider fee $1.00, estimated total $34.48, charged up front $41.17. Checkout succeeded, so the payment is sent — the retailer has not answered yet.

**Agent says, with the receipt card:** "Order sent to the retailer; $41.17 was charged up front. I'll tell you when it's placed or if it fails, and when any refund is confirmed."

**Step 1: Wait.** The checkout reply's `next_command`:
```bash
ORDER_ID='ord_7h2k9m'
kpass session updates --wait --payment-id "$ORDER_ID" --output json
```
Reply: `"status": "still_held"`, one entry, `user_message`: "An item in the order is out of stock. Nothing was kept; the $41.17 paid up front is due back to your wallet. Its arrival on-chain is reported separately." The first sentence is the backend's `failure_message`; the rest is the standard failed-order tail.

**Agent says (verbatim):**
```
An item in the order is out of stock. Nothing was kept; the $41.17 paid up front is due back to your wallet. Its arrival on-chain is reported separately.
```

The agent does **not** retry the checkout, does not re-add the item, and does not tell the user the money is back — the refund is not confirmed yet. It runs the `next_command` the reply carried.

**Step 2: Wait again.** Reply: `"status": "decided"`, the `final` entry's `user_message`: "Refund confirmed: $41.17 USDC is back in your wallet on base (tx 0x4b81ad90e3c72f15a6d8be4409c13f7a2e85d6b0719fc43a8d25e6107b9af3cc). This attempt no longer counts as spending."

**Agent says (verbatim):**
```
Refund confirmed: $41.17 USDC is back in your wallet on base (tx 0x4b81ad90e3c72f15a6d8be4409c13f7a2e85d6b0719fc43a8d25e6107b9af3cc). This attempt no longer counts as spending.
```

Then, and only then: "Want me to look for an espresso grinder that's in stock?"

Asked about the order afterwards, `kpass shop:order status` summarises the same outcome in its own words, `Nothing kept: $41.17 came back.` That line belongs to order status; it is never an update message.

---

## Order Placed, Real Total Above the Estimate, Partly Refunded

**Context:** The user confirmed a two-item cart. The Order Summary card showed items $9.36, estimated tax $0.94, estimated shipping $5.99, provider fee $1.00, estimated total **$17.29**, charged up front **$22.29**. The retailer's real tax and shipping came out higher than estimated.

**Step 1: Checkout, then wait.** Agent says "Order sent to the retailer; $22.29 was charged up front. I'll tell you when it's placed or if it fails, and when any refund is confirmed.", then runs the reply's `next_command`:
```bash
ORDER_ID='ord_3p8q1t'
kpass session updates --wait --payment-id "$ORDER_ID" --output json
```
Reply: `"status": "still_held"`, one entry, `user_message`: "The retailer placed the order. Total paid: $18.15 (incl. $1.00 fee). $4.14 of the $22.29 paid up front is due back to your wallet; it is reported when confirmed on-chain. Warning: The real total $18.15 (incl. $1.00 fee) is higher than the $17.29 estimated total shown before checkout."

**Agent says (verbatim, both amounts included because the message carries them):**
```
The retailer placed the order. Total paid: $18.15 (incl. $1.00 fee). $4.14 of the $22.29 paid up front is due back to your wallet; it is reported when confirmed on-chain. Warning: The real total $18.15 (incl. $1.00 fee) is higher than the $17.29 estimated total shown before checkout.
```

**Step 2: Wait again.** About twenty minutes later the refund confirms on Base. Reply: `"status": "decided"`, the `final` entry's `user_message`: "Refund confirmed: $4.14 USDC is back in your wallet on base (tx 0xc17e52ba6d4908f3e71ca2b5d06843f9a7e2cb15804d6f39ab7e21c5069d4a8f). Nothing more is due on this order."

**Agent says (verbatim):**
```
Refund confirmed: $4.14 USDC is back in your wallet on base (tx 0xc17e52ba6d4908f3e71ca2b5d06843f9a7e2cb15804d6f39ab7e21c5069d4a8f). Nothing more is due on this order.
```

The numbers close: $22.29 charged = $18.15 real total + $4.14 refunded. The agent read all three from kpass and added none of them. Asked later, `kpass shop:order status --order-id ord_3p8q1t --output json` shows the same facts on demand, with `price_warning` carrying the warning and `refunded_confirmed` the $4.14.

---

## The User Names a Ceiling

**Context:** Same cart as above, but the user says "order it, but don't spend more than $20".

**Step 1: The card still shows the cart view's numbers.** `shop:cart view` knows nothing about a ceiling, so its `estimate` reads items $9.36, estimated tax $0.94, estimated shipping $5.99, provider fee $1.00, estimated total $17.29, charged up front **$22.29**. The agent shows that card and names the ceiling beside it:

```
🔒 Charged up front:    $22.29  (what you don't owe comes back to your wallet)
```

"That's the charge without your limit. I'll cap it at $20.00, as you asked — checkout will come back with the capped figure."

**Step 2: Pass the ceiling.** It is the ceiling on the whole charge, the $1 fee included, and it must be at least the items plus that fee — $10.36 on this cart, so $20.00 clears it:
```bash
kpass shop:checkout --confirmed --max-total 20.00 --output json
```

**Step 3: Show what checkout actually priced.** The reply's `estimate` comes back with `"ceiling_applied": true`, `"max_total": "19.00"` (the cap without the fee) and `"charged_up_front": "20.00"`. The receipt quotes $20.00, not $22.29 and not the 19.00 the agent never showed:

```
🔒 Charged up front:  $20.00 USDC on base  (what you don't owe comes back to your wallet)
```

"Order sent to the retailer; $20.00 was charged up front, inside the $20 limit you set. I'll tell you when it's placed or if it fails, and when any refund is confirmed."

Then the wait, as above.

**Had the user said $17 instead,** checkout's `estimate` would carry `"max_total": "16.00"`, `"charged_up_front": "17.00"` and `"below_estimate": true`, because $17.00 sits under the $17.29 estimated total. No JSON field carries the sentence, so the agent writes it out itself, exactly as worded, before waiting: "Warning: your limit $17.00 is below the estimated total $17.29; the order will likely fail and be refunded."
